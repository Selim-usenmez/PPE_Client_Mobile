//
//  SocialView.swift
//  NexusSport
//

import SwiftUI
import Supabase

// Modèle pour un utilisateur trouvé dans la recherche
struct SocialUser: Identifiable, Decodable {
    let id: UUID
    let pseudo: String
    let avatar_url: String?
    let niveau: String?
}

struct SocialView: View {
    @StateObject var authVM = AuthViewModel()
    @State private var searchText = ""
    @State private var searchResults: [SocialUser] = []
    
    // États pour gérer l'affichage des boutons
    @State private var sentIDs: Set<UUID> = []      // Demandes qu'on vient d'envoyer
    @State private var friendIDs: Set<UUID> = []    // Amis DÉJÀ validés
    @State private var messageInfo = ""
    
    var body: some View {
        NavigationView {
            VStack {
                // Barre de recherche
                TextField("Rechercher un joueur...", text: $searchText)
                    .textFieldStyle(.roundedBorder)
                    .padding()
                    .autocapitalization(.none)
                    .onChange(of: searchText) { val in
                        if val.count > 2 { Task { await search() } }
                    }
                
                // Liste des résultats
                List(searchResults) { user in
                    HStack {
                        // Avatar
                        if let urlString = user.avatar_url, let url = URL(string: urlString) {
                            AsyncImage(url: url) { phase in
                                if let img = phase.image { img.resizable().scaledToFill() }
                                else { Color.gray.opacity(0.3) }
                            }.frame(width: 40, height: 40).clipShape(Circle())
                        } else {
                            Image(systemName: "person.circle.fill")
                                .resizable().frame(width: 40, height: 40).foregroundColor(.gray)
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
                            // CAS 1 : Déjà amis
                            Text("Déjà ami")
                                .font(.caption)
                                .padding(6)
                                .background(Color.gray.opacity(0.2))
                                .cornerRadius(5)
                                .foregroundColor(.gray)
                            
                        } else if sentIDs.contains(user.id) {
                            // CAS 2 : Demande envoyée (juste maintenant)
                            Text("Envoyé")
                                .font(.caption)
                                .foregroundColor(.orange)
                            
                        } else {
                            // CAS 3 : Pas encore ami
                            Button("Ajouter") { Task { await sendRequest(to: user.id) } }
                                .buttonStyle(.borderedProminent)
                                .tint(.blue)
                                .controlSize(.small)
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
            .navigationTitle("Réseau")
            .onAppear {
                Task {
                    await authVM.checkSession()
                    await loadExistingFriends() // <--- On charge les amis au démarrage
                }
            }
        }
    }
    
    // --- LOGIQUE ---
    
    // 1. Charger la liste des amis existants pour ne pas proposer de les ajouter
    func loadExistingFriends() async {
        guard let myId = authVM.currentUser?.id else { return }
        
        do {
            struct Relation: Decodable {
                let id_demandeur: UUID
                let id_receveur: UUID
            }
            
            // On cherche toutes les relations validées
            let relations: [Relation] = try await supabase.database.from("amis")
                .select("id_demandeur, id_receveur")
                .eq("statut", value: "valide")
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
            self.searchResults = try await supabase.database.from("joueurs")
                .select("id, pseudo, niveau, avatar_url")
                .ilike("pseudo", value: "\(searchText)%")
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
            // Insérer la demande
            struct AmiIn: Encodable { let id_demandeur: String; let id_receveur: String; let statut: String }
            try await supabase.database.from("amis").insert(AmiIn(id_demandeur: myId.uuidString, id_receveur: userId.uuidString, statut: "attente")).execute()
            
            // Notification
            struct PseudoOnly: Decodable { let pseudo: String }
            let p: PseudoOnly = try await supabase.database.from("joueurs").select("pseudo").eq("id", value: myId.uuidString).single().execute().value
            
            struct NotifIn: Encodable { let user_id: UUID; let type: String; let title: String; let message: String; let related_id: UUID }
            try await supabase.database.from("notifications").insert(
                NotifIn(user_id: userId, type: "friend_request", title: "Nouvelle demande", message: "\(p.pseudo) veut t'ajouter en ami.", related_id: myId)
            ).execute()
            
            sentIDs.insert(userId)
            messageInfo = "Demande envoyée !"
            DispatchQueue.main.asyncAfter(deadline: .now() + 2) { messageInfo = "" }
            
        } catch {
            print("Erreur envoi: \(error)")
            messageInfo = "Erreur (déjà envoyé ?)"
        }
    }
}
