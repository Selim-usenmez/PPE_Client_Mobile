//
//  DiscoverView.swift
//  NexusSport (GSB Vitality)
//

import SwiftUI
import Supabase
import CoreLocation
import Combine

// MARK: - DiscoverView

struct DiscoverView: View {
    @StateObject var authVM = AuthViewModel()
    @StateObject var locationManager = LocationManager()
    
    @State private var allMatches: [Match] = []
    @State private var nearbyMatches: [Match] = []
    @State private var topPlayers: [RankedPlayer] = []
    @State private var isLoadingMatches = true
    @State private var isLoadingRanking = true
    @State private var selectedSection = 0
    
    // Filtres
    @State private var selectedSportFilter: Int = -1 // -1 = tous
    @State private var selectedDistanceKm: Double = 20
    @State private var showFilters = false
    
    let sportFilters: [(id: Int, name: String, icon: String)] = [
        (-1, "Tous", "figure.cooldown"),
        (Constants.SportID.football, "Football", "sportscourt.fill"),
        (Constants.SportID.basketball, "Basket", "basketball.fill"),
        (Constants.SportID.tennis, "Tennis", "tennis.racket"),
        (Constants.SportID.running, "Running", "figure.run"),
        (Constants.SportID.flechettes, "Flechettes", "target"),
        (Constants.SportID.personnalise, "Perso", "wand.and.stars"),
    ]
    
    var filteredMatches: [Match] {
        var result = nearbyMatches
        if selectedSportFilter != -1 {
            result = result.filter { $0.id_sport == selectedSportFilter }
        }
        return result
    }
    
    var body: some View {
        NavigationView {
            ZStack {
                Color(uiColor: .systemGroupedBackground).edgesIgnoringSafeArea(.all)
                
                ScrollView(showsIndicators: false) {
                    VStack(spacing: 16) {
                        
                        // Picker section
                        Picker("Section", selection: $selectedSection) {
                            Text("A proximite").tag(0)
                            Text("Classement").tag(1)
                        }
                        .pickerStyle(.segmented)
                        .padding(.horizontal)
                        .padding(.top, 8)
                        
                        if selectedSection == 0 {
                            nearbySection
                        } else {
                            rankingSection
                        }
                    }
                    .padding(.bottom, 20)
                }
                .refreshable {
                    await loadAllMatches()
                    await loadRanking()
                }
            }
            .navigationTitle("Decouvrir")
            .onAppear {
                Task {
                    await authVM.checkSession()
                    await loadAllMatches()
                    await loadRanking()
                }
            }
        }
    }
    
    // MARK: - Section Proximite
    
    @ViewBuilder
    var nearbySection: some View {
        // Status localisation
        if locationManager.authorizationStatus == .notDetermined {
            VStack(spacing: 15) {
                Image(systemName: "location.circle.fill")
                    .font(.system(size: 50)).foregroundColor(.nexusBlue)
                Text("Active la localisation")
                    .font(.headline)
                Text("Pour voir les evenements sportifs autour de toi")
                    .font(.caption).foregroundColor(.gray)
                    .multilineTextAlignment(.center)
                Button("Activer") {
                    locationManager.requestPermission()
                }
                .buttonStyle(NexusButtonStyle())
                .padding(.horizontal, 40)
            }
            .nexusCard()
            .padding(.horizontal)
        } else if locationManager.authorizationStatus == .denied || locationManager.authorizationStatus == .restricted {
            VStack(spacing: 10) {
                Image(systemName: "location.slash.circle.fill")
                    .font(.system(size: 40)).foregroundColor(.red)
                Text("Localisation desactivee")
                    .font(.headline)
                Text("Active-la dans Reglages > NexusSport")
                    .font(.caption).foregroundColor(.gray)
                    .multilineTextAlignment(.center)
                
                Button("Ouvrir Reglages") {
                    if let url = URL(string: UIApplication.openSettingsURLString) {
                        UIApplication.shared.open(url)
                    }
                }
                .font(.caption).foregroundColor(.nexusBlue)
                .padding(.top, 4)
            }
            .nexusCard()
            .padding(.horizontal)
            
            // Afficher quand meme les matchs sans filtre distance
            matchListContent
        } else {
            // Filtres sport
            sportFilterBar
            
            // Slider distance
            distanceSlider
            
            // Liste matchs
            matchListContent
        }
    }
    
    // MARK: - Filtre sport (chips horizontaux)
    
