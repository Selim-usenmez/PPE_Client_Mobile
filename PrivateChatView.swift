//
//  PrivateChatView.swift
//  NexusSport
//
//  Messages privés 1-to-1
//

import SwiftUI
import Supabase

struct PrivateMessage: Identifiable, Decodable, Equatable {
    let id: UUID
    let sender_id: UUID
    let receiver_id: UUID
    let content: String
    let created_at: String
    let is_read: Bool?
    
    static func == (lhs: PrivateMessage, rhs: PrivateMessage) -> Bool {
        lhs.id == rhs.id
    }
}

struct PrivateChatView: View {
    let otherUserId: UUID
    let otherPseudo: String
    @StateObject private var authVM = AuthViewModel()
    
    @State private var messages: [PrivateMessage] = []
    @State private var text = ""
    @State private var isLoading = true
    @State private var realtimeTask: Task<Void, Never>?
    
    var body: some View {
        VStack(spacing: 0) {
            // Messages
            ScrollViewReader { proxy in
                List(messages) { msg in
                    HStack {
                        if msg.sender_id == authVM.currentUser?.id {
                            // Mon message
                            Spacer()
                            Text(msg.content)
                                .padding(10)
                                .background(Color.nexusBlue)
                                .foregroundColor(.white)
                                .cornerRadius(12)
                        } else {
                            // Message de l'autre
                            Text(msg.content)
                                .padding(10)
                                .background(Color(.systemGray5))
                                .cornerRadius(12)
                            Spacer()
                        }
                    }
                    .listRowSeparator(.hidden)
                    .id(msg.id)
                }
                .listStyle(.plain)
                .onChange(of: messages) {
                    if let lastId = messages.last?.id {
                        withAnimation { proxy.scrollTo(lastId, anchor: .bottom) }
                    }
                }
            }
            
            // Zone de saisie
            HStack(spacing: 10) {
                TextField("Message...", text: $text)
                    .textFieldStyle(.roundedBorder)
                
                Button(action: sendMessage) {
                    Image(systemName: "paperplane.fill")
                        .font(.system(size: 18))
                        .foregroundColor(text.isEmpty ? .gray : .nexusBlue)
                }
                .disabled(text.isEmpty)
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 8)
            .background(Color(.systemBackground))
        }
        .navigationTitle(otherPseudo)
        .navigationBarTitleDisplayMode(.inline)
        .task {
            await authVM.checkSession()
            await loadMessages()
            await markAsRead()
            await subscribe()
        }
        .onDisappear {
            realtimeTask?.cancel()
        }
    }
    
    // MARK: - Load
    
    func loadMessages() async {
        guard let myId = authVM.currentUser?.id else { isLoading = false; return }
        do {
            messages = try await supabase.from("private_messages")
                .select()
                .or("and(sender_id.eq.\(myId),receiver_id.eq.\(otherUserId)),and(sender_id.eq.\(otherUserId),receiver_id.eq.\(myId))")
                .order("created_at", ascending: true)
                .execute().value
        } catch {
            print("Err load PM: \(error)")
        }
        isLoading = false
    }
    
    func markAsRead() async {
        guard let myId = authVM.currentUser?.id else { return }
        _ = try? await supabase.from("private_messages")
            .update(["is_read": true])
            .eq("sender_id", value: otherUserId)
            .eq("receiver_id", value: myId)
            .eq("is_read", value: false)
            .execute()
    }
    
    // MARK: - Realtime
    
    func subscribe() async {
        realtimeTask?.cancel()
        realtimeTask = Task {
            let channel = supabase.channel("pm_\(otherUserId.uuidString.prefix(8))")
            let insertions = channel.postgresChange(
                InsertAction.self,
                schema: "public",
                table: "private_messages"
            )
            
            await channel.subscribe()
            
            for await _ in insertions {
                await loadMessages()
                await markAsRead()
            }
        }
    }
    
    // MARK: - Send
    
    func sendMessage() {
        guard let myId = authVM.currentUser?.id, !text.isEmpty else { return }
        let content = text
        text = ""
        
        Task {
            do {
                struct PMIn: Encodable {
                    let sender_id: UUID
                    let receiver_id: UUID
                    let content: String
                }
                try await supabase.from("private_messages")
                    .insert(PMIn(sender_id: myId, receiver_id: otherUserId, content: content))
                    .execute()
                
                await loadMessages()
                
                // Envoyer notification
                struct PseudoOnly: Decodable { let pseudo: String }
                let p: PseudoOnly = try await supabase.from("joueurs")
                    .select("pseudo").eq("id", value: myId).single().execute().value
                
                struct NotifIn: Encodable {
                    let user_id: UUID; let type: String; let title: String
                    let message: String; let related_id: UUID
                }
                try await supabase.from("notifications")
                    .insert(NotifIn(
                        user_id: otherUserId,
                        type: Constants.NotificationType.privateMessage,
                        title: "Message de \(p.pseudo)",
                        message: content,
                        related_id: myId
                    ))
                    .execute()
                
            } catch {
                print("Err send PM: \(error)")
            }
        }
    }
}

// MARK: - Liste des conversations

struct ConversationsListView: View {
    @StateObject private var authVM = AuthViewModel()
    @State private var conversations: [Conversation] = []
    @State private var isLoading = true
    
