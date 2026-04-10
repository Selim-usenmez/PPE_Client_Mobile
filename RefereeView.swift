//
//  RefereeView.swift
//  NexusSport (GSB Vitality)
//
//  Interface spéciale pour l'arbitre pendant le match
//  Timer, score en live, cartons, événements
//

import SwiftUI
import Supabase

// MARK: - Modèle d'événement de match

struct MatchEvent: Identifiable, Codable {
    var id: UUID
    var id_match: UUID
    var type: String       // "but", "carton_jaune", "carton_rouge", "debut", "mi_temps", "fin", "autre"
    var equipe: Int?       // 1 ou 2
    var id_joueur: UUID?
    var pseudo_joueur: String?
    var minute: Int?
    var description_event: String?
    var created_at: Date?
    
    enum CodingKeys: String, CodingKey {
        case id, id_match, type, equipe, id_joueur, pseudo_joueur, minute, description_event, created_at
    }
}

struct MatchEventInsert: Encodable {
    let id_match: String
    let type: String
    let equipe: Int?
    let id_joueur: String?
    let pseudo_joueur: String?
    let minute: Int?
    let description_event: String?
}

// MARK: - RefereeView

struct RefereeView: View {
    let match: Match
    let sport: Sport?
    @Environment(\.dismiss) var dismiss
    
    // Score
    @State private var scoreA = 0
    @State private var scoreB = 0
    
    // Timer
    @State private var elapsedSeconds = 0
    @State private var timerRunning = false
    @State private var timer: Timer?
    @State private var currentPeriod = 1 // 1 = 1ère mi-temps, 2 = 2ème mi-temps
    
    // Participants
    @State private var teamA: [Participant] = []
    @State private var teamB: [Participant] = []
    @State private var allPlayers: [Participant] = []
    
    // Events
    @State private var events: [MatchEvent] = []
    
    // Sheets
    @State private var showCardSheet = false
    @State private var showGoalSheet = false
    @State private var showEndConfirm = false
    @State private var selectedTeamForAction: Int = 1
    
    // État du match
    @State private var matchStarted = false
    @State private var matchEnded = false
    @State private var isProcessing = false
    
