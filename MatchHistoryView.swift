import SwiftUI
import Supabase

struct MatchHistoryView: View {
    @StateObject var authVM = AuthViewModel()
    @State private var history: [HistoryItem] = []
    @State private var isLoading = true
    @State private var errorMessage: String? = nil
    
    var body: some View {
        ZStack {
            Color.nexusLight.edgesIgnoringSafeArea(.all)
            
            if isLoading {
                VStack {
                    ProgressView()
                    Text("Chargement des scores...")
                        .font(.caption).foregroundColor(.gray).padding(.top)
                }
            } else if let error = errorMessage {
                VStack {
                    Image(systemName: "exclamationmark.triangle").font(.largeTitle).foregroundColor(.red)
                    Text("Erreur : \(error)").padding().multilineTextAlignment(.center)
                    Button("Réessayer") { Task { await loadHistory() } }
                }
            } else if history.isEmpty {
                VStack(spacing: 20) {
                    Image(systemName: "trophy.circle").font(.system(size: 60)).foregroundColor(.gray.opacity(0.5))
                    Text("Aucun match terminé.").font(.headline).foregroundColor(.gray)
                    Text("Joue ton premier match pour voir ton historique ici !").font(.caption).foregroundColor(.gray)
                }
            } else {
                // LISTE DES MATCHS CLIQUABLES
                ScrollView {
                    LazyVStack(spacing: 15) {
                        ForEach(history) { item in
                            // LIEN VERS LE DÉTAIL
                            NavigationLink(destination: MatchDetailView(match: item.match, sport: Sport(id: item.match.id_sport, nom_sport: "Sport"))) {
                                HistoryRow(item: item)
                            }
                            .buttonStyle(PlainButtonStyle()) // Pour ne pas avoir l'effet bleu moche par défaut
                        }
                    }
                    .padding()
                }
            }
        }
        .navigationTitle("Mon Historique")
        .onAppear { Task { await loadHistory() } }
    }
    
    // --- CHARGEMENT ROBUSTE (Identique à avant) ---
    func loadHistory() async {
        isLoading = true
        errorMessage = nil
        await authVM.checkSession()
        
        guard let uid = authVM.currentUser?.id else {
            errorMessage = "Utilisateur non connecté"
            isLoading = false
            return
        }
        
        do {
            // 1. Inscriptions
            let inscriptions: [InscriptionSimple] = try await supabase.database.from("inscriptions")
                .select("id_match, equipe")
                .eq("id_joueur", value: uid.uuidString)
                .execute()
                .value
            
            if inscriptions.isEmpty {
                self.history = []
                isLoading = false
                return
            }
            
            let matchIds = inscriptions.map { $0.id_match.uuidString }
            
            // 2. Matchs terminés
            let matchsTermines: [Match] = try await supabase.database.from("matchs")
                .select()
                .in("id", values: matchIds)
                .eq("statut", value: "termine")
                .order("date_heure", ascending: false)
                .execute()
                .value
            
            // 3. Fusion
            var newHistory: [HistoryItem] = []
            
            for match in matchsTermines {
                if let inscription = inscriptions.first(where: { $0.id_match == match.id }) {
                    
                    var result: MatchResult = .draw
                    if let sa = match.score_a, let sb = match.score_b {
                        if sa > sb { result = (inscription.equipe == 1) ? .win : .loss }
                        else if sb > sa { result = (inscription.equipe == 2) ? .win : .loss }
                    }
                    
                    let item = HistoryItem(id: UUID(), match: match, myTeam: inscription.equipe ?? 0, result: result)
                    newHistory.append(item)
                }
            }
            
            self.history = newHistory
            isLoading = false
            
        } catch {
            print("🚨 ERREUR HISTORIQUE : \(error)")
            errorMessage = error.localizedDescription
            isLoading = false
        }
    }
}

// --- LIGNE D'HISTORIQUE AMÉLIORÉE ---
struct HistoryRow: View {
    let item: HistoryItem
    
    var color: Color {
        switch item.result {
        case .win: return .green
        case .loss: return .red
        case .draw: return .gray
        }
    }
    
    var resultIcon: String {
        switch item.result {
        case .win: return "trophy.fill"
        case .loss: return "xmark.circle.fill"
        case .draw: return "equal.circle.fill"
        }
    }
    
    var textResult: String {
        switch item.result {
        case .win: return "VICTOIRE"
        case .loss: return "DÉFAITE"
        case .draw: return "NUL"
        }
    }
    
    var body: some View {
        HStack(spacing: 0) {
            // BANDEAU COULEUR GAUCHE
            Rectangle()
                .fill(color)
                .frame(width: 6)
            
            HStack {
                // INFO GAUCHE
                VStack(alignment: .leading, spacing: 6) {
                    HStack {
                        Image(systemName: "mappin.and.ellipse")
                            .foregroundColor(.gray)
                            .font(.caption)
                        Text(item.match.lieu_nom)
                            .font(.system(size: 15, weight: .bold))
                            .foregroundColor(.nexusDark)
                            .lineLimit(1)
                    }
                    
                    Text(item.match.dateFormatee)
                        .font(.caption)
                        .foregroundColor(.gray)
                    
                    // Badge Résultat
                    HStack(spacing: 5) {
                        Image(systemName: resultIcon)
                            .font(.caption)
                        Text(textResult)
                            .font(.caption).bold()
                    }
                    .padding(.horizontal, 8)
                    .padding(.vertical, 4)
                    .background(color.opacity(0.15))
                    .foregroundColor(color)
                    .cornerRadius(6)
                }
                
                Spacer()
                
                // SCORE ET FLÈCHE DROITE
                HStack(spacing: 15) {
                    VStack(alignment: .trailing) {
                        Text("\(item.match.score_a ?? 0) - \(item.match.score_b ?? 0)")
                            .font(.system(size: 24, weight: .heavy, design: .rounded))
                            .foregroundColor(.nexusDark)
                        
                        Text(item.myTeam == 1 ? "Tu étais A" : (item.myTeam == 2 ? "Tu étais B" : "Spectateur"))
                            .font(.caption2)
                            .foregroundColor(.gray)
                    }
                    
                    Image(systemName: "chevron.right")
                        .foregroundColor(.gray.opacity(0.5))
                }
            }
            .padding(15)
        }
        .background(Color.white)
        .cornerRadius(12)
        .shadow(color: .black.opacity(0.08), radius: 4, x: 0, y: 2)
        .clipShape(RoundedRectangle(cornerRadius: 12)) // Coupe le rectangle de couleur proprement
    }
}

// --- MODELS LOCAUX (Toujours nécessaires) ---
enum MatchResult { case win, loss, draw }

struct HistoryItem: Identifiable {
    let id: UUID
    let match: Match
    let myTeam: Int
    let result: MatchResult
}

struct InscriptionSimple: Decodable {
    let id_match: UUID
    let equipe: Int?
}
