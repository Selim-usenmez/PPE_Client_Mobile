import SwiftUI
import Supabase

struct FinishMatchView: View {
    let match: Match
    @Environment(\.dismiss) var dismiss
    
    // Données locales
    @State private var scoreA = 0
    @State private var scoreB = 0
    @State private var isProcessing = false
    @State private var message = ""
    
    // Récompenses
    let pointsVictoire = 10
    let pointsDefaite = 2
    let pointsNul = 5
    
    var body: some View {
        NavigationView {
            ZStack {
                Color.nexusLight.edgesIgnoringSafeArea(.all)
                
                VStack(spacing: 30) {
                    
                    // ICONE
                    Image(systemName: "flag.checkered.circle.fill")
                        .font(.system(size: 80))
                        .foregroundColor(.nexusBlue)
                        .shadow(radius: 5)
                    
                    Text("Résultat du Match")
                        .font(.title2).bold().foregroundColor(.nexusDark)
                    
                    // --- CARTE DES SCORES ---
                    VStack(spacing: 20) {
                        HStack(spacing: 30) {
                            // Equipe A
                            VStack {
                                Text("Équipe A").bold().foregroundColor(.nexusBlue)
                                Text("\(scoreA)").font(.system(size: 50, weight: .heavy)).foregroundColor(.nexusDark)
                                // Stepper avec Vibration
                                Stepper("", onIncrement: {
                                    scoreA += 1
                                    HapticManager.shared.impact(style: .light)
                                }, onDecrement: {
                                    if scoreA > 0 { scoreA -= 1 }
                                    HapticManager.shared.impact(style: .light)
                                }).labelsHidden()
                            }
                            
                            Text("-").font(.largeTitle).foregroundColor(.gray)
                            
                            // Equipe B
                            VStack {
                                Text("Équipe B").bold().foregroundColor(.orange)
                                Text("\(scoreB)").font(.system(size: 50, weight: .heavy)).foregroundColor(.nexusDark)
                                // Stepper avec Vibration (CORRECTION DU BUG ICI : scoreB)
                                Stepper("", onIncrement: {
                                    scoreB += 1
                                    HapticManager.shared.impact(style: .light)
                                }, onDecrement: {
                                    if scoreB > 0 { scoreB -= 1 }
                                    HapticManager.shared.impact(style: .light)
                                }).labelsHidden()
                            }
                        }
                    }
                    .padding(30)
                    .nexusCard()
                    
                    // --- RÉSUMÉ GAINS ---
                    VStack(spacing: 10) {
                        Text("Gains potentiels :")
                            .font(.caption).foregroundColor(.gray)
                        
                        if scoreA > scoreB {
                            Text("🏆 Équipe A gagne (+\(pointsVictoire) pts)").bold().foregroundColor(.nexusBlue)
                            Text("💩 Équipe B perd (+\(pointsDefaite) pts)").font(.caption).foregroundColor(.gray)
                        } else if scoreB > scoreA {
                            Text("🏆 Équipe B gagne (+\(pointsVictoire) pts)").bold().foregroundColor(.orange)
                            Text("💩 Équipe A perd (+\(pointsDefaite) pts)").font(.caption).foregroundColor(.gray)
                        } else {
                            Text("🤝 Match Nul (+\(pointsNul) pts chacun)").bold().foregroundColor(.gray)
                        }
                    }
                    
                    Spacer()
                    
                    if isProcessing {
                        ProgressView("Attribution des points...")
                    } else {
                        Button(action: { Task { await validerResultats() } }) {
                            Text("Valider et Clôturer")
                                .bold()
                                .frame(maxWidth: .infinity)
                        }
                        .buttonStyle(NexusButtonStyle(color: .green))
                        .padding()
                    }
                    
                    if !message.isEmpty {
                        Text(message).font(.caption).foregroundColor(.red)
                    }
                }
                .padding()
            }
            .navigationTitle("Fin de partie")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Annuler") { dismiss() } }
            }
        }
    }
    
    // --- LOGIQUE D'ATTRIBUTION DES POINTS ---
    func validerResultats() async {
        isProcessing = true
        message = ""
        
        do {
            // 1. Récupération des inscrits
            let inscriptions: [Participant] = try await supabase.from("inscriptions")
                .select("id, statut, id_joueur, equipe, joueurs!inner(points_total, pseudo)")
                .eq("id_match", value: match.id.uuidString)
                .execute()
                .value
            
            // 2. Calculer le gagnant
            var winnerTeam = 0
            if scoreA > scoreB { winnerTeam = 1 }
            else if scoreB > scoreA { winnerTeam = 2 }
            
            // 3. Boucle sur chaque joueur
            for participant in inscriptions {
                
                // Récupérer le profil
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
                
                // Mise à jour Joueur
                let updateData = PointsUpdate(points_total: nouveauxPoints)
                
                try await supabase.from("joueurs")
                    .update(updateData)
                    .eq("id", value: participant.id_joueur.uuidString)
                    .execute()
            }
            
            // 4. Mettre à jour le Match
            let matchUpdate = MatchResultUpdate(score_a: scoreA, score_b: scoreB, statut: "termine")
            
            try await supabase.from("matchs")
                .update(matchUpdate)
                .eq("id", value: match.id.uuidString)
                .execute()
            
            // 5. Notifier tous les participants que le match est terminé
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
            
            // VIBRATION DE SUCCÈS
            HapticManager.shared.notification(type: .success)
            
            dismiss()
            
        } catch {
            print("🛑 ERREUR TECHNIQUE : \(error)")
            message = "Erreur : \(error.localizedDescription)"
            isProcessing = false
            HapticManager.shared.notification(type: .error)
        }
    }
}
