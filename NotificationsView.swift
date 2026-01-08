//
//  NotificationsView.swift
//  NexusSport
//

import SwiftUI
import Supabase

struct NexusNotification: Identifiable, Decodable {
    let id: UUID
    let created_at: String
    let type: String       // 'chat' ou 'friend_request'
    let title: String
    let message: String
    let related_id: UUID?  // ID du Match (si chat) ou de l'Ami (si demande)
    let is_read: Bool
    
    var timeAgo: String {
        let formatter = ISO8601DateFormatter()
        formatter.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        if let date = formatter.date(from: created_at) {
            let relFormatter = RelativeDateTimeFormatter()
            relFormatter.unitsStyle = .short
            return relFormatter.localizedString(for: date, relativeTo: Date())
        }
        return "À l'instant"
    }
}

struct NotificationsView: View {
    @StateObject var authVM = AuthViewModel()
    @State private var notifications: [NexusNotification] = []
    @State private var isLoading = true
    
    var body: some View {
        NavigationView {
            List {
                if notifications.isEmpty && !isLoading {
                    VStack(spacing: 15) {
                        Image(systemName: "bell.slash")
                            .font(.system(size: 50))
                            .foregroundColor(.gray.opacity(0.3))
                        Text("Aucune notification")
                            .foregroundColor(.gray)
                    }
                    .frame(maxWidth: .infinity, alignment: .center)
                    .padding(.top, 50)
                    .listRowSeparator(.hidden)
                } else {
                    ForEach(notifications) { notif in
                        // CONTENU DE LA NOTIFICATION
                        HStack(alignment: .top, spacing: 12) {
                            
                            // 1. ICÔNE
                            ZStack {
                                Circle()
                                    .fill(notif.type == "chat" ? Color.blue.opacity(0.1) : Color.orange.opacity(0.1))
                                    .frame(width: 45, height: 45)
                                Image(systemName: notif.type == "chat" ? "bubble.left.fill" : "person.badge.plus.fill")
                                    .foregroundColor(notif.type == "chat" ? .blue : .orange)
                            }
                            
                            // 2. TEXTE & ACTIONS
                            VStack(alignment: .leading, spacing: 6) {
                                HStack {
                                    Text(notif.title).font(.subheadline).bold()
                                    Spacer()
                                    Text(notif.timeAgo).font(.caption2).foregroundColor(.gray)
                                }
                                
                                Text(notif.message)
                                    .font(.caption)
                                    .foregroundColor(.secondary)
                                    .lineLimit(2)
                                
                                // --- LOGIQUE INTERACTIVE ---
                                
                                // CAS A : C'est un CHAT -> Lien de navigation
                                if notif.type == "chat", let matchId = notif.related_id {
                                    NavigationLink(destination: ChatView(matchId: matchId)) {
                                        Text("Ouvrir la conversation")
                                            .font(.caption)
                                            .bold()
                                            .foregroundColor(.blue)
                                            .padding(.vertical, 2)
                                    }
                                }
                                
                                // CAS B : C'est une DEMANDE D'AMI -> Boutons
                                if notif.type == "friend_request" {
                                    HStack(spacing: 15) {
                                        Button(action: { Task { await respondToFriend(notif: notif, accept: true) } }) {
                                            Label("Accepter", systemImage: "checkmark")
                                                .font(.caption).bold()
                                                .padding(.horizontal, 10).padding(.vertical, 6)
                                                .background(Color.green).foregroundColor(.white)
                                                .cornerRadius(8)
                                        }
                                        .buttonStyle(.plain) // Important pour ne pas cliquer toute la ligne
                                        
                                        Button(action: { Task { await respondToFriend(notif: notif, accept: false) } }) {
                                            Label("Refuser", systemImage: "xmark")
                                                .font(.caption).bold()
                                                .padding(.horizontal, 10).padding(.vertical, 6)
                                                .background(Color.red.opacity(0.1)).foregroundColor(.red)
                                                .cornerRadius(8)
                                        }
                                        .buttonStyle(.plain)
                                    }
                                    .padding(.top, 4)
                                }
                            }
                        }
                        .padding(.vertical, 6)
                        .swipeActions {
                            Button(role: .destructive) {
                                Task { await deleteNotif(id: notif.id) }
                            } label: { Label("Supprimer", systemImage: "trash") }
                        }
                    }
                }
            }
            .listStyle(.plain)
            .navigationTitle("Notifications")
            .refreshable { await loadNotifications() }
            .onAppear {
                Task {
                    await authVM.checkSession()
                    await loadNotifications()
                }
            }
        }
    }
    
    // --- FONCTIONS ---
    
    func loadNotifications() async {
        guard let uid = authVM.currentUser?.id else { return }
        isLoading = true
        do {
            self.notifications = try await supabase.database.from("notifications")
                .select().eq("user_id", value: uid.uuidString)
                .order("created_at", ascending: false)
                .execute().value
            
            // Marquer comme lu
            if !notifications.isEmpty {
                try? await supabase.database.from("notifications")
                    .update(["is_read": true])
                    .eq("user_id", value: uid.uuidString).execute()
            }
        } catch { print("Erreur chargement: \(error)") }
        isLoading = false
    }
    
    // Gère l'acceptation ou le refus d'ami
    func respondToFriend(notif: NexusNotification, accept: Bool) async {
        guard let friendId = notif.related_id, let myId = authVM.currentUser?.id else { return }
        
        do {
            if accept {
                // 1. Mettre à jour le statut dans la table AMIS
                // On cherche la ligne où je suis le receveur ET l'autre est le demandeur
                try await supabase.database.from("amis")
                    .update(["statut": "valide"])
                    .eq("id_demandeur", value: friendId.uuidString)
                    .eq("id_receveur", value: myId.uuidString)
                    .execute()
                print("✅ Ami accepté")
            } else {
                // 1. Supprimer la ligne dans la table AMIS
                try await supabase.database.from("amis")
                    .delete()
                    .eq("id_demandeur", value: friendId.uuidString)
                    .eq("id_receveur", value: myId.uuidString)
                    .execute()
                print("❌ Ami refusé")
            }
            
            // 2. Supprimer la notification après l'action
            await deleteNotif(id: notif.id)
            
        } catch {
            print("Erreur réponse ami: \(error)")
        }
    }
    
    func deleteNotif(id: UUID) async {
        try? await supabase.database.from("notifications").delete().eq("id", value: id).execute()
        await loadNotifications()
    }
}
