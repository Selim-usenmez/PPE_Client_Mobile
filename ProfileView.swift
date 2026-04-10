//
//  ProfileView.swift
//  NexusSport
//

import SwiftUI
import Supabase

struct ProfileView: View {
    @ObservedObject var authVM: AuthViewModel
    @StateObject var socialVM = SocialViewModel()
    
    // On garde juste l'état pour l'affichage
    @State private var profile: UserProfile?
    @State private var isLoading = true
    @State private var showSettings = false
    
    // État pour les alertes de confirmation
    @State private var showReportAlert = false
    @State private var showBlockAlert = false
    
    var body: some View {
        NavigationView {
            VStack(spacing: 20) {
                if isLoading {
                    ProgressView("Chargement...")
                } else if let user = profile {
                    
                    // --- HEADER (PHOTO + NOM) ---
                    VStack(spacing: 15) {
                        // Photo (Lecture seule)
                        if let urlString = user.avatar_url, let url = URL(string: urlString) {
                            AsyncImage(url: url) { phase in
                                if let image = phase.image {
                                    image.resizable().scaledToFill()
                                } else {
                                    Color.gray.opacity(0.3)
                                }
                            }
                            .frame(width: 110, height: 110)
                            .clipShape(Circle())
                            .shadow(radius: 5)
                        } else {
                            Image(systemName: "person.circle.fill")
                                .resizable()
                                .frame(width: 110, height: 110)
                                .foregroundColor(.gray)
                        }
                        
                        // Infos Texte
                        VStack(spacing: 5) {
                            Text(user.pseudo ?? "Utilisateur")
                                .font(.title2)
                                .bold()
                            
                            Text(user.niveau ?? "Non classé")
                                .font(.subheadline)
                                .padding(.horizontal, 12)
                                .padding(.vertical, 4)
                                .background(Color.blue.opacity(0.1))
                                .foregroundColor(.blue)
                                .cornerRadius(20)
                        }
                    }
                    .padding(.top)
                    
                    // --- STATS ---
                    HStack(spacing: 40) {
                        VStack {
                            Text("\(user.points_total ?? 0)").font(.title3).bold()
                            Text("Points").font(.caption).foregroundColor(.gray)
                        }
                        
                        Divider().frame(height: 30)
                        
                        NavigationLink(destination: FriendsListView(socialVM: socialVM)) {
                            VStack {
                                Text("\(socialVM.myFriends.count)").font(.title3).bold().foregroundColor(.primary)
                                Text("Amis").font(.caption).foregroundColor(.gray)
                            }
                        }
                    }
                    .padding()
                    .background(Color(.systemGray6))
                    .cornerRadius(12)
                    .padding(.horizontal)
                    
                    Spacer()
                    
                    // --- BOUTONS NAVIGATION ---
                    VStack(spacing: 10) {
                        NavigationLink(destination: ConversationsListView()) {
                            HStack {
                                Image(systemName: "paperplane.fill").foregroundColor(.purple)
                                Text("Messages privés").foregroundColor(.primary)
                                Spacer()
                                Image(systemName: "chevron.right").foregroundColor(.gray)
                            }
                            .padding()
                            .background(Color(.systemGray6))
                            .cornerRadius(10)
                        }
                        
                        NavigationLink(destination: MatchHistoryView()) {
                            HStack {
                                Image(systemName: "clock.arrow.circlepath").foregroundColor(.blue)
                                Text("Historique des matchs").foregroundColor(.primary)
                                Spacer()
                                Image(systemName: "chevron.right").foregroundColor(.gray)
                            }
                            .padding()
                            .background(Color(.systemGray6))
                            .cornerRadius(10)
                        }
                    }
                    .padding(.horizontal)
                    
                    Spacer()
                }
            }
            .navigationTitle("Mon Profil")
            .toolbar {
                // CAS 1 : C'est MON profil -> Afficher Engrenage
                if authVM.currentUser?.id == profile?.id {
                    ToolbarItem(placement: .navigationBarTrailing) {
                        Button(action: { showSettings = true }) {
                            Image(systemName: "gearshape.fill").foregroundColor(.primary)
                        }
                    }
                }
                // CAS 2 : C'est le profil d'un AUTRE -> Afficher Menu Actions (...)
                else if let otherId = profile?.id {
                    ToolbarItem(placement: .navigationBarTrailing) {
                        Menu {
                            // SIGNALER
                            Button(role: .destructive, action: {
                                Task { await reportUser(targetId: otherId) }
                            }) {
                                Label("Signaler ce profil", systemImage: "exclamationmark.bubble")
                            }
                            
                            // BLOQUER
                            Button(role: .destructive, action: {
                                Task { await blockUser(targetId: otherId) }
                            }) {
                                Label("Bloquer l'utilisateur", systemImage: "hand.raised.fill")
                            }
                        } label: {
                            Image(systemName: "ellipsis.circle").font(.title3)
                        }
                    }
                }
            }
            .sheet(isPresented: $showSettings, onDismiss: {
                Task { await fetchProfile() }
            }) {
                SettingsView(authVM: authVM)
            }
            .alert("Signalement envoyé", isPresented: $showReportAlert) {
                Button("OK", role: .cancel) { }
            } message: {
                Text("Merci. Nous allons examiner ce profil.")
            }
            .alert("Utilisateur bloqué", isPresented: $showBlockAlert) {
                Button("OK", role: .cancel) { }
            } message: {
                Text("Vous ne verrez plus les messages ni les invitations de cette personne.")
            }
            .onAppear {
                Task {
                    await fetchProfile()
                    await socialVM.fetchFriends()
                }
            }
        }
    }
    