    var body: some View {
        Group {
            if isLoading {
                ProgressView("Chargement...")
            } else if conversations.isEmpty {
                VStack(spacing: 16) {
                    Image(systemName: "bubble.left.and.bubble.right")
                        .font(.system(size: 40)).foregroundColor(.gray)
                    Text("Aucune conversation")
                        .font(.subheadline).foregroundColor(.gray)
                    Text("Visitez un profil pour envoyer un message")
                        .font(.caption).foregroundColor(.gray)
                }
                .padding(.top, 60)
            } else {
                List(conversations) { conv in
                    NavigationLink(destination: PrivateChatView(otherUserId: conv.userId, otherPseudo: conv.pseudo)) {
                        HStack(spacing: 12) {
                            // Avatar
                            if let urlString = conv.avatarUrl, let url = URL(string: urlString) {
                                AsyncImage(url: url) { phase in
                                    if let img = phase.image {
                                        img.resizable().scaledToFill()
                                    } else {
                                        Color.gray.opacity(0.3)
                                    }
                                }
                                .frame(width: 44, height: 44)
                                .clipShape(Circle())
                            } else {
                                Image(systemName: "person.circle.fill")
                                    .resizable()
                                    .frame(width: 44, height: 44)
                                    .foregroundColor(.gray)
                            }
                            
                            VStack(alignment: .leading, spacing: 3) {
                                HStack {
                                    Text(conv.pseudo).font(.subheadline).bold()
                                    Spacer()
                                    Text(conv.timeAgo)
                                        .font(.caption2).foregroundColor(.gray)
                                }
                                Text(conv.lastMessage)
                                    .font(.caption)
                                    .foregroundColor(conv.unread ? .primary : .gray)
                                    .lineLimit(1)
                                    .fontWeight(conv.unread ? .semibold : .regular)
                            }
                            
                            if conv.unread {
                                Circle()
                                    .fill(Color.nexusBlue)
                                    .frame(width: 10, height: 10)
                            }
                        }
                    }
                }
                .listStyle(.plain)
            }
        }
        .navigationTitle("Messages")
        .task {
            await authVM.checkSession()
            await loadConversations()
        }
    }
    
    func loadConversations() async {
        guard let myId = authVM.currentUser?.id else { isLoading = false; return }
        do {
            // Récupérer tous les messages privés où je suis impliqué
            let allMessages: [PrivateMessage] = try await supabase.from("private_messages")
                .select()
                .or("sender_id.eq.\(myId),receiver_id.eq.\(myId)")
                .order("created_at", ascending: false)
                .execute().value
            
            // Grouper par conversation (l'autre personne)
            var convMap: [UUID: (lastMsg: PrivateMessage, unread: Bool)] = [:]
            
            for msg in allMessages {
                let otherId = msg.sender_id == myId ? msg.receiver_id : msg.sender_id
                if convMap[otherId] == nil {
                    let unread = msg.receiver_id == myId && msg.is_read != true
                    convMap[otherId] = (lastMsg: msg, unread: unread)
                }
            }
            
            // Récupérer les profils
            let otherIds = Array(convMap.keys).map { $0.uuidString }
            guard !otherIds.isEmpty else {
                isLoading = false
                return
            }
            
            let profiles: [SocialUser] = try await supabase.from("joueurs")
                .select("id, pseudo, avatar_url, niveau")
                .in("id", values: otherIds)
                .execute().value
            
            let profileMap = Dictionary(uniqueKeysWithValues: profiles.map { ($0.id, $0) })
            
            var convs: [Conversation] = []
            for (otherId, data) in convMap {
                let prof = profileMap[otherId]
                convs.append(Conversation(
                    userId: otherId,
                    pseudo: prof?.pseudo ?? "Inconnu",
                    avatarUrl: prof?.avatar_url,
                    lastMessage: data.lastMsg.content,
                    timeAgo: formatTimeAgo(data.lastMsg.created_at),
                    unread: data.unread
                ))
            }
            
            // Trier par dernier message (les non lus en premier, puis par date)
            convs.sort { a, b in
                if a.unread != b.unread { return a.unread }
                return false
            }
            
            conversations = convs
        } catch {
            print("Err conversations: \(error)")
        }
        isLoading = false
    }
    
    func formatTimeAgo(_ dateStr: String) -> String {
        let formatters = [
            "yyyy-MM-dd'T'HH:mm:ss.SSSZ",
            "yyyy-MM-dd'T'HH:mm:ssZ",
            "yyyy-MM-dd'T'HH:mm:ss"
        ]
        for fmt in formatters {
            let df = DateFormatter()
            df.dateFormat = fmt
            df.locale = Locale(identifier: "en_US_POSIX")
            df.timeZone = TimeZone(secondsFromGMT: 0)
            if let date = df.date(from: dateStr) {
                let interval = Date().timeIntervalSince(date)
                if interval < 60 { return "À l'instant" }
                if interval < 3600 { return "\(Int(interval/60))min" }
                if interval < 86400 { return "\(Int(interval/3600))h" }
                if interval < 604800 { return "\(Int(interval/86400))j" }
                let display = DateFormatter()
                display.dateFormat = "dd/MM"
                return display.string(from: date)
            }
        }
        return ""
    }
}

struct Conversation: Identifiable {
    let id = UUID()
    let userId: UUID
    let pseudo: String
    let avatarUrl: String?
    let lastMessage: String
    let timeAgo: String
    let unread: Bool
}
