//
//  ContentView.swift
//  NexusSport
//

import SwiftUI

struct ContentView: View {
    // Initialisation simple des sports
    let sports = [
        Sport(id: 1, nom_sport: "Football"),
        Sport(id: 2, nom_sport: "Basketball"),
        Sport(id: 3, nom_sport: "Tennis"),
        Sport(id: 4, nom_sport: "Running")
    ]
    
    var body: some View {
        NavigationView {
            ZStack {
                Color("nexusLight").edgesIgnoringSafeArea(.all) // Assure-toi d'avoir cette couleur ou utilise Color.gray.opacity(0.1)
                
                ScrollView {
                    VStack(alignment: .leading) {
                        Text("Choisis ton terrain")
                            .font(.title2).bold()
                            .foregroundColor(.primary)
                            .padding(.horizontal)
                            .padding(.top)
                        
                        LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 20) {
                            ForEach(sports) { sport in
                                // Navigation vers la liste des matchs de ce sport
                                NavigationLink(destination: MatchListView(sport: sport)) {
                                    VStack(spacing: 15) {
                                        // Icône dynamique
                                        Image(systemName: iconePour(sport.nom_sport))
                                            .font(.system(size: 40))
                                            .foregroundColor(.blue)
                                            .padding(20)
                                            .background(Color.blue.opacity(0.1))
                                            .clipShape(Circle())
                                        
                                        Text(sport.nom_sport)
                                            .font(.headline)
                                            .foregroundColor(.primary)
                                    }
                                    .frame(height: 160)
                                    .frame(maxWidth: .infinity)
                                    .background(Color.white)
                                    .cornerRadius(15)
                                    .shadow(color: .black.opacity(0.05), radius: 5, x: 0, y: 2)
                                }
                            }
                        }
                        .padding()
                    }
                }
            }
            .navigationTitle("NexusSport")
        }
    }
    
    // Helper pour l'icône
    func iconePour(_ nom: String) -> String {
        switch nom {
        case "Football": return "sportscourt"
        case "Basketball": return "basketball"
        case "Tennis": return "tennis.racket"
        default: return "figure.run"
        }
    }
}
