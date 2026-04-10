//
//  UserProfileView.swift
//  NexusSport
//
//  Profil visitable d'un autre joueur
//

import SwiftUI
import Supabase

struct UserProfileView: View {
    let userId: UUID
    @StateObject private var authVM = AuthViewModel()
    
    @State private var profile: UserProfile?
    @State private var isLoading = true
    @State private var isFriend = false
    @State private var requestSent = false
    @State private var requestReceived = false
    
    // Stats
    @State private var matchCount = 0
    @State private var winCount = 0
    @State private var friendCount = 0
    
    // Historique récent
    @State private var recentMatches: [UserMatchHistory] = []
    
    // Progression (points par mois)
    @State private var progressionData: [ProgressionPoint] = []
    
    // Alertes
    @State private var showReportAlert = false
    @State private var showBlockAlert = false
    @State private var showMessageSheet = false
    
    @Environment(\.dismiss) var dismiss
    
    var body: some View {
        ScrollView {
            if isLoading {
                VStack(spacing: 16) {
                    ProgressView().scaleEffect(1.3).tint(.nexusBlue)
                    Text("Chargement...").font(.subheadline).foregroundColor(.gray)
                }
                .padding(.top, 100)
            } else if let user = profile {
                VStack(spacing: 20) {
                    // HEADER
                    VStack(spacing: 12) {
                        // Avatar
                        if let urlString = user.avatar_url, let url = URL(string: urlString) {
                            AsyncImage(url: url) { phase in
                                if let image = phase.image {
                                    image.resizable().scaledToFill()
                                } else {
                                    Color.gray.opacity(0.3)
                                }
                            }
                            .frame(width: 100, height: 100)
                            .clipShape(Circle())
                            .shadow(color: .nexusBlue.opacity(0.3), radius: 8)
                        } else {
                            Image(systemName: "person.circle.fill")
                                .resizable()
                                .frame(width: 100, height: 100)
                                .foregroundColor(.gray)
                        }
                        
                        Text(user.pseudo ?? "Joueur")
                            .font(.title2).bold()
                        
                        Text(user.niveau ?? "Non classé")
                            .font(.subheadline)
                            .padding(.horizontal, 12)
                            .padding(.vertical, 4)
                            .background(Color.nexusBlue.opacity(0.1))
                            .foregroundColor(.nexusBlue)
                            .cornerRadius(20)
                    }
                    .padding(.top, 10)
                    
                    // STATS ROW
                    HStack(spacing: 0) {
                        statItem(value: "\(user.points_total ?? 0)", label: "Points")
                        Divider().frame(height: 35)
                        statItem(value: "\(matchCount)", label: "Matchs")
                        Divider().frame(height: 35)
                        statItem(value: "\(winCount)", label: "Victoires")
                        Divider().frame(height: 35)
                        statItem(value: "\(friendCount)", label: "Amis")
                    }
                    .padding(.vertical, 12)
                    .background(Color(.systemGray6))
                    .cornerRadius(12)
                    .padding(.horizontal)
                    
                    // BOUTONS D'ACTION
                    if userId != authVM.currentUser?.id {
                        HStack(spacing: 12) {
                            // Ajouter / Statut ami
                            if isFriend {
                                Label("Ami", systemImage: "person.fill.checkmark")
                                    .font(.subheadline).bold()
                                    .foregroundColor(.green)
                                    .padding(.horizontal, 16)
                                    .padding(.vertical, 10)
                                    .background(Color.green.opacity(0.1))
                                    .cornerRadius(10)
                            } else if requestSent {
                                Label("Envoyé", systemImage: "clock")
                                    .font(.subheadline).bold()
                                    .foregroundColor(.orange)
                                    .padding(.horizontal, 16)
                                    .padding(.vertical, 10)
                                    .background(Color.orange.opacity(0.1))
                                    .cornerRadius(10)
                            } else if requestReceived {
                                Button(action: { Task { await acceptFriend() } }) {
                                    Label("Accepter", systemImage: "person.badge.plus")
                                        .font(.subheadline).bold()
                                }
                                .padding(.horizontal, 16)
                                .padding(.vertical, 10)
                                .background(Color.green)
                                .foregroundColor(.white)
                                .cornerRadius(10)
                            } else {
                                Button(action: { Task { await sendFriendRequest() } }) {
                                    Label("Ajouter", systemImage: "person.badge.plus")
                                        .font(.subheadline).bold()
                                }
                                .padding(.horizontal, 16)
                                .padding(.vertical, 10)
                                .background(Color.nexusBlue)
                                .foregroundColor(.white)
                                .cornerRadius(10)
                            }
                            
                            // Message privé
                            Button(action: { showMessageSheet = true }) {
                                Label("Message", systemImage: "paperplane.fill")
                                    .font(.subheadline).bold()
                            }
                            .padding(.horizontal, 16)
                            .padding(.vertical, 10)
                            .background(Color.purple)
                            .foregroundColor(.white)
                            .cornerRadius(10)
                        }
                        .padding(.horizontal)
                    }
                    
                    // PROGRESSION
                    if !progressionData.isEmpty {
                        VStack(alignment: .leading, spacing: 10) {
                            Label("Progression", systemImage: "chart.line.uptrend.xyaxis")
                                .font(.headline).foregroundColor(.nexusBlue)
                            Divider()
                            
                            // Mini graphique simplifié
                            HStack(alignment: .bottom, spacing: 6) {
                                ForEach(progressionData) { point in
                                    VStack(spacing: 4) {
                                        Text("+\(point.points)")
                                            .font(.system(size: 9))
                                            .foregroundColor(.nexusBlue)
                                        
                                        RoundedRectangle(cornerRadius: 4)
                                            .fill(Color.nexusBlue.opacity(0.7))
                                            .frame(width: 28, height: barHeight(for: point.points))
                                        
                                        Text(point.label)
                                            .font(.system(size: 9))
                                            .foregroundColor(.gray)
                                    }
                                }
                            }
                            .frame(maxWidth: .infinity)
                            .padding(.top, 5)
                        }
                        .nexusCard()
                        .padding(.horizontal)
                    }
                    
                    // HISTORIQUE RECENT
                    if !recentMatches.isEmpty {
                        VStack(alignment: .leading, spacing: 10) {
                            Label("Derniers matchs", systemImage: "clock.arrow.circlepath")
                                .font(.headline).foregroundColor(.nexusBlue)
                            Divider()
                            
                            ForEach(recentMatches) { m in
                                HStack {
                                    VStack(alignment: .leading, spacing: 3) {
                                        Text(m.titre)
                                            .font(.subheadline).bold()
                                        Text(m.dateStr)
                                            .font(.caption).foregroundColor(.gray)
                                    }
                                    Spacer()
                                    Text(m.resultat)
                                        .font(.caption).bold()
                                        .padding(.horizontal, 8)
                                        .padding(.vertical, 4)
                                        .background(m.isWin ? Color.green.opacity(0.15) : (m.isDraw ? Color.gray.opacity(0.15) : Color.red.opacity(0.15)))
                                        .foregroundColor(m.isWin ? .green : (m.isDraw ? .gray : .red))
                                        .cornerRadius(6)
                                }
                                if m.id != recentMatches.last?.id { Divider() }
                            }
                        }
                        .nexusCard()
                        .padding(.horizontal)
                    }
                    
                    Spacer().frame(height: 40)
                }
            } else {
                VStack(spacing: 16) {
                    Image(systemName: "person.slash")
                        .font(.system(size: 40)).foregroundColor(.gray)
                    Text("Profil introuvable")
                        .font(.subheadline).foregroundColor(.gray)
                }
                .padding(.top, 100)
            }
        }
        .navigationTitle("Profil")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            if userId != authVM.currentUser?.id {
                ToolbarItem(placement: .navigationBarTrailing) {
                    Menu {
                        Button(role: .destructive, action: {
                            Task { await reportUser() }
                        }) {
                            Label("Signaler", systemImage: "exclamationmark.bubble")
                        }
                        Button(role: .destructive, action: {
                            Task { await blockUser() }
                        }) {
                            Label("Bloquer", systemImage: "hand.raised.fill")
                        }
                    } label: {
                        Image(systemName: "ellipsis.circle").font(.title3)
                    }
                }
            }
        }
        .alert("Signalement envoyé", isPresented: $showReportAlert) {
            Button("OK", role: .cancel) {}
        } message: {
            Text("Merci. Nous allons examiner ce profil.")
        }
        .alert("Utilisateur bloqué", isPresented: $showBlockAlert) {
            Button("OK", role: .cancel) { dismiss() }
        } message: {
            Text("Vous ne verrez plus cette personne.")
        }
        .sheet(isPresented: $showMessageSheet) {
            NavigationView {
                PrivateChatView(otherUserId: userId, otherPseudo: profile?.pseudo ?? "Joueur")
                    .toolbar {
                        ToolbarItem(placement: .navigationBarLeading) {
                            Button("Fermer") { showMessageSheet = false }
                        }
                    }
            }
        }
        .task {
            await authVM.checkSession()
            await loadAll()
        }
    }
    
    // MARK: - Helpers
    
    func statItem(value: String, label: String) -> some View {
        VStack(spacing: 3) {
            Text(value).font(.title3).bold()
            Text(label).font(.caption).foregroundColor(.gray)
        }
        .frame(maxWidth: .infinity)
    }
    
    func barHeight(for points: Int) -> CGFloat {
        let maxPts = progressionData.map { $0.points }.max() ?? 1
        guard maxPts > 0 else { return 10 }
        return CGFloat(points) / CGFloat(maxPts) * 80 + 10
    }
    
    // MARK: - Data Loading
    
    func loadAll() async {
        isLoading = true
        
        // Profil
        do {
            profile = try await supabase.from("joueurs")
                .select().eq("id", value: userId).single().execute().value
        } catch {
            print("Err profile: \(error)")
        }
        
        // Relation d'amitié
        if let myId = authVM.currentUser?.id {
            do {
                struct Rel: Decodable { let id_demandeur: UUID; let id_receveur: UUID; let statut: String }
                let rels: [Rel] = try await supabase.from("amis")
                    .select("id_demandeur, id_receveur, statut")
                    .or("and(id_demandeur.eq.\(myId),id_receveur.eq.\(userId)),and(id_demandeur.eq.\(userId),id_receveur.eq.\(myId))")
                    .execute().value
                
                if let rel = rels.first {
                    if rel.statut == Constants.FriendshipStatus.accepted {
                        isFriend = true
                    } else if rel.statut == Constants.FriendshipStatus.pending {
                        if rel.id_demandeur == myId {
                            requestSent = true
                        } else {
                            requestReceived = true
                        }
                    }
                }
            } catch {
                print("Err relation: \(error)")
            }
        }
        
        // Nombre d'amis
        do {
            let count = try await supabase.from("amis")
                .select("id", head: true, count: .exact)
                .eq("statut", value: Constants.FriendshipStatus.accepted)
                .or("id_demandeur.eq.\(userId),id_receveur.eq.\(userId)")
                .execute().count ?? 0
            friendCount = count
        } catch {
            print("Err friend count: \(error)")
        }
        
        // Stats matchs
        do {
            struct Inscription: Decodable {
                let id_match: UUID
                let equipe: Int?
                let matchs: MatchRef
            }
            struct MatchRef: Decodable {
                let id: UUID
                let statut: String
                let score_a: Int?
                let score_b: Int?
                let lieu_nom: String
                let titre: String?
                let date_heure: Date
            }
            
            let inscriptions: [Inscription] = try await supabase.from("inscriptions")
                .select("id_match, equipe, matchs!inner(id, statut, score_a, score_b, lieu_nom, titre, date_heure)")
                .eq("id_joueur", value: userId)
                .execute().value
            
            let finished = inscriptions.filter { $0.matchs.statut == "termine" }
            matchCount = inscriptions.count
            
            var wins = 0
            var recent: [UserMatchHistory] = []
            
            let dateFormatter = DateFormatter()
            dateFormatter.locale = Locale(identifier: "fr_FR")
            dateFormatter.dateStyle = .medium
            dateFormatter.timeStyle = .short
            
            for ins in finished.prefix(10) {
                let m = ins.matchs
                let team = ins.equipe ?? 0
                var isWin = false
                var isDraw = false
                var resultText = ""
                
                if let sa = m.score_a, let sb = m.score_b {
                    if sa == sb {
                        isDraw = true; resultText = "Nul \(sa)-\(sb)"
                    } else if (team == 1 && sa > sb) || (team == 2 && sb > sa) {
                        isWin = true; wins += 1; resultText = "Victoire \(sa)-\(sb)"
                    } else {
                        resultText = "Défaite \(sa)-\(sb)"
                    }
                } else {
                    resultText = "Terminé"
                }
                
                recent.append(UserMatchHistory(
                    id: m.id,
                    titre: m.titre ?? m.lieu_nom,
                    dateStr: dateFormatter.string(from: m.date_heure),
                    resultat: resultText,
                    isWin: isWin,
                    isDraw: isDraw
                ))
            }
            
            winCount = wins
            recentMatches = Array(recent.prefix(5))
            
        } catch {
            print("Err stats: \(error)")
        }
        
        // Progression (points gagnés par mois, basé sur les matchs terminés)
        await loadProgression()
        
        isLoading = false
    }
    
    func loadProgression() async {
        do {
            struct MatchPts: Decodable {
                let date_heure: Date
                let score_a: Int?
                let score_b: Int?
            }
            struct InsPts: Decodable {
                let equipe: Int?
                let matchs: MatchPts
            }
            
            let data: [InsPts] = try await supabase.from("inscriptions")
                .select("equipe, matchs!inner(date_heure, score_a, score_b)")
                .eq("id_joueur", value: userId)
                .eq("matchs.statut", value: "termine")
                .order("matchs(date_heure)", ascending: true)
                .execute().value
            
            // Grouper par mois
            let monthFormatter = DateFormatter()
            monthFormatter.locale = Locale(identifier: "fr_FR")
            monthFormatter.dateFormat = "MMM"
            
            var byMonth: [(key: String, value: Int)] = []
            var grouped: [String: Int] = [:]
            var orderedKeys: [String] = []
            
            for ins in data {
                let m = ins.matchs
                let team = ins.equipe ?? 0
                var pts = 3 // participation
                if let sa = m.score_a, let sb = m.score_b {
                    if sa == sb { pts = 5 }
                    else if (team == 1 && sa > sb) || (team == 2 && sb > sa) { pts = 10 }
                }
                
                let monthKey = monthFormatter.string(from: m.date_heure)
                if grouped[monthKey] == nil {
                    orderedKeys.append(monthKey)
                }
                grouped[monthKey, default: 0] += pts
            }
            
            for key in orderedKeys.suffix(6) {
                byMonth.append((key: key, value: grouped[key] ?? 0))
            }
            
            progressionData = byMonth.map {
                ProgressionPoint(label: $0.key, points: $0.value)
            }
        } catch {
            print("Err progression: \(error)")
        }
    }
    
    // MARK: - Actions
    
    func sendFriendRequest() async {
        guard let myId = authVM.currentUser?.id else { return }
        do {
            struct AmiIn: Encodable { let id_demandeur: String; let id_receveur: String; let statut: String }
            try await supabase.from("amis")
                .insert(AmiIn(id_demandeur: myId.uuidString, id_receveur: userId.uuidString, statut: Constants.FriendshipStatus.pending))
                .execute()
            
            // Notification
            struct PseudoOnly: Decodable { let pseudo: String }
            let p: PseudoOnly = try await supabase.from("joueurs")
                .select("pseudo").eq("id", value: myId).single().execute().value
            
            struct NotifIn: Encodable { let user_id: UUID; let type: String; let title: String; let message: String; let related_id: UUID }
            try await supabase.from("notifications")
                .insert(NotifIn(user_id: userId, type: Constants.NotificationType.friendRequest, title: "Nouvelle demande", message: "\(p.pseudo) souhaite vous ajouter.", related_id: myId))
                .execute()
            
            requestSent = true
        } catch {
            print("Err friend request: \(error)")
        }
    }
    
    func acceptFriend() async {
        guard let myId = authVM.currentUser?.id else { return }
        do {
            try await supabase.from("amis")
                .update(["statut": Constants.FriendshipStatus.accepted])
                .eq("id_demandeur", value: userId)
                .eq("id_receveur", value: myId)
                .execute()
            
            // Notification
            struct PseudoOnly: Decodable { let pseudo: String }
            let p: PseudoOnly = try await supabase.from("joueurs")
                .select("pseudo").eq("id", value: myId).single().execute().value
            
            struct NotifIn: Encodable { let user_id: UUID; let type: String; let title: String; let message: String; let related_id: UUID }
            try await supabase.from("notifications")
                .insert(NotifIn(user_id: userId, type: Constants.NotificationType.friendAccepted, title: "Ami accepté", message: "\(p.pseudo) a accepté votre demande.", related_id: myId))
                .execute()
            
            isFriend = true
            requestReceived = false
        } catch {
            print("Err accept: \(error)")
        }
    }
    
    func reportUser() async {
        guard let myId = authVM.currentUser?.id else { return }
        struct ReportIn: Encodable { let reporter_id: UUID; let reported_id: UUID; let reason: String }
        do {
            try await supabase.from("signalements")
                .insert(ReportIn(reporter_id: myId, reported_id: userId, reason: "Signalement profil"))
                .execute()
            showReportAlert = true
        } catch { print("Err report: \(error)") }
    }
    
    func blockUser() async {
        guard let myId = authVM.currentUser?.id else { return }
        struct BlockIn: Encodable { let blocker_id: UUID; let blocked_id: UUID }
        do {
            try await supabase.from("bloques")
                .insert(BlockIn(blocker_id: myId, blocked_id: userId))
                .execute()
            // Supprimer l'amitié si elle existe
            _ = try? await supabase.from("amis").delete()
                .eq("id_demandeur", value: myId).eq("id_receveur", value: userId).execute()
            _ = try? await supabase.from("amis").delete()
                .eq("id_demandeur", value: userId).eq("id_receveur", value: myId).execute()
            showBlockAlert = true
        } catch { print("Err block: \(error)") }
    }
}

// MARK: - Models locaux

struct UserMatchHistory: Identifiable {
    let id: UUID
    let titre: String
    let dateStr: String
    let resultat: String
    let isWin: Bool
    let isDraw: Bool
}

struct ProgressionPoint: Identifiable {
    let id = UUID()
    let label: String
    let points: Int
}