    // --- FONCTIONS ---
    
    func fetchProfile() async {
        isLoading = true
        guard let userId = authVM.currentUser?.id else { isLoading = false; return }
        do {
            self.profile = try await supabase.from("joueurs")
                .select().eq("id", value: userId).single().execute().value
        } catch {
            print("Erreur profil : \(error)")
        }
        isLoading = false
    }
    
    // --- FONCTIONS DE SÉCURITÉ ---
    
    func reportUser(targetId: UUID) async {
        guard let myId = authVM.currentUser?.id else { return }
        // Structure pour l'insertion
        struct ReportIn: Encodable { let reporter_id: UUID; let reported_id: UUID; let reason: String }
        
        do {
            try await supabase.from("signalements")
                .insert(ReportIn(reporter_id: myId, reported_id: targetId, reason: "Signalement profil"))
                .execute()
            showReportAlert = true
        } catch {
            print("Erreur signalement : \(error)")
        }
    }
    
    func blockUser(targetId: UUID) async {
        guard let myId = authVM.currentUser?.id else { return }
        struct BlockIn: Encodable { let blocker_id: UUID; let blocked_id: UUID }
        
        do {
            try await supabase.from("bloques")
                .insert(BlockIn(blocker_id: myId, blocked_id: targetId))
                .execute()
            showBlockAlert = true
        } catch {
            print("Erreur blocage : \(error)")
        }
    }
}

// Petite vue pour la liste d'amis (nécessaire pour le NavigationLink)
struct FriendsListView: View {
    @ObservedObject var socialVM: SocialViewModel
    var body: some View {
        List(socialVM.myFriends) { friend in
            NavigationLink(destination: UserProfileView(userId: friend.id)) {
                HStack(spacing: 12) {
                    if let urlString = friend.avatar_url, let url = URL(string: urlString) {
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
                    
                    VStack(alignment: .leading, spacing: 2) {
                        Text(friend.pseudo).font(.subheadline).bold()
                        Text(friend.niveau ?? "Non classé").font(.caption).foregroundColor(.gray)
                    }
                    Spacer()
                }
            }
        }
        .navigationTitle("Mes Amis")
    }
}
