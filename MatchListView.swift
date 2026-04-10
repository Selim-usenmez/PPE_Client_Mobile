//
//  MatchListView.swift
//  NexusSport (GSB Vitality)
//

import SwiftUI
import Supabase

struct MatchListView: View {
    let sport: Sport
    @State private var matchs: [Match] = []
    @State private var isLoading = true
    @State private var showCreateSheet = false
    
    // Pour filtrer les privés
    @StateObject var authVM = AuthViewModel()
    
    // Realtime
    @State private var realtimeTask: Task<Void, Never>? = nil
    
    var body: some View {
        ZStack {
            LinearGradient(colors: [Color.nexusLight, Color.nexusLight.opacity(0.8)], startPoint: .top, endPoint: .bottom).edgesIgnoringSafeArea(.all)
            
            if isLoading {
                ProgressView().scaleEffect(1.5).tint(.nexusBlue)
            } else if matchs.isEmpty {
                EmptyStateView()
            } else {
                ScrollView(showsIndicators: false) {
                    LazyVStack(spacing: 16) {
                        MatchStatsHeader(totalMatches: matchs.count, sportName: sport.nom_sport)
                            .padding(.horizontal).padding(.top, 8)
                        
                        ForEach(matchs) { match in
                            NavigationLink(destination: MatchDetailView(match: match, sport: sport)) {
                                MatchCard(match: match).padding(.horizontal)
                            }
                            .buttonStyle(PlainButtonStyle())
                        }
                    }
                    .padding(.bottom, 20)
                }
                .refreshable { await fetchMatchs() }
            }
        }
        .navigationTitle(sport.nom_sport)
        .toolbar {
            ToolbarItem(placement: .navigationBarTrailing) {
                Button(action: { showCreateSheet = true }) {
                    Image(systemName: "plus.circle.fill").font(.system(size: 28)).foregroundColor(.nexusBlue)
                }
            }
        }
        .sheet(isPresented: $showCreateSheet, onDismiss: { Task { await fetchMatchs() } }) {
            CreateMatchView(sport: sport)
        }
        .onAppear { Task { await fetchMatchs(); await subscribeRealtime() } }
        .onDisappear { realtimeTask?.cancel() }
    }
    
    func subscribeRealtime() async {
        realtimeTask?.cancel()
        realtimeTask = Task {
            let channel = supabase.channel("matchs_sport_\(sport.id)")
            let matchChanges = channel.postgresChange(AnyAction.self, schema: "public", table: "matchs", filter: "id_sport=eq.\(sport.id)")
            let inscriptionChanges = channel.postgresChange(AnyAction.self, schema: "public", table: "inscriptions")
            
            await channel.subscribe()
            
            // Écouter les deux en parallèle
            Task {
                for await _ in matchChanges {
                    await fetchMatchs()
                }
            }
            for await _ in inscriptionChanges {
                await fetchMatchs()
            }
        }
    }
    
    func fetchMatchs() async {
        await authVM.checkSession()
        guard let myId = authVM.currentUser?.id else { return }
        
        do {
            let dateStr = ISO8601DateFormatter().string(from: Date().addingTimeInterval(-7200))
            
            // 1. Récupérer TOUS les matchs futurs de ce sport
            let allMatchs: [Match] = try await supabase.from("matchs")
                .select()
                .eq("id_sport", value: sport.id)
                .gte("date_heure", value: dateStr)
                .neq("statut", value: Constants.MatchStatus.termine)
                .order("date_heure", ascending: true)
                .execute()
                .value
            
            // 2. FILTRAGE SÉCURISÉ (Privé / Public)
            var filteredMatches: [Match] = []
            
            for var m in allMatchs {
                // On vérifie si je suis inscrit
                let isInscrit = try await supabase.from("inscriptions")
                    .select("id", head: true, count: .exact)
                    .eq("id_match", value: m.id)
                    .eq("id_joueur", value: myId.uuidString)
                    .execute()
                    .count ?? 0 > 0
                
                // LOGIQUE DE VISIBILITÉ
                let isMyEvent = (m.id_organisateur == myId)
                let isPublic = (m.visibilite == Constants.MatchVisibility.publicMatch || m.visibilite == nil)
                
                // Je vois le match SI : C'est public OU C'est le mien OU Je suis inscrit
                if isPublic || isMyEvent || isInscrit {
                    
                    // On récupère le nombre total de participants pour l'affichage
                    let count = try await supabase.from("inscriptions")
                        .select("id", head: true, count: .exact)
                        .eq("id_match", value: m.id)
                        .eq("statut", value: Constants.ParticipantStatus.titulaire)
                        .execute()
                        .count ?? 0
                    
                    m.participants_count = count
                    filteredMatches.append(m)
                }
            }
            
            self.matchs = filteredMatches
            self.isLoading = false
            
        } catch {
            print("Erreur fetch: \(error)")
            isLoading = false
        }
    }
}

// MARK: - Composants UI

