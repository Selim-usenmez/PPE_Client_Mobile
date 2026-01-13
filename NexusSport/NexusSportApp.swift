//
//  NexusSportApp.swift
//  NexusSport
//

import SwiftUI
import Supabase
import UserNotifications

// 1. APP DELEGATE
class AppDelegate: NSObject, UIApplicationDelegate, UNUserNotificationCenterDelegate {
    
    func application(_ application: UIApplication, didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey : Any]? = nil) -> Bool {
        let center = UNUserNotificationCenter.current()
        center.delegate = self
        // On demande la permission
        center.requestAuthorization(options: [.alert, .badge, .sound]) { granted, error in
            print("🔔 Permission notifs : \(granted)")
        }
        application.registerForRemoteNotifications()
        return true
    }
    
    // Enregistrement du Token
    func application(_ application: UIApplication, didRegisterForRemoteNotificationsWithDeviceToken deviceToken: Data) {
        let tokenParts = deviceToken.map { data in String(format: "%02.2hhx", data) }
        let tokenString = tokenParts.joined()
        print("📲 Token: \(tokenString)")
        saveTokenToSupabase(token: tokenString)
    }
    
    func application(_ application: UIApplication, didFailToRegisterForRemoteNotificationsWithError error: Error) {
        print("Erreur token: \(error)")
    }
    
    // CLIC SUR LA NOTIF
    func userNotificationCenter(_ center: UNUserNotificationCenter, didReceive response: UNNotificationResponse, withCompletionHandler completionHandler: @escaping () -> Void) {
        let userInfo = response.notification.request.content.userInfo
        
        // 👇 ICI : On remet le badge à 0 dès qu'on clique
        UIApplication.shared.applicationIconBadgeNumber = 0
        
        if let matchIdString = userInfo["matchId"] as? String {
            print("🚀 Deep Link détecté ! On demande l'ouverture.")
            NavigationManager.shared.openMatch(id: matchIdString)
        }
        completionHandler()
    }
    
    // NOTIF PENDANT QUE L'APP EST OUVERTE
    func userNotificationCenter(_ center: UNUserNotificationCenter, willPresent notification: UNNotification, withCompletionHandler completionHandler: @escaping (UNNotificationPresentationOptions) -> Void) {
        completionHandler([.banner, .sound, .list])
    }
    
    func saveTokenToSupabase(token: String) {
        Task {
            guard let userId = try? await supabase.auth.session.user.id else { return }
            struct TokenEntry: Encodable { let user_id: UUID; let token: String }
            try? await supabase.database.from("user_tokens").upsert(TokenEntry(user_id: userId, token: token), onConflict: "user_id, token").execute()
        }
    }
}

// 2. MAIN APP
@main
struct NexusSportApp: App {
    @UIApplicationDelegateAdaptor(AppDelegate.self) var appDelegate
    
    // On utilise l'instance PARTAGÉE
    @StateObject var navManager = NavigationManager.shared
    
    // 👇 Ce truc sert à savoir si l'app est active, en arrière-plan, ou fermée
    @Environment(\.scenePhase) var scenePhase
    
    var body: some Scene {
        WindowGroup {
            SplashScreenView()
                .environmentObject(navManager)
                .preferredColorScheme(.light)
                
                // Gestion de l'ouverture du Chat (Deep Link)
                .fullScreenCover(isPresented: $navManager.showDeepLinkSheet) {
                    if let mid = navManager.matchIdToOpen {
                        NavigationView {
                            ChatView(matchId: mid)
                                .toolbar {
                                    ToolbarItem(placement: .navigationBarLeading) {
                                        Button("Fermer") {
                                            navManager.showDeepLinkSheet = false
                                        }
                                    }
                                }
                        }
                    }
                }
        }
        // 👇 NETTOYAGE DU BADGE QUAND L'APP DEVIENT ACTIVE 👇
        .onChange(of: scenePhase) { newPhase in
            if newPhase == .active {
                print("👀 L'application est au premier plan -> Reset Badge")
                // 1. Enlève le petit "1" rouge sur l'icône
                UIApplication.shared.applicationIconBadgeNumber = 0
                // 2. Enlève les notifs du centre de notifications (le volet du haut)
                UNUserNotificationCenter.current().removeAllDeliveredNotifications()
            }
        }
    }
}