    var sportFilterBar: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                ForEach(sportFilters, id: \.id) { filter in
                    Button(action: { selectedSportFilter = filter.id }) {
                        HStack(spacing: 4) {
                            Image(systemName: filter.icon)
                                .font(.caption2)
                            Text(filter.name)
                                .font(.caption).bold()
                        }
                        .padding(.horizontal, 12).padding(.vertical, 7)
                        .background(selectedSportFilter == filter.id ? Color.nexusBlue : Color(.systemGray6))
                        .foregroundColor(selectedSportFilter == filter.id ? .white : .primary)
                        .cornerRadius(20)
                    }
                }
            }
            .padding(.horizontal)
        }
    }
    
    // MARK: - Slider distance
    
    var distanceSlider: some View {
        VStack(spacing: 4) {
            HStack {
                Image(systemName: "location.circle").foregroundColor(.nexusBlue)
                Text("Rayon : \(Int(selectedDistanceKm)) km")
                    .font(.caption).bold()
                Spacer()
            }
            Slider(value: $selectedDistanceKm, in: 5...100, step: 5)
                .tint(.nexusBlue)
                .onChange(of: selectedDistanceKm) {
                    filterByDistance()
                }
        }
        .padding(.horizontal)
    }
    
    // MARK: - Liste matchs
    
    @ViewBuilder
    var matchListContent: some View {
        if isLoadingMatches {
            VStack {
                ProgressView()
                Text("Recherche autour de toi...").font(.caption).foregroundColor(.gray)
            }
            .padding(.top, 30)
        } else if filteredMatches.isEmpty {
            VStack(spacing: 15) {
                Image(systemName: "mappin.slash.circle.fill")
                    .font(.system(size: 50)).foregroundColor(.gray.opacity(0.4))
                Text("Aucun evenement trouve").font(.headline).foregroundColor(.gray)
                Text("Essaie d'augmenter le rayon ou de changer le filtre sport")
                    .font(.caption).foregroundColor(.gray.opacity(0.7))
                    .multilineTextAlignment(.center)
            }
            .padding(.top, 30)
        } else {
            HStack {
                Image(systemName: "location.fill").foregroundColor(.nexusBlue)
                Text("\(filteredMatches.count) evenement\(filteredMatches.count > 1 ? "s" : "")")
                    .font(.subheadline).bold()
                Spacer()
            }
            .padding(.horizontal)
            
            LazyVStack(spacing: 14) {
                ForEach(filteredMatches) { match in
                    NavigationLink(destination: MatchDetailView(match: match, sport: Sport(id: match.id_sport, nom_sport: sportName(for: match.id_sport)))) {
                        NearbyMatchCard(match: match, sportName: sportName(for: match.id_sport))
                            .padding(.horizontal)
                    }
                    .buttonStyle(PlainButtonStyle())
                }
            }
        }
    }
    
    // MARK: - Section Classement
    
    @ViewBuilder
    var rankingSection: some View {
        if isLoadingRanking {
            ProgressView().padding(.top, 30)
        } else if topPlayers.isEmpty {
            VStack(spacing: 15) {
                Image(systemName: "trophy.circle").font(.system(size: 50)).foregroundColor(.gray.opacity(0.4))
                Text("Classement vide").font(.headline).foregroundColor(.gray)
            }
            .padding(.top, 30)
        } else {
            // Podium Top 3
            if topPlayers.count >= 3 {
                HStack(alignment: .bottom, spacing: 10) {
                    NavigationLink(destination: UserProfileView(userId: topPlayers[1].id)) {
                        PodiumSlot(player: topPlayers[1], rank: 2, height: 90, color: .gray)
                    }.buttonStyle(PlainButtonStyle())
                    NavigationLink(destination: UserProfileView(userId: topPlayers[0].id)) {
                        PodiumSlot(player: topPlayers[0], rank: 1, height: 120, color: .yellow)
                    }.buttonStyle(PlainButtonStyle())
                    NavigationLink(destination: UserProfileView(userId: topPlayers[2].id)) {
                        PodiumSlot(player: topPlayers[2], rank: 3, height: 70, color: .orange)
                    }.buttonStyle(PlainButtonStyle())
                }
                .padding(.horizontal)
                .padding(.top, 10)
            }
            
            // Liste complete
            VStack(spacing: 0) {
                ForEach(Array(topPlayers.enumerated()), id: \.element.id) { index, player in
                    NavigationLink(destination: UserProfileView(userId: player.id)) {
                        HStack(spacing: 12) {
                            Text("#\(index + 1)")
                                .font(.system(size: 16, weight: .bold, design: .rounded))
                                .foregroundColor(index < 3 ? .orange : .gray)
                                .frame(width: 35)
                            
                            if let urlStr = player.avatar_url, let url = URL(string: urlStr) {
                                AsyncImage(url: url) { phase in
                                    if let img = phase.image { img.resizable().scaledToFill() }
                                    else { Color.gray.opacity(0.3) }
                                }
                                .frame(width: 36, height: 36).clipShape(Circle())
                            } else {
                                Image(systemName: "person.circle.fill")
                                    .resizable().frame(width: 36, height: 36).foregroundColor(.gray)
                            }
                            
                            VStack(alignment: .leading, spacing: 2) {
                                Text(player.pseudo).font(.subheadline).bold().foregroundColor(.primary)
                                Text(player.niveau ?? "Non classe").font(.caption2).foregroundColor(.gray)
                            }
                            
                            Spacer()
                            
                            Text("\(player.points_total) pts")
                                .font(.system(size: 14, weight: .bold, design: .rounded))
                                .foregroundColor(.nexusBlue)
                        }
                    }
                    .padding(.vertical, 10)
                    .padding(.horizontal)
                    
                    if index < topPlayers.count - 1 {
                        Divider().padding(.leading, 60)
                    }
                }
            }
            .nexusCard()
            .padding(.horizontal)
        }
    }
    
    // MARK: - Logique
    
    func loadAllMatches() async {
        isLoadingMatches = true
        do {
            let dateStr = ISO8601DateFormatter().string(from: Date().addingTimeInterval(-7200))
            
            allMatches = try await supabase.from("matchs")
                .select()
                .gte("date_heure", value: dateStr)
                .neq("statut", value: Constants.MatchStatus.termine)
                .neq("statut", value: Constants.MatchStatus.annule)
                .eq("visibilite", value: Constants.MatchVisibility.publicMatch)
                .order("date_heure", ascending: true)
                .limit(100)
                .execute()
                .value
            
            filterByDistance()
        } catch {
            print("Erreur chargement matchs: \(error)")
        }
        isLoadingMatches = false
    }
    
    func filterByDistance() {
        guard let userLoc = locationManager.location else {
            // Pas de localisation, montrer tous les matchs
            nearbyMatches = allMatches
            return
        }
        
        // Filtrer par distance en utilisant les coordonnees stockees
        // On va geocoder les adresses de maniere asynchrone
        Task {
            var filtered: [Match] = []
            let geocoder = CLGeocoder()
            let maxDistance = selectedDistanceKm * 1000 // en metres
            
            for match in allMatches {
                do {
                    let placemarks = try await geocoder.geocodeAddressString(match.adresse)
                    if let loc = placemarks.first?.location {
                        let distance = userLoc.distance(from: loc)
                        if distance <= maxDistance {
                            filtered.append(match)
                        }
                    }
                    // Petit delai pour eviter le rate limit Apple
                    try? await Task.sleep(nanoseconds: 100_000_000) // 0.1s
                } catch {
                    // Si geocodage echoue, inclure quand meme
                    filtered.append(match)
                }
            }
            
            await MainActor.run {
                nearbyMatches = filtered
            }
        }
    }
    
    func loadRanking() async {
        isLoadingRanking = true
        do {
            topPlayers = try await supabase.from("joueurs")
                .select("id, pseudo, avatar_url, niveau, points_total")
                .order("points_total", ascending: false)
                .limit(20)
                .execute()
                .value
        } catch {
            print("Erreur chargement ranking: \(error)")
        }
        isLoadingRanking = false
    }
    
    func sportName(for id: Int) -> String {
        switch id {
        case Constants.SportID.football: return "Football"
        case Constants.SportID.basketball: return "Basketball"
        case Constants.SportID.tennis: return "Tennis"
        case Constants.SportID.running: return "Running"
        case Constants.SportID.flechettes: return "Flechettes"
        case Constants.SportID.personnalise: return "Personnalise"
        default: return "Sport"
        }
    }
}

