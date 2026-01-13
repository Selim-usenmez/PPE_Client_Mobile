//
//  MainEntryView.swift
//  NexusSport
//

import SwiftUI

struct MainEntryView: View {
    @StateObject var authVM = AuthViewModel()
    @EnvironmentObject var navManager: NavigationManager
    
    // 🆕 État local pour gérer l'affichage du chat
    @State private var isViewReady = false
    
    var body: some View {
        Group {
            if authVM.currentUser != nil {
                ZStack {
                    // Vue principale avec les onglets
                    TabView(selection: $navManager.selectedTab) {
                        ContentView()
                            .tabItem { Label("Sports", systemImage: "figure.run") }
                            .tag(0)
                        
                        NavigationView {
                            SocialView()
                        }
                        .tabItem { Label("Réseau", systemImage: "person.3.fill") }
                        .tag(1)
                        
                        NavigationView {
                            NotificationsView()
                        }
                        .tabItem { Label("Notifs", systemImage: "bell.fill") }
                        .tag(2)
                        
                        NavigationView {
                            ProfileView(authVM: authVM)
                        }
                        .tabItem { Label("Profil", systemImage: "person.circle") }
                        .tag(3)
                    }
                    .accentColor(.blue)
                }
                // 🆕 Le fullScreenCover est maintenant au même niveau que le ZStack
                .fullScreenCover(isPresented: $navManager.showDeepLinkSheet) {
                    // Callback quand on ferme
                    navManager.closeDeepLink()
                } content: {
                    if let mid = navManager.matchIdToOpen {
                        NavigationView {
                            ChatView(matchId: mid)
                                .toolbar {
                                    ToolbarItem(placement: .navigationBarLeading) {
                                        Button {
                                            navManager.showDeepLinkSheet = false
                                        } label: {
                                            HStack {
                                                Image(systemName: "chevron.left")
                                                Text("Fermer")
                                            }
                                        }
                                    }
                                }
                        }
                    } else {
                        // Fallback au cas où matchIdToOpen serait nil
                        VStack {
                            Text("Erreur de navigation")
                            Button("Fermer") {
                                navManager.showDeepLinkSheet = false
                            }
                        }
                    }
                }
                .onAppear {
                    // 🆕 On marque la vue comme prête
                    isViewReady = true
                    print("✅ MainEntryView est prête")
                }
                
            } else {
                LoginView(authVM: authVM)
            }
        }
        .onAppear {
            Task {
                await authVM.checkSession()
            }
        }
    }
}
