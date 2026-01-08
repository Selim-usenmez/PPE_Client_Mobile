import SwiftUI

@main
struct NexusSportApp: App {
    var body: some Scene {
        WindowGroup {
            SplashScreenView()
                .preferredColorScheme(.light)
        }
    }
}

struct MainEntryView: View {
    @StateObject var authVM = AuthViewModel()

    var body: some View {
        Group {
            if authVM.currentUser != nil {
                TabView {
                    // Onglet 1 : Sports
                    ContentView()
                        .tabItem { Label("Sports", systemImage: "figure.run") }
                    
                    // Onglet 2 : RÉSEAU (C'est ici qu'on met ta nouvelle vue)
                    SocialView()
                        .tabItem { Label("Réseau", systemImage: "person.3.fill") }
                    
                    // Onglet 3 : Notifications
                    NotificationsView()
                        .tabItem { Label("Notifs", systemImage: "bell.fill") }
                    
                    // Onglet 4 : Profil
                    ProfileView(authVM: authVM)
                        .tabItem { Label("Profil", systemImage: "person.circle") }
                }
            } else {
                LoginView(authVM: authVM)
            }
        }
        .onAppear {
            Task { await authVM.checkSession() }
        }
    }
}