    var body: some View {
        NavigationView {
            ZStack {
                Color(uiColor: .systemGroupedBackground).edgesIgnoringSafeArea(.all)
                
                ScrollView {
                    VStack(spacing: 16) {
                        
                        // MARK: - Timer
                        timerSection
                        
                        // MARK: - Score Board
                        scoreSection
                        
                        // MARK: - Actions rapides
                        if matchStarted && !matchEnded {
                            actionsSection
                        }
                        
                        // MARK: - Événements du match
                        eventsSection
                        
                        // MARK: - Fin de match
                        if matchStarted && !matchEnded {
                            endMatchSection
                        }
                        
                        Spacer().frame(height: 50)
                    }
                    .padding()
                }
            }
            .navigationTitle("Mode Arbitre")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Fermer") { stopTimer(); dismiss() }
                }
            }
            .onAppear { Task { await loadParticipants(); await loadEvents(); initScore() } }
            .onDisappear { stopTimer() }
            .sheet(isPresented: $showGoalSheet) { goalSheet }
            .sheet(isPresented: $showCardSheet) { cardSheet }
            .alert("Terminer le match ?", isPresented: $showEndConfirm) {
                Button("Terminer", role: .destructive) { Task { await endMatch() } }
                Button("Annuler", role: .cancel) {}
            } message: {
                Text("Score final : \(scoreA) - \(scoreB)\nCette action attribuera les points aux joueurs.")
            }
        }
    }
    
    // MARK: - Timer Section
    
    var timerSection: some View {
        VStack(spacing: 12) {
            // Période
            HStack {
                Text(periodLabel)
                    .font(.caption).bold()
                    .padding(.horizontal, 12).padding(.vertical, 4)
                    .background(Color.nexusBlue.opacity(0.1))
                    .foregroundColor(.nexusBlue)
                    .cornerRadius(8)
                
                Spacer()
                
                if matchStarted && !matchEnded {
                    Button(action: { nextPeriod() }) {
                        HStack(spacing: 4) {
                            Image(systemName: "forward.fill")
                            Text("Période suivante")
                        }
                        .font(.caption2).bold()
                        .foregroundColor(.orange)
                    }
                }
            }
            
            // Chrono
            Text(formattedTime)
                .font(.system(size: 64, weight: .bold, design: .monospaced))
                .foregroundColor(timerRunning ? .nexusDark : .gray)
            
            // Contrôles timer
            HStack(spacing: 20) {
                if !matchStarted {
                    Button(action: { startMatch() }) {
                        HStack {
                            Image(systemName: "play.fill")
                            Text("Coup d'envoi")
                        }
                        .font(.headline).bold()
                        .padding(.horizontal, 30).padding(.vertical, 14)
                        .background(Color.green)
                        .foregroundColor(.white)
                        .cornerRadius(15)
                    }
                } else if !matchEnded {
                    Button(action: { toggleTimer() }) {
                        Image(systemName: timerRunning ? "pause.fill" : "play.fill")
                            .font(.title2)
                            .frame(width: 60, height: 50)
                            .background(timerRunning ? Color.orange : Color.green)
                            .foregroundColor(.white)
                            .cornerRadius(12)
                    }
                    
                    Button(action: { resetTimer() }) {
                        Image(systemName: "arrow.counterclockwise")
                            .font(.title2)
                            .frame(width: 60, height: 50)
                            .background(Color.gray.opacity(0.2))
                            .foregroundColor(.gray)
                            .cornerRadius(12)
                    }
                } else {
                    Text("Match terminé")
                        .font(.headline).foregroundColor(.green)
                }
            }
        }
        .nexusCard()
    }
    
    // MARK: - Score Section
    
    var scoreSection: some View {
        HStack(spacing: 0) {
            // Equipe A
            VStack(spacing: 8) {
                Text("Groupe A")
                    .font(.caption).bold().foregroundColor(.blue)
                
                Text("\(scoreA)")
                    .font(.system(size: 60, weight: .heavy, design: .rounded))
                    .foregroundColor(.nexusDark)
                
                if matchStarted && !matchEnded {
                    HStack(spacing: 12) {
                        Button(action: { if scoreA > 0 { scoreA -= 1; HapticManager.shared.impact(style: .light) } }) {
                            Image(systemName: "minus.circle.fill")
                                .font(.title2).foregroundColor(.gray)
                        }
                        Button(action: { scoreA += 1; HapticManager.shared.impact(style: .medium); addQuickGoal(team: 1) }) {
                            Image(systemName: "plus.circle.fill")
                                .font(.title2).foregroundColor(.blue)
                        }
                    }
                }
            }
            .frame(maxWidth: .infinity)
            
            // Séparateur
            VStack {
                Text("VS")
                    .font(.title3).bold().foregroundColor(.gray)
            }
            .frame(width: 50)
            
            // Equipe B
            VStack(spacing: 8) {
                Text("Groupe B")
                    .font(.caption).bold().foregroundColor(.orange)
                
                Text("\(scoreB)")
                    .font(.system(size: 60, weight: .heavy, design: .rounded))
                    .foregroundColor(.nexusDark)
                
                if matchStarted && !matchEnded {
                    HStack(spacing: 12) {
                        Button(action: { if scoreB > 0 { scoreB -= 1; HapticManager.shared.impact(style: .light) } }) {
                            Image(systemName: "minus.circle.fill")
                                .font(.title2).foregroundColor(.gray)
                        }
                        Button(action: { scoreB += 1; HapticManager.shared.impact(style: .medium); addQuickGoal(team: 2) }) {
                            Image(systemName: "plus.circle.fill")
                                .font(.title2).foregroundColor(.orange)
                        }
                    }
                }
            }
            .frame(maxWidth: .infinity)
        }
        .padding(.vertical, 8)
        .nexusCard()
    }
    
    // MARK: - Actions Section
    
    var actionsSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            Label("Actions", systemImage: "hand.tap.fill")
                .font(.headline).foregroundColor(.nexusBlue)
            
            HStack(spacing: 10) {
                // But avec détail
                Button(action: { showGoalSheet = true }) {
                    VStack(spacing: 6) {
                        Image(systemName: "sportscourt.fill")
                            .font(.title2)
                        Text("But")
                            .font(.caption).bold()
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 14)
                    .background(Color.green.opacity(0.1))
                    .foregroundColor(.green)
                    .cornerRadius(12)
                }
                
                // Carton jaune
                Button(action: { selectedTeamForAction = 0; showCardSheet = true }) {
                    VStack(spacing: 6) {
                        RoundedRectangle(cornerRadius: 2)
                            .fill(Color.yellow)
                            .frame(width: 20, height: 28)
                            .shadow(radius: 1)
                        Text("Carton J.")
                            .font(.caption).bold()
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 14)
                    .background(Color.yellow.opacity(0.1))
                    .foregroundColor(.orange)
                    .cornerRadius(12)
                }
                
                // Carton rouge
                Button(action: { selectedTeamForAction = 0; showCardSheet = true }) {
                    VStack(spacing: 6) {
                        RoundedRectangle(cornerRadius: 2)
                            .fill(Color.red)
                            .frame(width: 20, height: 28)
                            .shadow(radius: 1)
                        Text("Carton R.")
                            .font(.caption).bold()
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 14)
                    .background(Color.red.opacity(0.1))
                    .foregroundColor(.red)
                    .cornerRadius(12)
                }
            }
        }
        .nexusCard()
    }
    
    // MARK: - Events Section
    
    var eventsSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Label("Fil du match", systemImage: "list.bullet.rectangle")
                    .font(.headline).foregroundColor(.nexusBlue)
                Spacer()
                Text("\(events.count) événements")
                    .font(.caption).foregroundColor(.gray)
            }
            
            Divider()
            
            if events.isEmpty {
                Text("Aucun événement pour l'instant")
                    .font(.caption).foregroundColor(.gray)
                    .padding(.vertical, 8)
            } else {
                ForEach(events) { event in
                    eventRow(event)
                }
            }
        }
        .nexusCard()
    }
    
    func eventRow(_ event: MatchEvent) -> some View {
        HStack(spacing: 12) {
            // Icône
            eventIcon(event.type)
                .frame(width: 36, height: 36)
                .background(eventColor(event.type).opacity(0.1))
                .cornerRadius(8)
            
            // Détail
            VStack(alignment: .leading, spacing: 2) {
                Text(eventTitle(event))
                    .font(.subheadline).bold()
                if let desc = event.description_event, !desc.isEmpty {
                    Text(desc)
                        .font(.caption).foregroundColor(.gray)
                }
            }
            
            Spacer()
            
            // Minute
            if let min = event.minute {
                Text("\(min)'")
                    .font(.caption).bold()
                    .padding(.horizontal, 8).padding(.vertical, 4)
                    .background(Color.gray.opacity(0.1))
                    .cornerRadius(6)
            }
        }
        .padding(.vertical, 4)
    }
    
    func eventIcon(_ type: String) -> some View {
        Group {
            switch type {
            case "but":
                Image(systemName: "sportscourt.fill").foregroundColor(.green)
            case "carton_jaune":
                RoundedRectangle(cornerRadius: 2).fill(Color.yellow).frame(width: 14, height: 20)
            case "carton_rouge":
                RoundedRectangle(cornerRadius: 2).fill(Color.red).frame(width: 14, height: 20)
            case "debut":
                Image(systemName: "play.fill").foregroundColor(.green)
            case "mi_temps":
                Image(systemName: "clock.arrow.circlepath").foregroundColor(.orange)
            case "fin":
                Image(systemName: "flag.checkered").foregroundColor(.nexusDark)
            default:
                Image(systemName: "info.circle").foregroundColor(.gray)
            }
        }
    }
    
    func eventColor(_ type: String) -> Color {
        switch type {
        case "but": return .green
        case "carton_jaune": return .yellow
        case "carton_rouge": return .red
        case "debut", "fin": return .nexusBlue
        case "mi_temps": return .orange
        default: return .gray
        }
    }
    
    func eventTitle(_ event: MatchEvent) -> String {
        let teamLabel = event.equipe == 1 ? "Gr.A" : (event.equipe == 2 ? "Gr.B" : "")
        switch event.type {
        case "but":
            if let pseudo = event.pseudo_joueur {
                return "⚽ But de \(pseudo) (\(teamLabel))"
            }
            return "⚽ But \(teamLabel)"
        case "carton_jaune":
            if let pseudo = event.pseudo_joueur {
                return "🟨 Carton jaune — \(pseudo)"
            }
            return "🟨 Carton jaune"
        case "carton_rouge":
            if let pseudo = event.pseudo_joueur {
                return "🟥 Carton rouge — \(pseudo)"
            }
            return "🟥 Carton rouge"
        case "debut":
            return "🟢 Coup d'envoi"
        case "mi_temps":
            return "⏸ Mi-temps (Période \(event.minute ?? currentPeriod))"
        case "fin":
            return "🏁 Fin du match"
        default:
            return event.description_event ?? "Événement"
        }
    }
    
    // MARK: - End Match Section
    
    var endMatchSection: some View {
        Button(action: { showEndConfirm = true }) {
            HStack {
                Image(systemName: "flag.checkered")
                Text("Terminer le match")
            }
            .bold()
            .frame(maxWidth: .infinity)
        }
        .buttonStyle(NexusButtonStyle(color: .red))
    }
    
    // MARK: - Goal Sheet
    
    var goalSheet: some View {
        NavigationView {
            VStack(spacing: 20) {
                Text("Qui a marqué ?")
                    .font(.title3).bold()
                
                // Equipe A
                VStack(alignment: .leading, spacing: 8) {
                    Text("Groupe A").font(.caption).bold().foregroundColor(.blue)
                    ForEach(teamA) { p in
                        Button(action: { recordGoal(player: p, team: 1) }) {
                            HStack {
                                Text(p.pseudo).foregroundColor(.primary)
                                Spacer()
                                Image(systemName: "sportscourt.fill").foregroundColor(.green)
                            }
                            .padding(12)
                            .background(Color.blue.opacity(0.05))
                            .cornerRadius(10)
                        }
                    }
                }
                
                Divider()
                
                // Equipe B
                VStack(alignment: .leading, spacing: 8) {
                    Text("Groupe B").font(.caption).bold().foregroundColor(.orange)
                    ForEach(teamB) { p in
                        Button(action: { recordGoal(player: p, team: 2) }) {
                            HStack {
                                Text(p.pseudo).foregroundColor(.primary)
                                Spacer()
                                Image(systemName: "sportscourt.fill").foregroundColor(.green)
                            }
                            .padding(12)
                            .background(Color.orange.opacity(0.05))
                            .cornerRadius(10)
                        }
                    }
                }
                
                // But sans joueur spécifique
                Divider()
                HStack(spacing: 12) {
                    Button(action: { recordGoal(player: nil, team: 1) }) {
                        Text("But Gr.A (anonyme)")
                            .font(.caption).bold()
                            .padding(10)
                            .frame(maxWidth: .infinity)
                            .background(Color.blue.opacity(0.1))
                            .foregroundColor(.blue)
                            .cornerRadius(10)
                    }
                    Button(action: { recordGoal(player: nil, team: 2) }) {
                        Text("But Gr.B (anonyme)")
                            .font(.caption).bold()
                            .padding(10)
                            .frame(maxWidth: .infinity)
                            .background(Color.orange.opacity(0.1))
                            .foregroundColor(.orange)
                            .cornerRadius(10)
                    }
                }
                
                Spacer()
            }
            .padding()
            .navigationTitle("But")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Annuler") { showGoalSheet = false } }
            }
        }
        .presentationDetents([.medium, .large])
    }
    
    // MARK: - Card Sheet
    
    @State private var cardType: String = "carton_jaune"
    
    var cardSheet: some View {
        NavigationView {
            VStack(spacing: 20) {
                // Sélection type de carton
                Picker("Type", selection: $cardType) {
                    Text("🟨 Jaune").tag("carton_jaune")
                    Text("🟥 Rouge").tag("carton_rouge")
                }
                .pickerStyle(.segmented)
                .padding(.horizontal)
                
                Text("Sélectionner le joueur")
                    .font(.headline)
                
                // Equipe A
                VStack(alignment: .leading, spacing: 8) {
                    Text("Groupe A").font(.caption).bold().foregroundColor(.blue)
                    ForEach(teamA) { p in
                        Button(action: { recordCard(player: p, team: 1) }) {
                            HStack {
                                Text(p.pseudo).foregroundColor(.primary)
                                Spacer()
                                RoundedRectangle(cornerRadius: 2)
                                    .fill(cardType == "carton_jaune" ? Color.yellow : Color.red)
                                    .frame(width: 14, height: 20)
                            }
                            .padding(12)
                            .background(Color.blue.opacity(0.05))
                            .cornerRadius(10)
                        }
                    }
                }
                
                Divider()
                
                // Equipe B
                VStack(alignment: .leading, spacing: 8) {
                    Text("Groupe B").font(.caption).bold().foregroundColor(.orange)
                    ForEach(teamB) { p in
                        Button(action: { recordCard(player: p, team: 2) }) {
                            HStack {
                                Text(p.pseudo).foregroundColor(.primary)
                                Spacer()
                                RoundedRectangle(cornerRadius: 2)
                                    .fill(cardType == "carton_jaune" ? Color.yellow : Color.red)
                                    .frame(width: 14, height: 20)
                            }
                            .padding(12)
                            .background(Color.orange.opacity(0.05))
                            .cornerRadius(10)
                        }
                    }
                }
                
                Spacer()
            }
            .padding()
            .navigationTitle("Carton")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Annuler") { showCardSheet = false } }
            }
        }
        .presentationDetents([.medium, .large])
    }
    
    // MARK: - Timer Logic
    
    var formattedTime: String {
        let minutes = elapsedSeconds / 60
        let seconds = elapsedSeconds % 60
        return String(format: "%02d:%02d", minutes, seconds)
    }
    
    var currentMinute: Int { elapsedSeconds / 60 }
    
    var periodLabel: String {
        if !matchStarted { return "Avant-match" }
        if matchEnded { return "Terminé" }
        
        if let config = match.sport_config {
            if config["duree_mi_temps"] != nil {
                return "Mi-temps \(currentPeriod)"
            }
            if config["duree_quart"] != nil {
                return "Quart-temps \(currentPeriod)"
            }
        }
        return "Période \(currentPeriod)"
    }
    
    func startMatch() {
        matchStarted = true
        startTimer()
        HapticManager.shared.notification(type: .success)
        Task { await addEvent(type: "debut", description: "Coup d'envoi") }
        // Mettre le match en statut "en_cours"
        Task {
            _ = try? await supabase.from("matchs")
                .update(["statut": Constants.MatchStatus.enCours])
                .eq("id", value: match.id.uuidString)
                .execute()
        }
    }
    
    func toggleTimer() {
        if timerRunning {
            stopTimer()
        } else {
            startTimer()
        }
    }
    
    func startTimer() {
        timerRunning = true
        timer = Timer.scheduledTimer(withTimeInterval: 1, repeats: true) { _ in
            elapsedSeconds += 1
        }
    }
    
    func stopTimer() {
        timerRunning = false
        timer?.invalidate()
        timer = nil
    }
    
    func resetTimer() {
        stopTimer()
        elapsedSeconds = 0
    }
    
    func nextPeriod() {
        stopTimer()
        currentPeriod += 1
        elapsedSeconds = 0
        HapticManager.shared.impact(style: .medium)
        Task { await addEvent(type: "mi_temps", minute: currentMinute, description: "Début période \(currentPeriod)") }
    }
    
    // MARK: - Actions Logic
    
    func addQuickGoal(team: Int) {
        Task {
            await addEvent(type: "but", team: team, minute: currentMinute)
        }
    }
    
    func recordGoal(player: Participant?, team: Int) {
        if team == 1 { scoreA += 1 } else { scoreB += 1 }
        HapticManager.shared.impact(style: .medium)
        showGoalSheet = false
        
        Task {
            await addEvent(
                type: "but",
                team: team,
                playerId: player?.id_joueur,
                playerPseudo: player?.pseudo,
                minute: currentMinute
            )
            // Mise à jour score en live dans la DB
            await updateLiveScore()
        }
    }
    
    func recordCard(player: Participant, team: Int) {
        HapticManager.shared.notification(type: .warning)
        showCardSheet = false
        
        Task {
            await addEvent(
                type: cardType,
                team: team,
                playerId: player.id_joueur,
                playerPseudo: player.pseudo,
                minute: currentMinute
            )
        }
    }
    
    func addEvent(type: String, team: Int? = nil, playerId: UUID? = nil, playerPseudo: String? = nil, minute: Int? = nil, description: String? = nil) async {
        let event = MatchEventInsert(
            id_match: match.id.uuidString,
            type: type,
            equipe: team,
            id_joueur: playerId?.uuidString,
            pseudo_joueur: playerPseudo,
            minute: minute,
            description_event: description
        )
        
        do {
            try await supabase.from("match_events")
                .insert(event)
                .execute()
            await loadEvents()
        } catch {
            print("Err event: \(error)")
            // En cas d'erreur (table pas encore créée), on ajoute localement
            let localEvent = MatchEvent(
                id: UUID(),
                id_match: match.id,
                type: type,
                equipe: team,
                id_joueur: playerId,
                pseudo_joueur: playerPseudo,
                minute: minute,
                description_event: description,
                created_at: Date()
            )
            events.insert(localEvent, at: 0)
        }
    }
    
    func updateLiveScore() async {
        _ = try? await supabase.from("matchs")
            .update(["score_a": scoreA, "score_b": scoreB])
            .eq("id", value: match.id.uuidString)
            .execute()
    }
    
    func endMatch() async {
        stopTimer()
        matchEnded = true
        isProcessing = true
        
        // Ajouter événement de fin
        await addEvent(type: "fin", minute: currentMinute, description: "Score final : \(scoreA) - \(scoreB)")
        
        // Distribuer les points (même logique que FinishMatchView)
        do {
            let inscriptions: [Participant] = try await supabase.from("inscriptions")
                .select("id, statut, id_joueur, equipe, joueurs!inner(pseudo)")
                .eq("id_match", value: match.id.uuidString)
                .execute()
                .value
            
            var winnerTeam = 0
            if scoreA > scoreB { winnerTeam = 1 }
            else if scoreB > scoreA { winnerTeam = 2 }
            
            let pointsVictoire = 10
            let pointsDefaite = 2
            let pointsNul = 5
            
            for participant in inscriptions {
                let profil: UserProfile = try await supabase.from("joueurs")
                    .select()
                    .eq("id", value: participant.id_joueur.uuidString)
                    .single()
                    .execute()
                    .value
                
                let pointsActuels = profil.points_total ?? 0
                var pointsGagnes = 0
                
                if winnerTeam == 0 { pointsGagnes = pointsNul }
                else if participant.equipe == winnerTeam { pointsGagnes = pointsVictoire }
                else { pointsGagnes = pointsDefaite }
                
                let nouveauxPoints = pointsActuels + pointsGagnes
                try await supabase.from("joueurs")
                    .update(PointsUpdate(points_total: nouveauxPoints))
                    .eq("id", value: participant.id_joueur.uuidString)
                    .execute()
            }
            
            // Mettre à jour le match
            let matchUpdate = MatchResultUpdate(score_a: scoreA, score_b: scoreB, statut: Constants.MatchStatus.termine)
            try await supabase.from("matchs")
                .update(matchUpdate)
                .eq("id", value: match.id.uuidString)
                .execute()
            
            // Notifier les participants
            let titleEvent = match.titre ?? match.lieu_nom
            let scoreText = "\(scoreA) - \(scoreB)"
            struct NotifIn: Encodable { let user_id: UUID; let type: String; let title: String; let message: String; let related_id: UUID }
            for participant in inscriptions {
                let teamLabel = participant.equipe == winnerTeam ? "Victoire" : (winnerTeam == 0 ? "Match nul" : "Défaite")
                let pts = participant.equipe == winnerTeam ? pointsVictoire : (winnerTeam == 0 ? pointsNul : pointsDefaite)
                let notif = NotifIn(
                    user_id: participant.id_joueur,
                    type: Constants.NotificationType.matchFinished,
                    title: "Match terminé",
                    message: "\(titleEvent) : \(scoreText) — \(teamLabel) (+\(pts) pts)",
                    related_id: match.id
                )
                _ = try? await supabase.from("notifications").insert(notif).execute()
            }
            
            isProcessing = false
            HapticManager.shared.notification(type: .success)
            
        } catch {
            print("Err end match: \(error)")
            isProcessing = false
            HapticManager.shared.notification(type: .error)
        }
    }
    
    // MARK: - Data Loading
    
    func loadParticipants() async {
        do {
            let all: [Participant] = try await supabase.from("inscriptions")
                .select("id, id_joueur, statut, equipe, joueurs!inner(pseudo)")
                .eq("id_match", value: match.id.uuidString)
                .eq("statut", value: Constants.ParticipantStatus.titulaire)
                .execute()
                .value
            
            allPlayers = all
            teamA = all.filter { $0.equipe == 1 }
            teamB = all.filter { $0.equipe == 2 }
        } catch {
            print("Err participants: \(error)")
        }
    }
    
    func loadEvents() async {
        do {
            events = try await supabase.from("match_events")
                .select()
                .eq("id_match", value: match.id.uuidString)
                .order("created_at", ascending: false)
                .execute()
                .value
        } catch {
            print("Err events: \(error)")
        }
    }
    
    func initScore() {
        scoreA = match.score_a ?? 0
        scoreB = match.score_b ?? 0
    }
}
