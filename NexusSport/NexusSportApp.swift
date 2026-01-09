//
//  NexusSportApp.swift
//  NexusSport
//

import SwiftUI
import Supabase
import UserNotifications

// --- 1. GESTION DES NOTIFICATIONS (APP DELEGATE) ---
class AppDelegate: NSObject, UIApplicationDelegate {
    
    func application(_ application: UIApplication, didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey : Any]? = nil) -> Bool {
        // Demander la permission
        UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .badge, .sound]) { granted, error in
            print("Permission notifs : \(granted)")
        }
        application.registerForRemoteNotifications()
        return true
    }
    
    // Succès : On reçoit le token
    func application(_ application: UIApplication, didRegisterForRemoteNotificationsWithDeviceToken deviceToken: Data) {
        let tokenParts = deviceToken.map { data in String(format: "%02.2hhx", data) }
        let tokenString = tokenParts.joined()
        print("📲 Device Token: \(tokenString)")
        saveTokenToSupabase(token: tokenString)
    }
    
    // Échec
    func application(_ application: UIApplication, didFailToRegisterForRemoteNotificationsWithError error: Error) {
        print("Erreur enregistrement notifs: \(error)")
    }
    
    func saveTokenToSupabase(token: String) {
        Task {
            // Vérification : On a besoin de l'ID utilisateur
            guard let userId = try? await supabase.auth.session.user.id else {
                print("⚠️ Token reçu mais utilisateur pas encore prêt. On réessaiera plus tard.")
                return
            }
            
            struct TokenEntry: Encodable { let user_id: UUID; let token: String }
            
            do {
                try await supabase.database.from("user_tokens")
                    .upsert(TokenEntry(user_id: userId, token: token), onConflict: "user_id, token")
                    .execute()
                print("✅ Token sauvegardé pour l'user \(userId)")
            } catch {
                print("Erreur save token: \(error)")
            }
        }
    }
}

// --- 2. POINT D'ENTRÉE PRINCIPAL ---
@main
struct NexusSportApp: App {
    @UIApplicationDelegateAdaptor(AppDelegate.self) var appDelegate
    
    var body: some Scene {
        WindowGroup {
            SplashScreenView()
                .preferredColorScheme(.light)
        }
    }
}

// --- 3. LE PORTIER (Navigation et Onglets) ---
struct MainEntryView: View {
    @StateObject var authVM = AuthViewModel()

    var body: some View {
        Group {
            if authVM.currentUser != nil {
                // CAS : CONNECTÉ
                TabView {
                    // Onglet 1 : Sports (Accueil)
                    ContentView()
                        .tabItem { Label("Sports", systemImage: "figure.run") }
                    
                    // Onglet 2 : Réseau
                    SocialView()
                        .tabItem { Label("Réseau", systemImage: "person.3.fill") }
                    
                    // Onglet 3 : Notifications
                    NotificationsView()
                        .tabItem { Label("Notifs", systemImage: "bell.fill") }
                    
                    // Onglet 4 : Profil
                    ProfileView(authVM: authVM)
                        .tabItem { Label("Profil", systemImage: "person.circle") }
                }
                .accentColor(.blue)
                // 👇 C'EST ICI LA CORRECTION IMPORTANTE 👇
                .onAppear {
                    print("🔄 Utilisateur identifié : On force la sauvegarde du token !")
                    UIApplication.shared.registerForRemoteNotifications()
                }
                
            } else {
                // CAS : PAS CONNECTÉ
                LoginView(authVM: authVM)
            }
        }
        .onAppear {
            Task { await authVM.checkSession() }
        }
    }
}
