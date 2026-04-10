//
//  SocialView.swift
//  NexusSport (GSB Vitality)
//

import SwiftUI
import Supabase

struct SocialView: View {
    @StateObject var authVM = AuthViewModel()
    @State private var searchText = ""
    @State private var searchResults: [SocialUser] = []
    @State private var suggestedUsers: [SocialUser] = []
    
    // États pour gérer l'affichage des boutons
    @State private var sentIDs: Set<UUID> = []      // Demandes qu'on vient d'envoyer
    @State private var friendIDs: Set<UUID> = []    // Amis DÉJÀ validés
    @State private var messageInfo = ""
    
    var body: some View {
        NavigationView {
            VStack {
                // Barre de recherche
                TextField("Rechercher un collaborateur...", text: $searchText)
                    .textFieldStyle(.roundedBorder)
                    .padding()
                    .autocapitalization(.none)
                    .onChange(of: searchText) {
                        if searchText.count > 2 { Task { await search() } }
                        else if searchText.isEmpty { searchResults = [] }
                    }
                
                // Suggestions si pas de recherche
                if searchText.isEmpty && !suggestedUsers.isEmpty {
                    VStack(alignment: .leading, spacing: 8) {
                        HStack {
                            Image(systemName: "person.badge.plus").foregroundColor(.nexusBlue)
                            Text("Suggestions").font(.subheadline).bold()
                        }
                        .padding(.horizontal)
                        
                        Text("Des joueurs que tu pourrais connaître")
                            .font(.caption).foregroundColor(.gray)
                            .padding(.horizontal)
                    }
                }
                
                // Liste des résultats ou suggestions
                List(searchText.isEmpty ? suggestedUsers : searchResults) { user in
                    NavigationLink(destination: UserProfileView(userId: user.id)) {
                        HStack {
                            // Avatar
                            if let urlString = user.avatar_url, let url = URL(string: urlString) {
                                AsyncImage(url: url) { phase in
                                    if let img = phase.image {
                                        img.resizable().scaledToFill()
                                    } else {
                                        Color.gray.opacity(0.3)
                                    }
                                }
                                .frame(width: 40, height: 40)
                                .clipShape(Circle())
                            } else {
                                Image(systemName: "person.circle.fill")
                                    .resizable()
                                    .frame(width: 40, height: 40)
                                    .foregroundColor(.gray)
                            }
                            
                            VStack(alignment: .leading) {
                                Text(user.pseudo).bold()
                                if let niv = user.niveau {
                                    Text(niv).font(.caption).foregroundColor(.gray)
                                }
                            }
                            
                            Spacer()
                            
                            // --- LOGIQUE DES BOUTONS ---
                            if friendIDs.contains(user.id) {
                                Text("Déjà ami")
                                    .font(.caption)
                                    .padding(6)
                                    .background(Color.gray.opacity(0.2))
                                    .cornerRadius(5)
                                    .foregroundColor(.gray)
                            } else if sentIDs.contains(user.id) {
                                Text("Envoyé")
                                    .font(.caption)
                                    .foregroundColor(.orange)
                            } else {
                                Button("Ajouter") {
                                    Task { await sendRequest(to: user.id) }
                                }
                                .buttonStyle(.borderedProminent)
                                .tint(.blue)
                                .controlSize(.small)
                            }
                        }
                    }
                }
                
                // Message de confirmation temporaire
                if !messageInfo.isEmpty {
                    Text(messageInfo)
                        .padding()
                        .background(Color.black.opacity(0.7))
                        .foregroundColor(.white)
                        .cornerRadius(10)
                        .padding(.bottom)
                }
            }
            .navigationTitle("Réseau GSB")
            .onAppear {
                Task {
                    await authVM.checkSession()
                    await loadExistingFriends()
                    await loadSuggestions()
                }
            }
        }
    }
    
    // --- LOGIQUE ---
    
