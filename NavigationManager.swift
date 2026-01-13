//
//  NavigationManager.swift
//  NexusSport
//

import SwiftUI
import Combine

class NavigationManager: ObservableObject {
    static let shared = NavigationManager()
    
    @Published var matchIdToOpen: UUID?
    @Published var showDeepLinkSheet: Bool = false
    @Published var selectedTab: Int = 0
    
    // 🆕 Variable pour différer l'ouverture si l'app n'est pas prête
    private var pendingMatchId: UUID?
    
    func openMatch(id: String) {
        if let uuid = UUID(uuidString: id) {
            DispatchQueue.main.async {
                print("🚀 Demande d'ouverture du Chat : \(uuid)")
                self.matchIdToOpen = uuid
                // On attend un petit délai pour s'assurer que la vue est montée
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) {
                    self.showDeepLinkSheet = true
                }
            }
        }
    }
    
    // 🆕 Méthode pour réinitialiser après fermeture
    func closeDeepLink() {
        showDeepLinkSheet = false
        matchIdToOpen = nil
    }
}
