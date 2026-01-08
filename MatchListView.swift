import SwiftUI
import Supabase

struct MatchListView: View {
    let sport: Sport
    @State private var matchs: [Match] = []
    @State private var isLoading = true
    
    var body: some View {
        ZStack {
            // Gradient de fond subtil
            LinearGradient(
                colors: [Color.nexusLight, Color.nexusLight.opacity(0.8)],
                startPoint: .top,
                endPoint: .bottom
            )
            .edgesIgnoringSafeArea(.all)
            
            if isLoading {
                VStack(spacing: 20) {
                    ProgressView()
                        .scaleEffect(1.5)
                        .tint(.nexusBlue)
                    Text("Chargement des matchs...")
                        .font(.subheadline)
                        .foregroundColor(.gray)
                }
            } else if matchs.isEmpty {
                EmptyStateView()
            } else {
                ScrollView(showsIndicators: false) {
                    LazyVStack(spacing: 16) {
                        // En-tête avec statistiques
                        MatchStatsHeader(totalMatches: matchs.count)
                            .padding(.horizontal)
                            .padding(.top, 8)
                        
                        ForEach(matchs) { match in
                            NavigationLink(destination: MatchDetailView(match: match, sport: sport)) {
                                MatchCard(match: match)
                                    .padding(.horizontal)
                            }
                            .buttonStyle(PlainButtonStyle())
                        }
                    }
                    .padding(.bottom, 20)
                }
            }
        }
        .navigationTitle(sport.nom_sport)
        .navigationBarTitleDisplayMode(.large)
        .toolbar {
            ToolbarItem(placement: .navigationBarTrailing) {
                NavigationLink(destination: CreateMatchView(sport: sport)) {
                    HStack(spacing: 6) {
                        Image(systemName: "plus")
                            .font(.system(size: 16, weight: .semibold))
                        Text("Créer")
                            .font(.system(size: 15, weight: .semibold))
                    }
                    .foregroundColor(.white)
                    .padding(.horizontal, 16)
                    .padding(.vertical, 10)
                    .background(
                        LinearGradient(
                            colors: [Color.nexusBlue, Color.nexusBlue.opacity(0.8)],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        )
                    )
                    .clipShape(Capsule())
                    .shadow(color: .nexusBlue.opacity(0.3), radius: 8, x: 0, y: 4)
                }
            }
        }
        .onAppear { Task { await fetchMatchs() } }
    }
    
    func fetchMatchs() async {
        do {
            let dateStr = ISO8601DateFormatter().string(from: Date().addingTimeInterval(-7200))
            let res: [Match] = try await supabase.database.from("matchs").select().eq("id_sport", value: sport.id).gte("date_heure", value: dateStr).order("date_heure", ascending: true).execute().value
            var final: [Match] = []
            for var m in res {
                let c = try await supabase.database.from("inscriptions").select("*", head: true, count: .exact).eq("id_match", value: m.id).eq("statut", value: "titulaire").execute().count
                m.participants_count = c ?? 0
                final.append(m)
            }
            self.matchs = final
            self.isLoading = false
        } catch {
            print(error)
            isLoading = false
        }
    }
}

// COMPOSANT EN-TÊTE AVEC STATS
struct MatchStatsHeader: View {
    let totalMatches: Int
    
    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: "sportscourt.fill")
                .font(.system(size: 24))
                .foregroundColor(.nexusBlue)
                .frame(width: 50, height: 50)
                .background(Color.nexusBlue.opacity(0.1))
                .clipShape(RoundedRectangle(cornerRadius: 12))
            
            VStack(alignment: .leading, spacing: 4) {
                Text("\(totalMatches) Match\(totalMatches > 1 ? "s" : "") disponible\(totalMatches > 1 ? "s" : "")")
                    .font(.system(size: 17, weight: .semibold))
                    .foregroundColor(.nexusDark)
                Text("Rejoins une partie ou crée la tienne")
                    .font(.system(size: 13))
                    .foregroundColor(.gray)
            }
            Spacer()
        }
        .padding()
        .background(Color.white)
        .clipShape(RoundedRectangle(cornerRadius: 16))
        .shadow(color: .black.opacity(0.04), radius: 8, x: 0, y: 2)
    }
}

// COMPOSANT ÉTAT VIDE
struct EmptyStateView: View {
    var body: some View {
        VStack(spacing: 24) {
            ZStack {
                Circle()
                    .fill(Color.nexusBlue.opacity(0.1))
                    .frame(width: 120, height: 120)
                
                Image(systemName: "calendar.badge.plus")
                    .font(.system(size: 50, weight: .light))
                    .foregroundColor(.nexusBlue)
            }
            
            VStack(spacing: 8) {
                Text("Aucun match à venir")
                    .font(.system(size: 22, weight: .semibold))
                    .foregroundColor(.nexusDark)
                
                Text("Sois le premier à créer une partie\net commence à jouer !")
                    .font(.system(size: 15))
                    .foregroundColor(.gray)
                    .multilineTextAlignment(.center)
            }
        }
        .padding()
    }
}

