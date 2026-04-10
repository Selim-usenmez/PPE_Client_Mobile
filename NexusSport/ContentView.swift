import SwiftUI
import Supabase

struct ContentView: View {
    @StateObject var authVM = AuthViewModel()
    @State private var myNextMatch: Match?
    @State private var myMatchCount: Int = 0
    
    let sports = [
        Sport(id: Constants.SportID.football, nom_sport: "Football"),
        Sport(id: Constants.SportID.basketball, nom_sport: "Basketball"),
        Sport(id: Constants.SportID.tennis, nom_sport: "Tennis"),
        Sport(id: Constants.SportID.running, nom_sport: "Running"),
        Sport(id: Constants.SportID.flechettes, nom_sport: "Fléchettes"),
        Sport(id: Constants.SportID.personnalise, nom_sport: "Personnalisé")
    ]
    
    var body: some View {
        NavigationView {
            ScrollView(showsIndicators: false) {
                VStack(alignment: .leading, spacing: 20) {
                    
                    // MARK: - Quick resume (prochain match)
                    if let next = myNextMatch {
                        NavigationLink(destination: MatchDetailView(match: next, sport: sports.first { $0.id == next.id_sport })) {
                            HStack(spacing: 14) {
                                ZStack {
                                    Circle()
                                        .fill(Color.nexusBlue.opacity(0.12))
                                        .frame(width: 50, height: 50)
                                    Image(systemName: "calendar.badge.clock")
                                        .font(.title3).foregroundColor(.nexusBlue)
                                }
                                
                                VStack(alignment: .leading, spacing: 3) {
                                    Text("Prochain événement")
                                        .font(.caption).foregroundColor(.gray)
                                    Text(next.titre ?? next.lieu_nom)
                                        .font(.subheadline).bold().foregroundColor(.primary)
                                        .lineLimit(1)
                                    Text(next.dateFormatee)
                                        .font(.caption2).foregroundColor(.secondary)
                                }
                                
                                Spacer()
                                
                                Image(systemName: "chevron.right")
                                    .font(.caption).foregroundColor(.gray.opacity(0.5))
                            }
                            .nexusCard()
                        }
                        .padding(.horizontal)
                    }
                    
                    // MARK: - Titre section
                    VStack(alignment: .leading, spacing: 4) {
                        Text("Activités")
                            .font(.title2).bold()
                        Text("Choisis un sport pour voir ou créer des événements")
                            .font(.caption).foregroundColor(.gray)
                    }
                    .padding(.horizontal)
                    
                    // MARK: - Grille sports
                    LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 14) {
                        ForEach(sports) { sport in
                            NavigationLink(destination: MatchListView(sport: sport)) {
                                SportCard(sport: sport)
                            }
                        }
                    }
                    .padding(.horizontal)
                    
                    // MARK: - Accès rapide Personnalisé
                    NavigationLink(destination: CreateMatchView(sport: Sport(id: Constants.SportID.personnalise, nom_sport: "Personnalisé"))) {
                        HStack(spacing: 12) {
                            Image(systemName: "plus.circle.fill")
                                .font(.title2).foregroundColor(.purple)
                            VStack(alignment: .leading, spacing: 2) {
                                Text("Créer un événement sur mesure")
                                    .font(.subheadline).bold().foregroundColor(.primary)
                                Text("Afterwork, sortie, activité libre...")
                                    .font(.caption).foregroundColor(.gray)
                            }
                            Spacer()
                            Image(systemName: "chevron.right")
                                .font(.caption).foregroundColor(.gray.opacity(0.5))
                        }
                        .nexusCard()
                    }
                    .padding(.horizontal)
                    
                    Spacer().frame(height: 30)
                }
                .padding(.top, 8)
            }
            .background(Color(uiColor: .systemGroupedBackground))
            .navigationTitle("NexusSport")
            .onAppear {
                Task {
                    await authVM.checkSession()
                    await loadNextMatch()
                }
            }
        }
    }
    
    func loadNextMatch() async {
        guard let myId = authVM.currentUser?.id else { return }
        do {
            let dateStr = ISO8601DateFormatter().string(from: Date())
            
            struct InsRow: Decodable { let id_match: UUID }
            let inscriptions: [InsRow] = try await supabase.from("inscriptions")
                .select("id_match")
                .eq("id_joueur", value: myId.uuidString)
                .execute().value
            
            let matchIds = inscriptions.map { $0.id_match.uuidString }
            guard !matchIds.isEmpty else { return }
            
            let matches: [Match] = try await supabase.from("matchs")
                .select()
                .in("id", values: matchIds)
                .gte("date_heure", value: dateStr)
                .neq("statut", value: Constants.MatchStatus.termine)
                .order("date_heure", ascending: true)
                .limit(1)
                .execute().value
            
            myNextMatch = matches.first
        } catch {
            print("Err next match: \(error)")
        }
    }
}

// MARK: - Sport Card

struct SportCard: View {
    let sport: Sport
    
    var isCustom: Bool { sport.id == Constants.SportID.personnalise }
    var accentColor: Color { isCustom ? .purple : .nexusBlue }
    
    var body: some View {
        VStack(spacing: 12) {
            ZStack {
                Circle()
                    .fill(accentColor.opacity(0.1))
                    .frame(width: 56, height: 56)
                Image(systemName: sport.systemIcon)
                    .font(.system(size: 26))
                    .foregroundColor(accentColor)
            }
            
            Text(sport.nom_sport)
                .font(.system(size: 14, weight: .semibold))
                .foregroundColor(.primary)
                .lineLimit(1)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 18)
        .background(Color(.systemBackground))
        .cornerRadius(16)
        .shadow(color: .black.opacity(0.04), radius: 4, y: 2)
    }
}