// MARK: - Models locaux

struct RankedPlayer: Identifiable, Decodable {
    let id: UUID
    let pseudo: String
    let avatar_url: String?
    let niveau: String?
    let points_total: Int
}

// MARK: - LocationManager

class LocationManager: NSObject, ObservableObject, CLLocationManagerDelegate {
    private let manager = CLLocationManager()
    
    @Published var location: CLLocation?
    @Published var authorizationStatus: CLAuthorizationStatus = .notDetermined
    
    override init() {
        super.init()
        manager.delegate = self
        manager.desiredAccuracy = kCLLocationAccuracyHundredMeters
        authorizationStatus = manager.authorizationStatus
        
        if manager.authorizationStatus == .authorizedWhenInUse || manager.authorizationStatus == .authorizedAlways {
            manager.startUpdatingLocation()
        }
    }
    
    func requestPermission() {
        manager.requestWhenInUseAuthorization()
    }
    
    func locationManager(_ manager: CLLocationManager, didUpdateLocations locations: [CLLocation]) {
        if let loc = locations.last {
            location = loc
            manager.stopUpdatingLocation()
        }
    }
    
    func locationManager(_ manager: CLLocationManager, didFailWithError error: Error) {
        print("Erreur localisation: \(error.localizedDescription)")
    }
    