    // 1. Charger la liste des amis existants pour ne pas proposer de les ajouter
    func loadExistingFriends() async {
        guard let myId = authVM.currentUser?.id else { return }
        
        do {
            // Structure locale temporaire pour décoder juste cette requête
            struct Relation: Decodable {
                let id_demandeur: UUID
                let id_receveur: UUID
            }
            
            // On cherche toutes les relations validées
            let relations: [Relation] = try await supabase.from("amis")
                .select("id_demandeur, id_receveur")
                .eq("statut", value: Constants.FriendshipStatus.accepted)
                .or("id_demandeur.eq.\(myId),id_receveur.eq.\(myId)")
                .execute()
                .value
            
            // On extrait juste les IDs des autres
            let ids = relations.map { $0.id_demandeur == myId ? $0.id_receveur : $0.id_demandeur }
            
            await MainActor.run {
                self.friendIDs = Set(ids)
            }
        } catch {
            print("Erreur chargement amis existants: \(error)")
        }
    }
    
    func search() async {
        do {
            let myId = authVM.currentUser?.id.uuidString ?? ""
            // Ici, Supabase sait utiliser SocialUser car il est unique (dans Models.swift)
            self.searchResults = try await supabase.from("joueurs")
                .select("id, pseudo, niveau, avatar_url")
                .ilike("pseudo", pattern: "\(searchText)%")
                .neq("id", value: myId)
                .limit(20)
                .execute()
                .value
        } catch {
            print("Erreur recherche: \(error)")
        }
    }
    
    func sendRequest(to userId: UUID) async {
        guard let myId = authVM.currentUser?.id else { return }
        
        do {
            // 1. Insérer la demande
            struct AmiIn: Encodable { let id_demandeur: String; let id_receveur: String; let statut: String }
            try await supabase.from("amis")
                .insert(AmiIn(id_demandeur: myId.uuidString, id_receveur: userId.uuidString, statut: Constants.FriendshipStatus.pending))
                .execute()
            
            // 2. Récupérer Pseudo pour la notif
            struct PseudoOnly: Decodable { let pseudo: String }
            let p: PseudoOnly = try await supabase.from("joueurs")
                .select("pseudo")
                .eq("id", value: myId.uuidString)
                .single()
                .execute()
                .value
            
            // 3. Envoyer la Notification
            struct NotifIn: Encodable { let user_id: UUID; let type: String; let title: String; let message: String; let related_id: UUID }
            try await supabase.from("notifications")
                .insert(
                    NotifIn(user_id: userId, type: Constants.NotificationType.friendRequest, title: "Nouvelle demande", message: "\(p.pseudo) souhaite vous ajouter.", related_id: myId)
                )
                .execute()
            
            // UI Feedback
            sentIDs.insert(userId)
            messageInfo = "Demande envoyée !"
            DispatchQueue.main.asyncAfter(deadline: .now() + 2) { messageInfo = "" }
            
        } catch {
            print("Erreur envoi: \(error)")
            messageInfo = "Erreur (déjà envoyé ?)"
        }
    }
    
    /// Charge des suggestions d'amis (joueurs actifs qu'on ne connaît pas)
    func loadSuggestions() async {
        guard let myId = authVM.currentUser?.id else { return }
        do {
            // Récupérer des joueurs qu'on ne connaît pas encore, triés par points
            let allUsers: [SocialUser] = try await supabase.from("joueurs")
                .select("id, pseudo, niveau, avatar_url")
                .neq("id", value: myId.uuidString)
                .order("points_total", ascending: false)
                .limit(30)
                .execute()
                .value
            
            // Filtrer ceux qui sont déjà amis ou en attente
            // (On a déjà friendIDs chargé)
            struct PendingRelation: Decodable {
                let id_demandeur: UUID; let id_receveur: UUID
            }
            let pending: [PendingRelation] = try await supabase.from("amis")
                .select("id_demandeur, id_receveur")
                .or("id_demandeur.eq.\(myId),id_receveur.eq.\(myId)")
                .execute()
                .value
            
            let allRelatedIDs = Set(pending.map { $0.id_demandeur == myId ? $0.id_receveur : $0.id_demandeur })
            
            // Ne garder que ceux qui ne sont pas dans une relation
            let suggestions = allUsers.filter { !allRelatedIDs.contains($0.id) }
            
            await MainActor.run {
                self.suggestedUsers = Array(suggestions.prefix(10))
            }
        } catch {
            print("Erreur suggestions: \(error)")
        }
    }
}
