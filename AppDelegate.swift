//
//  NexusSportApp.swift - Partie AppDelegate
//

import SwiftUI
import Supabase
import UserNotifications

class appDelegate: NSObject, UIApplicationDelegate, UNUserNotificationCenterDelegate {
    
    func application(_ application: UIApplication, didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey : Any]? = nil) -> Bool {
        print("🚀 App démarrée")
        
        let center = UNUserNotificationCenter.current()
        center.delegate = self
        center.requestAuthorization(options: [.alert, .badge, .sound]) { granted, error in
            print("🔔 Permission notifications : \(granted)")
            if let error = error {
                print("❌ Erreur permission : \(error)")
            }
        }
        application.registerForRemoteNotifications()
        
        // 🆕 Vérifier si l'app a été lancée via une notification
        if let notification = launchOptions?[.remoteNotification] as? [String: AnyObject] {
            print("📲 App lancée depuis une notification")
            handleNotificationData(notification)
        }
        
        return true
    }
    
    func application(_ application: UIApplication, didRegisterForRemoteNotificationsWithDeviceToken deviceToken: Data) {
        let tokenParts = deviceToken.map { data in String(format: "%02.2hhx", data) }
        let tokenString = tokenParts.joined()
        print("📲 Token reçu: \(tokenString)")
        
        // Sauvegarder le token avec un délai pour s'assurer que l'authentification est prête
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.5) {
            self.saveTokenToSupabase(token: tokenString)
        }
    }
    
    func application(_ application: UIApplication, didFailToRegisterForRemoteNotificationsWithError error: Error) {
        print("❌ Erreur token: \(error)")
    }
    
    // Quand l'app est en FOREGROUND
    func userNotificationCenter(_ center: UNUserNotificationCenter, willPresent notification: UNNotification, withCompletionHandler completionHandler: @escaping (UNNotificationPresentationOptions) -> Void) {
        print("📬 Notification reçue en FOREGROUND")
        completionHandler([.banner, .sound, .badge])
    }
    
    // Quand on CLIQUE sur une notification
    func userNotificationCenter(_ center: UNUserNotificationCenter, didReceive response: UNNotificationResponse, withCompletionHandler completionHandler: @escaping () -> Void) {
        print("👆 Notification cliquée !")
        let userInfo = response.notification.request.content.userInfo
        handleNotificationData(userInfo)
        completionHandler()
    }
    
    // Traitement des données de notification
    private func handleNotificationData(_ userInfo: [AnyHashable: Any]) {
        var matchIdString: String?
        
        if let id = userInfo["matchId"] as? String {
            matchIdString = id
        } else if let id = userInfo["match_id"] as? String {
            matchIdString = id
        } else if let customData = userInfo["data"] as? [String: Any],
                  let id = customData["matchId"] as? String {
            matchIdString = id
        }
        
        if let matchId = matchIdString {
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) {
                print("🚀 Ouverture du match : \(matchId)")
                NavigationManager.shared.openMatch(id: matchId)
            }
        }
    }
    
    // --- SAUVEGARDE INTELLIGENTE DU TOKEN ---
    // Utilise la fonction SQL 'register_user_token' pour supprimer les anciens appareils
    func saveTokenToSupabase(token: String) {
        Task {
            do {
                // Système de tentative pour récupérer l'ID utilisateur si l'app vient de s'ouvrir
                var attempts = 0
                var userId: UUID?
                
                while userId == nil && attempts < 5 {
                    if let user = try? await supabase.auth.session.user.id {
                        userId = user
                        break
                    }
                    attempts += 1
                    try? await Task.sleep(nanoseconds: 500_000_000) // 0.5s pause
                }
                
                guard userId != nil else {
                    print("❌ Pas d'utilisateur connecté, Token non enregistré (Normal si sur écran Login)")
                    return
                }
                
                print("🔄 Enregistrement du Token unique pour cet appareil...")
                
                // APPEL RPC : C'est ici que la magie opère.
                // Cette fonction SQL supprime les vieux tokens et ajoute celui-ci.
                try await supabase.database
                    .rpc("register_user_token", params: ["p_token": token])
                    .execute()
                
                print("✅ Token unique enregistré (Anciens appareils nettoyés)")
                
            } catch {
                print("❌ Erreur sauvegarde token : \(error)")
            }
        }
    }
}
