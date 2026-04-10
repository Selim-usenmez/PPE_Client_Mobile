//
//  NavigationManager.swift
//  NexusSport
//

import SwiftUI
import Combine
import Supabase

enum DeepLinkDestination: Equatable {
    case matchDetail(UUID)
    case chat(UUID)
    case social
    case privateChat(userId: UUID, pseudo: String)
    case userProfile(UUID)
    case none
}

struct InAppBanner: Equatable {
    let icon: String
    let title: String
    let message: String
    let color: Color
}

class NavigationManager: ObservableObject {
    static let shared = NavigationManager()
    
    @Published var matchIdToOpen: UUID?
    @Published var showDeepLinkSheet: Bool = false
    @Published var selectedTab: Int = 0
    @Published var deepLinkDestination: DeepLinkDestination = .none
    
    // Badge compteur non-lus
    @Published var unreadNotifCount: Int = 0
    
    // Banner in-app
    @Published var currentBanner: InAppBanner?
    @Published var showBanner: Bool = false
    
    func openMatch(id: String) {
        if let uuid = UUID(uuidString: id) {
            DispatchQueue.main.async {
                AppDelegate.pendingDeepLinkMatchId = nil
                self.deepLinkDestination = .matchDetail(uuid)
                self.matchIdToOpen = uuid
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) {
                    self.showDeepLinkSheet = true
                }
            }
        }
    }
    
    func openChat(matchId: UUID) {
        DispatchQueue.main.async {
            AppDelegate.pendingDeepLinkMatchId = nil
            self.deepLinkDestination = .chat(matchId)
            self.matchIdToOpen = matchId
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) {
                self.showDeepLinkSheet = true
            }
        }
    }
    
    func openPrivateChat(userId: UUID, pseudo: String) {
        DispatchQueue.main.async {
            self.deepLinkDestination = .privateChat(userId: userId, pseudo: pseudo)
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) {
                self.showDeepLinkSheet = true
            }
        }
    }
    
    func openUserProfile(userId: UUID) {
        DispatchQueue.main.async {
            self.deepLinkDestination = .userProfile(userId)
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) {
                self.showDeepLinkSheet = true
            }
        }
    }
    
    func navigateToTab(_ tab: Int) {
        DispatchQueue.main.async {
            self.selectedTab = tab
        }
    }
    
    func closeDeepLink() {
        showDeepLinkSheet = false
        matchIdToOpen = nil
        deepLinkDestination = .none
    }
    
    // Charger le compteur de non-lus depuis Supabase
    func refreshUnreadCount() {
        Task {
            guard let uid = try? await supabase.auth.session.user.id else { return }
            do {
                let count = try await supabase.from("notifications")
                    .select("id", head: true, count: .exact)
                    .eq("user_id", value: uid.uuidString)
                    .eq("is_read", value: false)
                    .execute()
                    .count ?? 0
                await MainActor.run {
                    self.unreadNotifCount = count
                }
            } catch {
                print("Err unread count: \(error)")
            }
        }
    }
    
    // Afficher un banner in-app
    func showInAppBanner(type: String, title: String, message: String) {
        let icon: String
        let color: Color
        switch type {
        case Constants.NotificationType.chat:
            icon = "bubble.left.fill"; color = .blue
        case Constants.NotificationType.friendRequest:
            icon = "person.badge.plus"; color = .orange
        case Constants.NotificationType.friendAccepted:
            icon = "person.2.fill"; color = .green
        case Constants.NotificationType.eventInvite:
            icon = "envelope.open.fill"; color = .purple
        case Constants.NotificationType.playerJoined:
            icon = "person.fill.badge.plus"; color = .green
        case Constants.NotificationType.playerLeft:
            icon = "person.fill.xmark"; color = .red
        case Constants.NotificationType.matchFinished:
            icon = "flag.checkered"; color = .blue
        case Constants.NotificationType.matchCancelled:
            icon = "xmark.circle.fill"; color = .red
        case Constants.NotificationType.privateMessage:
            icon = "paperplane.fill"; color = .purple
        default:
            icon = "bell.fill"; color = .gray
        }
        
        DispatchQueue.main.async {
            self.currentBanner = InAppBanner(icon: icon, title: title, message: message, color: color)
            withAnimation(.spring()) {
                self.showBanner = true
            }
            // Disparait apres 2 secondes
            DispatchQueue.main.asyncAfter(deadline: .now() + 2.0) {
                withAnimation(.spring()) {
                    self.showBanner = false
                }
            }
        }
    }
}
