//
//  AppDelegate.swift
//  NexusSport
//

import SwiftUI
import Supabase
import UserNotifications

class AppDelegate: NSObject, UIApplicationDelegate, UNUserNotificationCenterDelegate {
    
    func application(_ application: UIApplication, didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey : Any]? = nil) -> Bool {
        let center = UNUserNotificationCenter.current()
        center.delegate = self
        center.requestAuthorization(options: [.alert, .badge, .sound]) { granted, error in
            print("Permission notifications : \(granted)")
        }
        application.registerForRemoteNotifications()
        
        if let notification = launchOptions?[.remoteNotification] as? [String: AnyObject] {
            handleNotificationData(notification, fromColdStart: true)
        }
        
        return true
    }
    
    static var pendingDeviceToken: String?
    static var pendingDeepLinkMatchId: String?
    static var pendingDeepLinkType: String?
    
    func application(_ application: UIApplication, didRegisterForRemoteNotificationsWithDeviceToken deviceToken: Data) {
        let tokenString = deviceToken.map { String(format: "%02.2hhx", $0) }.joined()
        AppDelegate.pendingDeviceToken = tokenString
        DispatchQueue.main.asyncAfter(deadline: .now() + 2.0) {
            self.saveTokenToSupabase(token: tokenString)
        }
    }
    
    func application(_ application: UIApplication, didFailToRegisterForRemoteNotificationsWithError error: Error) {
        print("Erreur token: \(error)")
    }
    
    // FOREGROUND : notification recue pendant que l'app est ouverte
    // On ne montre PAS le banner systeme, on montre notre propre banner in-app
    func userNotificationCenter(_ center: UNUserNotificationCenter, willPresent notification: UNNotification, withCompletionHandler completionHandler: @escaping (UNNotificationPresentationOptions) -> Void) {
        let userInfo = notification.request.content.userInfo
        let title = notification.request.content.title
        let body = notification.request.content.body
        
        // Extraire le type
        var notifType = "default"
        if let custom = userInfo["custom"] as? [String: Any], let t = custom["type"] as? String {
            notifType = t
        }
        
        // Afficher le banner in-app
        NavigationManager.shared.showInAppBanner(type: notifType, title: title, message: body)
        
        // Incrementer le badge
        NavigationManager.shared.refreshUnreadCount()
        
        // Montrer aussi le banner systeme (son + badge)
        completionHandler([.sound, .badge])
    }
    
    // CLIC sur une notification push (app en background ou fermee)
    func userNotificationCenter(_ center: UNUserNotificationCenter, didReceive response: UNNotificationResponse, withCompletionHandler completionHandler: @escaping () -> Void) {
        let userInfo = response.notification.request.content.userInfo
        handleNotificationData(userInfo, fromColdStart: false)
        completionHandler()
    }
    
    private func handleNotificationData(_ userInfo: [AnyHashable: Any], fromColdStart: Bool) {
        var matchIdString: String?
        var notifType: String = "event_invite"
        
        // Extraire matchId
        if let id = userInfo["matchId"] as? String {
            matchIdString = id
        } else if let custom = userInfo["custom"] as? [String: Any] {
            if let id = custom["matchId"] as? String { matchIdString = id }
            if let t = custom["type"] as? String { notifType = t }
        } else if let id = userInfo["match_id"] as? String {
            matchIdString = id
        }
        
        guard let matchId = matchIdString else { return }
        
        AppDelegate.pendingDeepLinkMatchId = matchId
        AppDelegate.pendingDeepLinkType = notifType
        
        // Tenter d'ouvrir avec delais croissants
        for delay in [0.5, 1.5, 3.0] {
            DispatchQueue.main.asyncAfter(deadline: .now() + delay) {
                guard AppDelegate.pendingDeepLinkMatchId != nil else { return }
                Self.consumePendingDeepLink()
            }
        }
    }
    
    static func consumePendingDeepLink() {
        guard let matchId = pendingDeepLinkMatchId else { return }
        let type = pendingDeepLinkType ?? "event_invite"
        pendingDeepLinkMatchId = nil
        pendingDeepLinkType = nil
        
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) {
            if type == Constants.NotificationType.chat {
                if let uuid = UUID(uuidString: matchId) {
                    NavigationManager.shared.openChat(matchId: uuid)
                }
            } else if type == Constants.NotificationType.privateMessage {
                if let uuid = UUID(uuidString: matchId) {
                    NavigationManager.shared.openPrivateChat(userId: uuid, pseudo: "Message")
                }
            } else {
                NavigationManager.shared.openMatch(id: matchId)
            }
        }
    }
    
    // --- SAUVEGARDE DU TOKEN ---
    func saveTokenToSupabase(token: String) {
        Task {
            var attempts = 0
            var userId: UUID?
            while userId == nil && attempts < 8 {
                if let user = try? await supabase.auth.session.user.id {
                    userId = user; break
                }
                attempts += 1
                try? await Task.sleep(nanoseconds: 1_000_000_000)
            }
            guard userId != nil else { return }
            _ = try? await supabase.rpc("register_user_token", params: ["p_token": token]).execute()
        }
    }
    
    static func registerPendingToken() {
        guard let token = pendingDeviceToken else { return }
        let delegate = UIApplication.shared.delegate as? AppDelegate
        delegate?.saveTokenToSupabase(token: token)
    }
}
