//
//  MainEntryView.swift
//  NexusSport
//

import SwiftUI

struct MainEntryView: View {
    @StateObject var authVM = AuthViewModel()
    @EnvironmentObject var navManager: NavigationManager
    
    var body: some View {
        Group {
            if authVM.currentUser != nil {
                MainTabView(authVM: authVM)
                    .environmentObject(navManager)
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