// COMPOSANT CARTE MATCH AMÉLIORÉ
struct MatchCard: View {
    let match: Match
    
    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            // En-tête de la carte
            HStack(alignment: .top) {
                VStack(alignment: .leading, spacing: 6) {
                    Text(match.lieu_nom)
                        .font(.system(size: 19, weight: .bold))
                        .foregroundColor(.nexusDark)
                        .lineLimit(1)
                    
                    HStack(spacing: 6) {
                        Image(systemName: "calendar")
                            .font(.system(size: 12))
                        Text(match.dateFormatee)
                            .font(.system(size: 14))
                    }
                    .foregroundColor(.gray)
                }
                
                Spacer()
                
                // Badge statut avec style amélioré
                StatusBadge(status: match.statut)
            }
            .padding(.horizontal, 16)
            .padding(.top, 16)
            
            // Localisation
            HStack(spacing: 6) {
                Image(systemName: "mappin.circle.fill")
                    .font(.system(size: 13))
                    .foregroundColor(.nexusBlue)
                Text(match.adresse)
                    .font(.system(size: 13))
                    .foregroundColor(.gray)
                    .lineLimit(1)
            }
            .padding(.horizontal, 16)
            .padding(.top, 8)
            
            Divider()
                .padding(.horizontal, 16)
                .padding(.vertical, 12)
            
            // Section participants
            HStack(spacing: 12) {
                // Avatars empilés
                ParticipantAvatars(count: match.participants_count ?? 0)
                
                VStack(alignment: .leading, spacing: 6) {
                    Text("\(match.participants_count ?? 0)/\(match.max_participants)")
                        .font(.system(size: 16, weight: .bold))
                        .foregroundColor(.nexusDark)
                    
                    Text("Joueurs inscrits")
                        .font(.system(size: 12))
                        .foregroundColor(.gray)
                }
                
                Spacer()
                
                // Barre de progression circulaire
                CircularProgressView(
                    current: match.participants_count ?? 0,
                    total: match.max_participants
                )
            }
            .padding(.horizontal, 16)
            .padding(.bottom, 16)
        }
        .background(Color.white)
        .clipShape(RoundedRectangle(cornerRadius: 20))
        .shadow(color: .black.opacity(0.06), radius: 12, x: 0, y: 4)
        .overlay(
            RoundedRectangle(cornerRadius: 20)
                .stroke(Color.gray.opacity(0.1), lineWidth: 1)
        )
    }
}

// BADGE DE STATUT
struct StatusBadge: View {
    let status: String
    
    private var badgeColor: Color {
        status == "ouvert" ? .green : .orange
    }
    
    private var badgeIcon: String {
        status == "ouvert" ? "checkmark.circle.fill" : "clock.fill"
    }
    
    var body: some View {
        HStack(spacing: 4) {
            Image(systemName: badgeIcon)
                .font(.system(size: 10))
            Text(status.capitalized)
                .font(.system(size: 12, weight: .semibold))
        }
        .foregroundColor(badgeColor)
        .padding(.horizontal, 12)
        .padding(.vertical, 6)
        .background(badgeColor.opacity(0.12))
        .clipShape(Capsule())
    }
}

// AVATARS PARTICIPANTS
struct ParticipantAvatars: View {
    let count: Int
    
    var body: some View {
        ZStack {
            ForEach(0..<min(count, 3), id: \.self) { index in
                Circle()
                    .fill(
                        LinearGradient(
                            colors: [Color.nexusBlue.opacity(0.8), Color.nexusBlue],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        )
                    )
                    .frame(width: 32, height: 32)
                    .overlay(
                        Image(systemName: "person.fill")
                            .font(.system(size: 12))
                            .foregroundColor(.white)
                    )
                    .overlay(
                        Circle()
                            .stroke(Color.white, lineWidth: 2)
                    )
                    .offset(x: CGFloat(index * -12))
            }
        }
        .frame(width: 56, height: 32)
    }
}

// PROGRESSION CIRCULAIRE
struct CircularProgressView: View {
    let current: Int
    let total: Int
    
    private var progress: Double {
        total > 0 ? Double(current) / Double(total) : 0
    }
    
    private var progressColor: Color {
        if progress >= 1.0 { return .red }
        if progress >= 0.8 { return .orange }
        return .nexusBlue
    }
    
    var body: some View {
        ZStack {
            Circle()
                .stroke(Color.gray.opacity(0.15), lineWidth: 4)
                .frame(width: 44, height: 44)
            
            Circle()
                .trim(from: 0, to: min(progress, 1.0))
                .stroke(
                    progressColor,
                    style: StrokeStyle(lineWidth: 4, lineCap: .round)
                )
                .frame(width: 44, height: 44)
                .rotationEffect(.degrees(-90))
                .animation(.easeInOut(duration: 0.5), value: progress)
            
            Text("\(Int(progress * 100))%")
                .font(.system(size: 11, weight: .bold))
                .foregroundColor(progressColor)
        }
    }
}
