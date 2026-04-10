import SwiftUI
import Supabase

struct MainTabView: View {
    @ObservedObject var authVM: AuthViewModel
    @EnvironmentObject var navManager: NavigationManager
    
    var body: some View {
        ZStack(alignment: .top) {
            TabView(selection: $navManager.selectedTab) {
                ContentView()
                    .tabItem { Label("Sports", systemImage: "figure.run") }.tag(0)
                DiscoverView()
                    .tabItem { Label("Decouvrir", systemImage: "location.magnifyingglass") }.tag(1)
                NavigationView { SocialView() }
                    .tabItem { Label("Reseau", systemImage: "person.3.fill") }.tag(2)
                NavigationView { NotificationsView().environmentObject(navManager) }
                    .tabItem { Label("Notifs", systemImage: "bell.fill") }
                    .badge(navManager.unreadNotifCount > 0 ? navManager.unreadNotifCount : 0)
                    .tag(3)
                NavigationView { ProfileView(authVM: authVM) }
                    .tabItem { Label("Profil", systemImage: "person.circle") }.tag(4)
            }
            .accentColor(.nexusBlue)
            .onAppear {
                // TabBar Glass effect
                let appearance = UITabBarAppearance()
                appearance.configureWithDefaultBackground()
                appearance.backgroundEffect = UIBlurEffect(style: .systemUltraThinMaterial)
                appearance.backgroundColor = UIColor.systemBackground.withAlphaComponent(0.5)
                appearance.shadowColor = UIColor.black.withAlphaComponent(0.08)
                UITabBar.appearance().standardAppearance = appearance
                UITabBar.appearance().scrollEdgeAppearance = appearance
                
                AppDelegate.consumePendingDeepLink()
                navManager.refreshUnreadCount()
            }
            .onChange(of: navManager.selectedTab) {
                // Quand on va sur l'onglet notifs, reset le badge
                if navManager.selectedTab == 3 {
                    navManager.unreadNotifCount = 0
                }
            }
            .fullScreenCover(isPresented: $navManager.showDeepLinkSheet) {
                navManager.closeDeepLink()
            } content: {
                deepLinkView
            }
            
            // Banner in-app en haut
            if navManager.showBanner, let banner = navManager.currentBanner {
                InAppBannerView(banner: banner)
                    .transition(.move(edge: .top).combined(with: .opacity))
                    .zIndex(999)
                    .onTapGesture {
                        withAnimation(.spring()) {
                            navManager.showBanner = false
                        }
                        // Aller sur l'onglet notifs
                        navManager.selectedTab = 3
                    }
            }
        }
    }
    
    @ViewBuilder
    var deepLinkView: some View {
        switch navManager.deepLinkDestination {
        case .matchDetail(let matchId):
            NavigationView {
                DeepLinkMatchLoaderView(matchId: matchId)
                    .toolbar {
                        ToolbarItem(placement: .navigationBarLeading) {
                            Button { navManager.showDeepLinkSheet = false } label: {
                                HStack(spacing: 4) {
                                    Image(systemName: "chevron.left")
                                    Text("Retour")
                                }
                            }
                        }
                    }
            }
            
        case .chat(let matchId):
            NavigationView {
                ChatView(matchId: matchId)
                    .toolbar {
                        ToolbarItem(placement: .navigationBarLeading) {
                            Button { navManager.showDeepLinkSheet = false } label: {
                                HStack(spacing: 4) {
                                    Image(systemName: "chevron.left")
                                    Text("Fermer")
                                }
                            }
                        }
                    }
            }
            
        case .privateChat(let userId, let pseudo):
            NavigationView {
                PrivateChatView(otherUserId: userId, otherPseudo: pseudo)
                    .toolbar {
                        ToolbarItem(placement: .navigationBarLeading) {
                            Button { navManager.showDeepLinkSheet = false } label: {
                                HStack(spacing: 4) {
                                    Image(systemName: "chevron.left")
                                    Text("Fermer")
                                }
                            }
                        }
                    }
            }
            
        case .userProfile(let userId):
            NavigationView {
                UserProfileView(userId: userId)
                    .toolbar {
                        ToolbarItem(placement: .navigationBarLeading) {
                            Button { navManager.showDeepLinkSheet = false } label: {
                                HStack(spacing: 4) {
                                    Image(systemName: "chevron.left")
                                    Text("Retour")
                                }
                            }
                        }
                    }
            }
            
        case .social:
            EmptyView()
            
        case .none:
            VStack {
                Text("Erreur de navigation")
                Button("Fermer") { navManager.showDeepLinkSheet = false }
            }
        }
    }
}

// MARK: - Banner in-app style Instagram

struct InAppBannerView: View {
    let banner: InAppBanner
    
    var body: some View {
        HStack(spacing: 12) {
            ZStack {
                Circle()
                    .fill(banner.color.opacity(0.15))
                    .frame(width: 36, height: 36)
                Image(systemName: banner.icon)
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundColor(banner.color)
            }
            
            VStack(alignment: .leading, spacing: 2) {
                Text(banner.title)
                    .font(.caption).bold()
                    .foregroundColor(.primary)
                Text(banner.message)
                    .font(.caption2)
                    .foregroundColor(.secondary)
                    .lineLimit(1)
            }
            
            Spacer()
            
            Circle()
                .fill(banner.color)
                .frame(width: 8, height: 8)
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 10)
        .background(.ultraThinMaterial)
        .cornerRadius(14)
        .shadow(color: .black.opacity(0.1), radius: 8, y: 4)
        .padding(.horizontal, 12)
        .padding(.top, 50) // sous la status bar
    }
}

// MARK: - Charge le match depuis Supabase

struct DeepLinkMatchLoaderView: View {
    let matchId: UUID
    @State private var match: Match?
    @State private var sport: Sport?
    @State private var isLoading = true
    @State private var errorMsg: String?
    @EnvironmentObject var navManager: NavigationManager
    
    var body: some View {
        Group {
            if isLoading {
                VStack(spacing: 16) {
                    ProgressView().scaleEffect(1.3).tint(.nexusBlue)
                    Text("Chargement...").font(.subheadline).foregroundColor(.gray)
                }
            } else if let match = match {
                MatchDetailView(match: match, sport: sport)
            } else {
                VStack(spacing: 16) {
                    Image(systemName: "exclamationmark.triangle")
                        .font(.system(size: 40)).foregroundColor(.orange)
                    Text(errorMsg ?? "Match introuvable")
                        .font(.subheadline).foregroundColor(.gray)
                    Button("Fermer") { navManager.showDeepLinkSheet = false }
                        .foregroundColor(.nexusBlue)
                }
            }
        }
        .task { await loadMatch() }
    }
    
    func loadMatch() async {
        do {
            let m: Match = try await supabase.from("matchs")
                .select()
                .eq("id", value: matchId)
                .single()
                .execute()
                .value
            
            let s: Sport = try await supabase.from("sports")
                .select()
                .eq("id", value: m.id_sport)
                .single()
                .execute()
                .value
            
            self.match = m
            self.sport = s
        } catch {
            self.errorMsg = "Impossible de charger"
        }
        isLoading = false
    }
}
