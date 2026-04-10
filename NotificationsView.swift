//
//  NotificationsView.swift
//  NexusSport (GSB Vitality)
//

import SwiftUI
import Supabase

struct NexusNotification: Identifiable, Decodable {
    let id: UUID
    let created_at: String
    let type: String
    let title: String
    let message: String
    let related_id: UUID?
    let is_read: Bool
    
    var timeAgo: String {
        let formatter = ISO8601DateFormatter()
        formatter.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        if let date = formatter.date(from: created_at) {
            let rel = RelativeDateTimeFormatter()
            rel.unitsStyle = .short
            rel.locale = Locale(identifier: "fr_FR")
            return rel.localizedString(for: date, relativeTo: Date())
        }
        return "maintenant"
    }
    
    var createdDate: Date? {
        let formatter = ISO8601DateFormatter()
        formatter.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        return formatter.date(from: created_at)
    }
}

struct NotificationsView: View {
    @StateObject var authVM = AuthViewModel()
    @EnvironmentObject var navManager: NavigationManager
    @State private var notifications: [NexusNotification] = []
    @State private var isLoading = true
    @State private var unreadCount = 0
    @State private var realtimeTask: Task<Void, Never>? = nil
    
    // Grouper les notifications par jour
    var groupedNotifications: [(String, [NexusNotification])] {
        let calendar = Calendar.current
        let grouped = Dictionary(grouping: notifications) { notif -> String in
            guard let date = notif.createdDate else { return "Autre" }
            if calendar.isDateInToday(date) { return "Aujourd'hui" }
            if calendar.isDateInYesterday(date) { return "Hier" }
            if let daysAgo = calendar.dateComponents([.day], from: date, to: Date()).day, daysAgo < 7 {
                return "Cette semaine"
            }
            return "Plus ancien"
        }
        let order = ["Aujourd'hui", "Hier", "Cette semaine", "Plus ancien"]
        return order.compactMap { key in
            guard let items = grouped[key] else { return nil }
            return (key, items)
        }
    }
    
    var body: some View {
        VStack(spacing: 0) {
            // En-tete style Instagram
            headerView
            
            if isLoading {
                Spacer()
                ProgressView().scaleEffect(1.3).tint(.nexusBlue)
                Spacer()
            } else if notifications.isEmpty {
                Spacer()
                emptyView
                Spacer()
            } else {
                ScrollView(showsIndicators: false) {
                    LazyVStack(spacing: 0) {
                        ForEach(groupedNotifications, id: \.0) { section in
                            // Section header
                            HStack {
                                Text(section.0)
                                    .font(.subheadline).bold()
                                    .foregroundColor(.primary)
                                Spacer()
                            }
                            .padding(.horizontal, 16)
                            .padding(.top, 16)
                            .padding(.bottom, 6)
                            
                            ForEach(section.1) { notif in
                                notificationRow(notif)
                                    .contentShape(Rectangle())
                                    .onTapGesture { handleTap(notif) }
                                    .swipeActions(edge: .trailing) {
                                        Button(role: .destructive) {
                                            Task { await deleteNotif(id: notif.id) }
                                        } label: {
                                            Label("Supprimer", systemImage: "trash")
                                        }
                                    }
                            }
                        }
                    }
                    .padding(.bottom, 20)
                }
                .refreshable { await loadNotifications() }
            }
        }
        .background(Color(uiColor: .systemGroupedBackground))
        .navigationBarHidden(true)
        .onAppear {
            Task {
                await authVM.checkSession()
                await loadNotifications()
                await subscribeRealtime()
            }
        }
        .onDisappear { realtimeTask?.cancel() }
    }
    
    // MARK: - Header style Instagram
    
    var headerView: some View {
        VStack(spacing: 0) {
            HStack {
                Text("Notifications")
                    .font(.system(size: 24, weight: .bold))
                
                if unreadCount > 0 {
                    Text("\(unreadCount)")
                        .font(.caption2).bold()
                        .foregroundColor(.white)
                        .frame(width: 22, height: 22)
                        .background(Color.red)
                        .clipShape(Circle())
                }
                
                Spacer()
                
                // Bell avec cercle
                ZStack {
                    Circle()
                        .fill(Color.nexusBlue.opacity(0.1))
                        .frame(width: 40, height: 40)
                    Image(systemName: unreadCount > 0 ? "bell.badge.fill" : "bell.fill")
                        .font(.system(size: 18))
                        .foregroundColor(.nexusBlue)
                }
                
                if !notifications.isEmpty {
                    Button(action: { Task { await markAllRead() } }) {
                        Image(systemName: "checkmark.circle")
                            .font(.system(size: 20))
                            .foregroundColor(.gray)
                    }
                }
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 12)
            
            Divider()
        }
        .background(Color(uiColor: .systemBackground))
    }
    