struct MatchStatsHeader: View {
    let totalMatches: Int; let sportName: String
    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: "sportscourt.fill")
                .font(.title2).foregroundColor(.nexusBlue)
                .padding(10).background(Color.nexusBlue.opacity(0.1)).cornerRadius(10)
            VStack(alignment: .leading, spacing: 2) {
                Text("\(totalMatches) événement\(totalMatches > 1 ? "s" : "")").bold()
                Text(sportName).font(.caption).foregroundColor(.gray)
            }
            Spacer()
        }.nexusCard()
    }
}
struct EmptyStateView: View {
    var body: some View {
        VStack(spacing: 15) {
            Image(systemName: "calendar.badge.exclamationmark")
                .font(.system(size: 50)).foregroundColor(.gray.opacity(0.4))
            Text("Aucun événement").font(.headline).foregroundColor(.gray)
            Text("Crée le premier avec le bouton +")
                .font(.caption).foregroundColor(.gray.opacity(0.7))
        }
    }
}

struct MatchCard: View {
    let match: Match
    
    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            // Ligne 1 : Titre + Badge visibilité
            HStack(alignment: .top) {
                VStack(alignment: .leading, spacing: 4) {
                    Text(match.titre ?? match.lieu_nom)
                        .font(.system(size: 17, weight: .bold))
                        .foregroundColor(.primary)
                        .lineLimit(1)
                    
                    if match.titre != nil {
                        Text(match.lieu_nom)
                            .font(.caption)
                            .foregroundColor(.gray)
                            .lineLimit(1)
                    }
                }
                
                Spacer()
                
                // Badge privé/public
                if match.visibilite == "prive" {
                    Text("Privé")
                        .font(.caption2).bold()
                        .padding(.horizontal, 8).padding(.vertical, 3)
                        .background(Color.red.opacity(0.1))
                        .foregroundColor(.red)
                        .cornerRadius(6)
                } else {
                    Text("Public")
                        .font(.caption2).bold()
                        .padding(.horizontal, 8).padding(.vertical, 3)
                        .background(Color.green.opacity(0.1))
                        .foregroundColor(.green)
                        .cornerRadius(6)
                }
            }
            
            Divider()
            
            // Ligne 2 : Date + Participants + Adresse
            HStack(spacing: 16) {
                // Date
                HStack(spacing: 4) {
                    Image(systemName: "calendar")
                        .font(.caption).foregroundColor(.nexusBlue)
                    Text(match.dateFormatee)
                        .font(.caption).foregroundColor(.secondary)
                }
                
                Spacer()
                
                // Participants
                HStack(spacing: 4) {
                    Image(systemName: "person.2.fill")
                        .font(.caption).foregroundColor(.nexusBlue)
                    Text("\(match.participants_count ?? 0)/\(match.max_participants)")
                        .font(.caption).bold().foregroundColor(.primary)
                }
            }
            
            // Ligne 3 : Adresse
            HStack(spacing: 4) {
                Image(systemName: "mappin.circle.fill")
                    .font(.caption).foregroundColor(.orange)
                Text(match.adresse)
                    .font(.caption).foregroundColor(.gray)
                    .lineLimit(1)
            }
            
            // Ligne 4 : Sport config rapide (si existante)
            if let config = match.sport_config, !config.isEmpty {
                HStack(spacing: 8) {
                    ForEach(Array(config.keys.sorted().prefix(3)), id: \.self) { key in
                        if let value = config[key] {
                            Text(sportConfigBadge(key, value: value))
                                .font(.caption2).bold()
                                .padding(.horizontal, 6).padding(.vertical, 2)
                                .background(Color.nexusBlue.opacity(0.08))
                                .foregroundColor(.nexusBlue)
                                .cornerRadius(4)
                        }
                    }
                    
                    if match.avec_arbitre == true {
                        HStack(spacing: 2) {
                            Image(systemName: "person.badge.shield.checkmark.fill")
                                .font(.caption2)
                            Text("Arbitre")
                                .font(.caption2).bold()
                        }
                        .padding(.horizontal, 6).padding(.vertical, 2)
                        .background(Color.orange.opacity(0.1))
                        .foregroundColor(.orange)
                        .cornerRadius(4)
                    }
                }
            }
            
            // Barre de remplissage
            GeometryReader { geo in
                ZStack(alignment: .leading) {
                    RoundedRectangle(cornerRadius: 3)
                        .fill(Color.gray.opacity(0.1))
                        .frame(height: 4)
                    RoundedRectangle(cornerRadius: 3)
                        .fill(fillColor)
                        .frame(width: geo.size.width * fillRatio, height: 4)
                }
            }
            .frame(height: 4)
        }
        .nexusCard()
    }
    
    private var fillRatio: CGFloat {
        guard match.max_participants > 0 else { return 0 }
        return min(1.0, CGFloat(match.participants_count ?? 0) / CGFloat(match.max_participants))
    }
    
    private var fillColor: Color {
        if fillRatio >= 1.0 { return .red }
        if fillRatio >= 0.7 { return .orange }
        return .nexusBlue
    }
    
    private func sportConfigBadge(_ key: String, value: String) -> String {
        switch key {
        case "format": return value
        case "terrain": return value.capitalized
        case "duree_mi_temps": return "\(value) min"
        case "duree_quart": return "\(value) min"
        case "nb_sets": return "\(value) sets"
        case "surface": return value == "terre_battue" ? "Terre" : value.capitalized
        case "distance": return "\(value) km"
        case "type": return value.capitalized
        case "mode": return value
        case "legs": return "\(value) legs"
        case "double_out": return value == "oui" ? "Double-out" : ""
        default: return value
        }
    }
}

