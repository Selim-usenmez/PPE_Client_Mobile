import SwiftUI

struct ContentView: View {
    // CORRECTION : On initialise Sport juste avec id et nom
    let sports = [
        Sport(id: 1, nom_sport: "Football"),
        Sport(id: 2, nom_sport: "Basketball"),
        Sport(id: 3, nom_sport: "Tennis"),
        Sport(id: 4, nom_sport: "Running")
    ]
    
    var body: some View {
        NavigationView {
            ZStack {
                Color.nexusLight.edgesIgnoringSafeArea(.all)
                
                ScrollView {
                    VStack(alignment: .leading) {
                        Text("Choisis ton terrain")
                            .font(.title2).bold()
                            .foregroundColor(.nexusDark)
                            .padding(.horizontal)
                            .padding(.top)
                        
                        LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 20) {
                            ForEach(sports) { sport in
                                NavigationLink(destination: MatchListView(sport: sport)) {
                                    VStack(spacing: 15) {
                                        // On calcule l'icone ici dynamiquement
                                        Image(systemName: iconePour(sport.nom_sport))
                                            .font(.system(size: 40))
                                            .foregroundColor(.nexusBlue)
                                            .padding(20)
                                            .background(Color.nexusBlue.opacity(0.1))
                                            .clipShape(Circle())
                                        
                                        Text(sport.nom_sport)
                                            .font(.headline)
                                            .foregroundColor(.nexusDark)
                                    }
                                    .frame(height: 160)
                                    .frame(maxWidth: .infinity)
                                    .nexusCard()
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
    
    // Helper pour l'icone
    func iconePour(_ nom: String) -> String {
        switch nom {
        case "Football": return "sportscourt"
        case "Basketball": return "basketball"
        case "Tennis": return "tennis.racket"
        default: return "figure.run"
        }
    }
}
