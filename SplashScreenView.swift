//
//  SplashScreenView.swift
//  NexusSport
//
//  Created by Usenmez Selim on 07/01/2026.
//

import SwiftUI

struct SplashScreenView: View {
    @State private var isActive = false
    @State private var size = 0.8
    @State private var opacity = 0.5
    
    var body: some View {
        if isActive {
            // UNE FOIS FINI -> ON LANCE TA VUE PRINCIPALE
            MainEntryView()
        } else {
            ZStack {
                // Fond Dégradé
                LinearGradient(gradient: Gradient(colors: [.nexusDark, .nexusBlue]), startPoint: .topLeading, endPoint: .bottomTrailing)
                    .edgesIgnoringSafeArea(.all)
                
                VStack(spacing: 20) {
                    // Logo animé
                    Image(systemName: "figure.run.circle.fill")
                        .font(.system(size: 100))
                        .foregroundColor(.white)
                        .shadow(color: .black.opacity(0.2), radius: 10, x: 0, y: 5)
                    
                    Text("NexusSport")
                        .font(.system(size: 40, weight: .heavy, design: .rounded))
                        .foregroundColor(.white.opacity(0.9))
                }
                .scaleEffect(size)
                .opacity(opacity)
                .onAppear {
                    withAnimation(.easeIn(duration: 1.2)) {
                        self.size = 1.0
                        self.opacity = 1.0
                    }
                }
            }
            .onAppear {
                // On attend 2 secondes et on passe à la suite
                DispatchQueue.main.asyncAfter(deadline: .now() + 2.0) {
                    withAnimation {
                        self.isActive = true
                    }
                }
            }
        }
    }
}