    // MARK: - Empty State
    
    var emptyView: some View {
        VStack(spacing: 16) {
            ZStack {
                Circle()
                    .fill(Color.gray.opacity(0.08))
                    .frame(width: 100, height: 100)
                Image(systemName: "bell.slash")
                    .font(.system(size: 40))
                    .foregroundColor(.gray.opacity(0.4))
            }
            Text("Aucune notification")
                .font(.headline).foregroundColor(.gray)
            Text("Tes activites apparaitront ici")
                .font(.subheadline).foregroundColor(.gray.opacity(0.7))
        }
    }
    
    // MARK: - Notification Row
    
    func notificationRow(_ notif: NexusNotification) -> some View {
        HStack(alignment: .top, spacing: 12) {
            // Icone dans un cercle colore
            ZStack {
                Circle()
                    .fill(iconColor(type: notif.type).opacity(0.12))
                    .frame(width: 48, height: 48)
                Image(systemName: iconName(type: notif.type))
                    .font(.system(size: 18, weight: .semibold))
                    .foregroundColor(iconColor(type: notif.type))
            }
            
            // Contenu
            VStack(alignment: .leading, spacing: 4) {
                HStack(alignment: .top) {
                    // Texte principal (titre en gras dans le message)
                    (Text(notif.title).bold() + Text(" ") + Text(notif.message))
                        .font(.subheadline)
                        .foregroundColor(.primary)
                        .lineLimit(3)
                    
                    Spacer(minLength: 4)
                }
                
                // Temps + badge non lu
                HStack(spacing: 6) {
                    Text(notif.timeAgo)
                        .font(.caption)
                        .foregroundColor(.gray)
                    
                    if !notif.is_read {
                        Circle()
                            .fill(Color.nexusBlue)
                            .frame(width: 6, height: 6)
                    }
                }
                
                // Actions speciales pour friend_request
                if notif.type == Constants.NotificationType.friendRequest {
                    HStack(spacing: 10) {
                        Button(action: { Task { await respondToFriend(notif: notif, accept: true) } }) {
                            Text("Accepter")
                                .font(.caption).bold()
                                .padding(.horizontal, 16).padding(.vertical, 7)
                                .background(Color.nexusBlue)
                                .foregroundColor(.white)
                                .cornerRadius(8)
                        }.buttonStyle(.plain)
                        
                        Button(action: { Task { await respondToFriend(notif: notif, accept: false) } }) {
                            Text("Refuser")
                                .font(.caption).bold()
                                .padding(.horizontal, 16).padding(.vertical, 7)
                                .background(Color(.systemGray5))
                                .foregroundColor(.primary)
                                .cornerRadius(8)
                        }.buttonStyle(.plain)
                    }
                    .padding(.top, 4)
                }
            }
            
            // Chevron pour indiquer que c'est cliquable (sauf friend_request)
            if notif.type != Constants.NotificationType.friendRequest {
                Image(systemName: "chevron.right")
                    .font(.caption)
                    .foregroundColor(.gray.opacity(0.5))
                    .padding(.top, 4)
            }
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 10)
        .background(!notif.is_read ? Color.nexusBlue.opacity(0.04) : Color.clear)
    }
    
    // MARK: - Navigation au clic
    
    func handleTap(_ notif: NexusNotification) {
        switch notif.type {
        case Constants.NotificationType.chat:
            // Ouvrir le chat du match
            if let matchId = notif.related_id {
                navManager.openChat(matchId: matchId)
            }
            
        case Constants.NotificationType.eventInvite,
             Constants.NotificationType.playerJoined,
             Constants.NotificationType.playerLeft,
             Constants.NotificationType.matchUpdate,
             Constants.NotificationType.matchFinished:
            // Ouvrir le detail du match
            if let matchId = notif.related_id {
                navManager.openMatch(id: matchId.uuidString)
            }
            
        case Constants.NotificationType.friendAccepted:
            // Ouvrir le profil de l'ami
            if let userId = notif.related_id {
                navManager.openUserProfile(userId: userId)
            }
            
        case Constants.NotificationType.privateMessage:
            // Ouvrir le chat prive
            if let userId = notif.related_id {
                // Extraire le pseudo du titre "Message de XXX"
                let pseudo = notif.title.replacingOccurrences(of: "Message de ", with: "")
                navManager.openPrivateChat(userId: userId, pseudo: pseudo)
            }
            
        case Constants.NotificationType.matchCancelled:
            // Rien a ouvrir, le match est supprime
            break
            
        case Constants.NotificationType.friendRequest:
            // Gere par les boutons Accepter/Refuser
            break
            
        default:
            break
        }
    }
    
