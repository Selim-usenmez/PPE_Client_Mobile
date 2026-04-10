//
//  NexusSportApp.swift
//  NexusSport
//

import SwiftUI
import UserNotifications

@main
struct NexusSportApp: App {
    @UIApplicationDelegateAdaptor(AppDelegate.self) var appDelegate
    @StateObject var navManager = NavigationManager.shared
    @Environment(\.scenePhase) var scenePhase
    
    var body: some Scene {
        WindowGroup {
            SplashScreenView()
                .environmentObject(navManager)
                .preferredColorScheme(.light)
        }
        .onChange(of: scenePhase) {
            if scenePhase == .active {
                UNUserNotificationCenter.current().setBadgeCount(0)
                UNUserNotificationCenter.current().removeAllDeliveredNotifications()
            }
        }
    }
}
