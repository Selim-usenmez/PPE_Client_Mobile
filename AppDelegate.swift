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
        
        // Sauvegarder le token avec un délai pour laisser l'auth se charger
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.0) {
            print("🔥 Appel saveTokenToSupabase après délai...")
            self.saveTokenToSupabase(token: tokenString)
        }
    }
    
    func application(_ application: UIApplication, didFailToRegisterForRemoteNotificationsWithError error: Error) {
        print("❌ Erreur token: \(error)")
    }
    
    // 🆕 Quand l'app est en FOREGROUND et qu'on reçoit une notif
    func userNotificationCenter(_ center: UNUserNotificationCenter, willPresent notification: UNNotification, withCompletionHandler completionHandler: @escaping (UNNotificationPresentationOptions) -> Void) {
        print("📬 Notification reçue en FOREGROUND")
        completionHandler([.banner, .sound, .badge])
    }
    
    // 🆕 Quand on CLIQUE sur une notification (app fermée, background ou foreground)
    func userNotificationCenter(_ center: UNUserNotificationCenter, didReceive response: UNNotificationResponse, withCompletionHandler completionHandler: @escaping () -> Void) {
        
        print("👆 Notification cliquée !")
        let userInfo = response.notification.request.content.userInfo
        
        // Debug : afficher toutes les données reçues
        print("📦 Données reçues : \(userInfo)")
        
        handleNotificationData(userInfo)
        
        completionHandler()
    }
    
    // 🆕 Fonction centralisée pour traiter les données de notification
    private func handleNotificationData(_ userInfo: [AnyHashable: Any]) {
        // Essayer différentes clés possibles
        var matchIdString: String?
        
        if let id = userInfo["matchId"] as? String {
            matchIdString = id
            print("✅ matchId trouvé : \(id)")
        } else if let id = userInfo["match_id"] as? String {
            matchIdString = id
            print("✅ match_id trouvé : \(id)")
        } else if let customData = userInfo["data"] as? [String: Any],
                  let id = customData["matchId"] as? String {
            matchIdString = id
            print("✅ matchId trouvé dans data : \(id)")
        } else {
            print("❌ Aucun matchId trouvé dans la notification")
            print("📦 Structure complète : \(userInfo)")
        }
        
        if let matchId = matchIdString {
            // Petit délai pour laisser l'app se charger
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) {
                print("🚀 Ouverture du match : \(matchId)")
                NavigationManager.shared.openMatch(id: matchId)
            }
        }
    }
    
    func saveTokenToSupabase(token: String) {
        Task {
            do {
                print("🔍 Tentative sauvegarde token...")
                
                // Attendre que la session soit chargée
                var attempts = 0
                var userId: UUID?
                
                while userId == nil && attempts < 10 {
                    if let user = try? await supabase.auth.session.user.id {
                        userId = user
                        break
                    }
                    attempts += 1
                    print("⏳ Attente session... tentative \(attempts)")
                    try? await Task.sleep(nanoseconds: 500_000_000) // 0.5 secondes
                }
                
                guard let userId = userId else {
                    print("❌ Pas d'utilisateur connecté après 10 tentatives")
                    return
                }
                
                print("✅ User ID trouvé: \(userId)")
                
                struct TokenEntry: Encodable {
                    let user_id: UUID
                    let token: String
                }
                
                try await supabase.database
                    .from("user_tokens")
                    .upsert(TokenEntry(user_id: userId, token: token), onConflict: "user_id, token")
                    .execute()
                
                print("✅ Token sauvegardé dans Supabase")
            } catch {
                print("❌ Erreur sauvegarde token : \(error)")
            }
        }
    }
}