    // MARK: - Helpers visuels
    
    func iconName(type: String) -> String {
        switch type {
        case Constants.NotificationType.chat: return "bubble.left.fill"
        case Constants.NotificationType.friendRequest: return "person.badge.plus"
        case Constants.NotificationType.friendAccepted: return "person.2.fill"
        case Constants.NotificationType.eventInvite: return "envelope.open.fill"
        case Constants.NotificationType.playerJoined: return "person.fill.badge.plus"
        case Constants.NotificationType.playerLeft: return "person.fill.xmark"
        case Constants.NotificationType.matchFinished: return "flag.checkered"
        case Constants.NotificationType.matchCancelled: return "xmark.circle.fill"
        case Constants.NotificationType.matchUpdate: return "pencil.circle.fill"
        case Constants.NotificationType.privateMessage: return "paperplane.fill"
        default: return "bell.fill"
        }
    }
    
    func iconColor(type: String) -> Color {
        switch type {
        case Constants.NotificationType.chat: return .blue
        case Constants.NotificationType.friendRequest: return .orange
        case Constants.NotificationType.friendAccepted: return .green
        case Constants.NotificationType.eventInvite: return .purple
        case Constants.NotificationType.playerJoined: return .green
        case Constants.NotificationType.playerLeft: return .red
        case Constants.NotificationType.matchFinished: return .nexusBlue
        case Constants.NotificationType.matchCancelled: return .red
        case Constants.NotificationType.matchUpdate: return .orange
        case Constants.NotificationType.privateMessage: return .purple
        default: return .gray
        }
    }
    
    // MARK: - Logique
    
    func loadNotifications() async {
        guard let uid = authVM.currentUser?.id else { return }
        isLoading = true
        do {
            self.notifications = try await supabase.from("notifications")
                .select().eq("user_id", value: uid.uuidString)
                .order("created_at", ascending: false)
                .limit(50)
                .execute().value
            
            unreadCount = notifications.filter { !$0.is_read }.count
            
            // Marquer tout comme lu
            if unreadCount > 0 {
                _ = try? await supabase.from("notifications")
                    .update(["is_read": true])
                    .eq("user_id", value: uid.uuidString).execute()
            }
            // Reset le badge de l'onglet
            navManager.unreadNotifCount = 0
        } catch { print("Erreur notifs: \(error)") }
        isLoading = false
    }
    
    func markAllRead() async {
        guard let uid = authVM.currentUser?.id else { return }
        _ = try? await supabase.from("notifications")
            .update(["is_read": true])
            .eq("user_id", value: uid.uuidString).execute()
        unreadCount = 0
        await loadNotifications()
    }
    
    func respondToFriend(notif: NexusNotification, accept: Bool) async {
        guard let friendId = notif.related_id, let myId = authVM.currentUser?.id else { return }
        do {
            if accept {
                try await supabase.from("amis")
                    .update(["statut": "valide"])
                    .eq("id_demandeur", value: friendId.uuidString)
                    .eq("id_receveur", value: myId.uuidString)
                    .execute()
                
                // Notifier le demandeur que sa demande a ete acceptee
                struct P: Decodable { let pseudo: String }
                let me: P = try await supabase.from("joueurs").select("pseudo").eq("id", value: myId).single().execute().value
                struct NotifIn: Encodable { let user_id: UUID; let type: String; let title: String; let message: String; let related_id: UUID }
                let notifAccept = NotifIn(
                    user_id: friendId,
                    type: Constants.NotificationType.friendAccepted,
                    title: "Demande acceptee",
                    message: "\(me.pseudo) a accepte votre demande d'ami",
                    related_id: myId
                )
                _ = try? await supabase.from("notifications").insert(notifAccept).execute()
            } else {
                try await supabase.from("amis").delete()
                    .eq("id_demandeur", value: friendId.uuidString)
                    .eq("id_receveur", value: myId.uuidString)
                    .execute()
            }
            await deleteNotif(id: notif.id)
        } catch { print("Erreur reponse ami: \(error)") }
    }
    
    func deleteNotif(id: UUID) async {
        _ = try? await supabase.from("notifications").delete().eq("id", value: id).execute()
        await loadNotifications()
    }
    
    func subscribeRealtime() async {
        guard let uid = authVM.currentUser?.id else { return }
        realtimeTask?.cancel()
        realtimeTask = Task {
            let channel = supabase.channel("notifs_\(uid.uuidString.prefix(8))")
            let changes = channel.postgresChange(InsertAction.self, schema: "public", table: "notifications", filter: "user_id=eq.\(uid.uuidString)")
            
            await channel.subscribe()
            
            for await _ in changes {
                await loadNotifications()
            }
        }
    }
}