    func locationManagerDidChangeAuthorization(_ manager: CLLocationManager) {
        DispatchQueue.main.async {
            self.authorizationStatus = manager.authorizationStatus
        }
        if manager.authorizationStatus == .authorizedWhenInUse || manager.authorizationStatus == .authorizedAlways {
            manager.startUpdatingLocation()
        }
    }
}

// MARK: - Composants UI

struct NearbyMatchCard: View {
    let match: Match
    let sportName: String
    
    var body: some View {
        HStack(spacing: 14) {
            ZStack {
                Circle()
                    .fill(Color.nexusBlue.opacity(0.1))
                    .frame(width: 50, height: 50)
                Image(systemName: sportIcon)
                    .font(.title3).foregroundColor(.nexusBlue)
            }
            
            VStack(alignment: .leading, spacing: 4) {
                Text(match.titre ?? match.lieu_nom)
                    .font(.subheadline).bold().lineLimit(1)
                
                HStack(spacing: 10) {
                    Label(sportName, systemImage: "tag.fill")
                        .font(.caption2).foregroundColor(.nexusBlue)
                    Label(match.dateFormatee, systemImage: "calendar")
                        .font(.caption2).foregroundColor(.gray)
                }
                
                HStack(spacing: 8) {
                    Label(match.adresse, systemImage: "mappin")
                        .font(.caption2).foregroundColor(.gray).lineLimit(1)
                    Spacer()
                    Text("\(match.participants_count ?? 0)/\(match.max_participants)")
                        .font(.caption2).bold()
                        .padding(.horizontal, 6).padding(.vertical, 2)
                        .background(Color.nexusBlue.opacity(0.1))
                        .foregroundColor(.nexusBlue)
                        .cornerRadius(4)
                }
            }
            
            Image(systemName: "chevron.right")
                .font(.caption).foregroundColor(.gray.opacity(0.5))
        }
        .nexusCard()
    }
    
    var sportIcon: String {
        switch match.id_sport {
        case Constants.SportID.football: return "sportscourt.fill"
        case Constants.SportID.basketball: return "basketball.fill"
        case Constants.SportID.tennis: return "tennis.racket"
        case Constants.SportID.running: return "figure.run"
        case Constants.SportID.flechettes: return "target"
        case Constants.SportID.personnalise: return "wand.and.stars"
        default: return "figure.cooldown"
        }
    }
}

struct PodiumSlot: View {
    let player: RankedPlayer
    let rank: Int
    let height: CGFloat
    let color: Color
    
    var body: some View {
        VStack(spacing: 6) {
            if let urlStr = player.avatar_url, let url = URL(string: urlStr) {
                AsyncImage(url: url) { phase in
                    if let img = phase.image { img.resizable().scaledToFill() }
                    else { Color.gray.opacity(0.3) }
                }
                .frame(width: 44, height: 44).clipShape(Circle())
                .overlay(Circle().stroke(color, lineWidth: 2))
            } else {
                Image(systemName: "person.circle.fill")
                    .resizable().frame(width: 44, height: 44).foregroundColor(.gray)
            }
            
            Text(player.pseudo)
                .font(.caption).bold().lineLimit(1)
            
            Text("\(player.points_total) pts")
                .font(.caption2).foregroundColor(.gray)
            
            ZStack {
                RoundedRectangle(cornerRadius: 8)
                    .fill(color.opacity(0.2))
                    .frame(height: height)
                
                Text(rank == 1 ? "1" : rank == 2 ? "2" : "3")
                    .font(.title2).bold()
                    .foregroundColor(color)
            }
        }
        .frame(maxWidth: .infinity)
    }
}
