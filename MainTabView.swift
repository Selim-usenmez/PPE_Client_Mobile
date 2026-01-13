//
//  MainTabView.swift
//  NexusSport
//

import SwiftUI

struct MainTabView: View {
    @ObservedObject var authVM: AuthViewModel
    
    // 1. On récupère le GPS pour qu'il puisse contrôler les onglets
    @EnvironmentObject var navManager: NavigationManager
    
    var body: some View {
        // 2. On connecte la sélection au GPS ($navManager.selectedTab)
        TabView(selection: $navManager.selectedTab) {
            
            // --- ONGLET 0 : ACCUEIL ---
            ContentView()
                .tabItem { Label("Sports", systemImage: "figure.run") }
                .tag(0) // 👈 IMPORTANT : C'est l'adresse "0" pour le GPS
            
            // --- ONGLET 1 : RÉSEAU ---
            NavigationView {
                SocialView()
            }
            .tabItem { Label("Réseau", systemImage: "person.3.fill") }
            .tag(1)
            
            // --- ONGLET 2 : NOTIFS ---
            NavigationView {
                NotificationsView()
            }
            .tabItem { Label("Notifs", systemImage: "bell.fill") }
            .tag(2)
            
            // --- ONGLET 3 : PROFIL ---
            NavigationView {
                ProfileView(authVM: authVM)
            }
            .tabItem { Label("Profil", systemImage: "person.circle") }
            .tag(3)
        }
        .accentColor(.blue)
    }
}
