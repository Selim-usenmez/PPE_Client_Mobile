//
//  MatchDetailView.swift
//  NexusSport (GSB Vitality)
//

import SwiftUI
import Supabase
import MapKit

struct MatchDetailView: View {
    let match: Match
    let sport: Sport?
    @StateObject var authVM = AuthViewModel()
    @Environment(\.dismiss) var dismiss
    
    @State private var participants: [Participant] = []
    @State private var organizerPseudo: String = "..."
    @State private var region = MKCoordinateRegion(center: CLLocationCoordinate2D(latitude: 48.8566, longitude: 2.3522), span: MKCoordinateSpan(latitudeDelta: 0.01, longitudeDelta: 0.01))
    @State private var coord: CLLocationCoordinate2D?
    
    @State private var isOrga = false
    @State private var isPart = false
    @State private var showEditSheet = false
    @State private var showFinishSheet = false
    @State private var showWaitAlert = false
    
    // GESTION INVITATION POST-CRÉATION
    @State private var showInviteSheet = false
    @State private var selectedFriendsToInvite: Set<UUID> = []
    
    // Arbitre
    @State private var arbitrePseudo: String? = nil
    @State private var isArbitre = false
    @State private var showRefereeSheet = false
    @State private var realtimeTask: Task<Void, Never>? = nil
    
    var body: some View {
        ZStack {
            Color(uiColor: .systemGroupedBackground).edgesIgnoringSafeArea(.all)
            ScrollView {
                VStack(spacing: 20) {
                    
                    // 1. INFO
                    VStack(alignment: .leading, spacing: 15) {
                        HStack(alignment: .top) {
                            VStack(alignment: .leading, spacing: 5) {
                                Text(match.titre ?? match.lieu_nom).font(.title2).bold()
                                if let orgaId = match.id_organisateur {
                                    NavigationLink(destination: UserProfileView(userId: orgaId)) {
                                        Text("Responsable : \(organizerPseudo)").font(.caption).foregroundColor(.gray)
                                    }
                                } else {
                                    Text("Responsable : \(organizerPseudo)").font(.caption).foregroundColor(.gray)
                                }
                                // Badge Privé/Public
                                if match.visibilite == "prive" {
                                    Text("🔒 Événement Privé").font(.caption2).bold().foregroundColor(.white).padding(4).background(Color.red).cornerRadius(4)
                                } else {
                                    Text("🌍 Événement Public").font(.caption2).bold().foregroundColor(.white).padding(4).background(Color.green).cornerRadius(4)
                                }
                            }
                            Spacer()
                            Button(action: openGPS) { Image(systemName: "map.circle.fill").font(.system(size: 45)).foregroundColor(.nexusBlue) }
                        }
                        Divider()
                        HStack { Label(match.dateFormatee, systemImage: "calendar"); Spacer(); Text(match.adresse).lineLimit(1) }.font(.subheadline).foregroundColor(.gray)
                        if let d = match.description, !d.isEmpty { Text(d).font(.footnote).padding(8).background(Color.gray.opacity(0.1)).cornerRadius(8) }
                        Map(coordinateRegion: $region, annotationItems: coord != nil ? [Pin(c: coord!)] : []) { p in MapMarker(coordinate: p.c, tint: .blue) }
                            .frame(height: 180).cornerRadius(15).onTapGesture { openGPS() }
                    }.nexusCard()
                    
                    // 2. CONFIG SPORT
                    if let config = match.sport_config, !config.isEmpty {
                        VStack(alignment: .leading, spacing: 10) {
                            Label("Configuration", systemImage: "gearshape.2.fill")
                                .font(.headline).foregroundColor(.nexusBlue)
                            Divider()
                            ForEach(Array(config.keys.sorted()), id: \.self) { key in
                                if let value = config[key] {
                                    HStack {
                                        Text(sportConfigLabel(key))
                                            .foregroundColor(.gray)
                                        Spacer()
                                        Text(sportConfigValue(key, value: value))
                                            .bold()
                                    }
                                    .font(.subheadline)
                                }
                            }
                        }.nexusCard()
                    }
                    
                    // 3. ARBITRE
                    if match.avec_arbitre == true {
                        HStack(spacing: 12) {
                            Image(systemName: "person.badge.shield.checkmark.fill")
                                .font(.title2).foregroundColor(.orange)
                            VStack(alignment: .leading, spacing: 2) {
                                Text("Arbitre").font(.caption).foregroundColor(.gray)
                                Text(arbitrePseudo ?? "Non assigné").bold()
                            }
                            Spacer()
                            Text("🏅").font(.title)
                        }
                        .nexusCard()
                    }
                    
                    // 3b. BOUTON MODE ARBITRE
                    if isArbitre && match.statut != Constants.MatchStatus.termine {
                        Button(action: { showRefereeSheet = true }) {
                            HStack(spacing: 12) {
                                Image(systemName: "whistle.fill")
                                    .font(.title2)
                                VStack(alignment: .leading, spacing: 2) {
                                    Text("Mode Arbitre")
                                        .font(.headline).bold()
                                    Text("Gérer le match en direct")
                                        .font(.caption).foregroundColor(.white.opacity(0.8))
                                }
                                Spacer()
                                Image(systemName: "chevron.right")
                                    .font(.caption).foregroundColor(.white.opacity(0.6))
                            }
                            .padding()
                            .frame(maxWidth: .infinity)
                            .background(
                                LinearGradient(colors: [.orange, .red], startPoint: .leading, endPoint: .trailing)
                            )
                            .foregroundColor(.white)
                            .cornerRadius(16)
                            .shadow(color: .orange.opacity(0.3), radius: 8, y: 4)
                        }
                    }
                    
                    // 4. ACTIONS
                    if match.statut != "termine" {
                        VStack(spacing: 15) {
                            
                            // BOUTON INVITER (Seulement si je suis inscrit ou orga)
                            if isPart || isOrga {
                                Button(action: { showInviteSheet = true }) {
                                    HStack {
                                        Image(systemName: "person.badge.plus")
                                        Text("Inviter des collaborateurs")
                                    }
                                    .padding()
                                    .frame(maxWidth: .infinity)
                                    .background(Color.purple.opacity(0.1))
                                    .foregroundColor(.purple)
                                    .cornerRadius(10)
                                }
                            }
                            
                            if isPart {
                                NavigationLink(destination: ChatView(matchId: match.id)) {
                                    HStack { Image(systemName: "bubble.left.fill"); Text("Messagerie Groupe") }
                                        .padding().frame(maxWidth: .infinity).background(Color.nexusBlue).foregroundColor(.white).cornerRadius(10)
                                }
                                Button(action: { Task { await quit() } }) { Text("Annuler ma participation").frame(maxWidth: .infinity).padding().background(Color.red.opacity(0.8)).foregroundColor(.white).cornerRadius(10) }
                            } else {
                                Button(action: { Task { await join() } }) { Text("S'inscrire à l'événement").frame(maxWidth: .infinity).padding().background(Color.nexusBlue).foregroundColor(.white).cornerRadius(10) }
                            }
                            if participants.filter({$0.statut == "titulaire"}).count >= match.max_participants && !isPart {
                                Text("⚠️ Complet - En attente").font(.caption).foregroundColor(.orange)
                            }
                        }.nexusCard()
                    } else {
                        VStack { Text("🏁 Terminé").font(.headline); Text("Score : \(match.score_a ?? 0) - \(match.score_b ?? 0)").font(.title2).bold() }.nexusCard()
                    }
                    
                    // ... (ADMIN et PARTICIPANTS comme avant)
                    if isOrga {
                        VStack(alignment: .leading, spacing: 10) {
                            Label("Administration", systemImage: "gearshape.fill").font(.headline)
                            if match.statut != "termine" {
                                HStack {
                                    Button("Modifier") { showEditSheet = true }.frame(maxWidth: .infinity).padding(8).background(Color.gray.opacity(0.1)).cornerRadius(8)
                                    Button("Clôturer") { showFinishSheet = true }.frame(maxWidth: .infinity).padding(8).background(Color.green).foregroundColor(.white).cornerRadius(8)
                                }
                                Button("Annuler") { Task { await deleteMatch(); dismiss() } }.foregroundColor(.red).font(.caption).padding(.top, 5)
                            }
                        }.nexusCard()
                    }
                    
                    // SECTION PARTICIPANTS
                    VStack(alignment: .leading, spacing: 12) {
                        HStack {
                            Label("Participants", systemImage: "person.2.fill")
                                .font(.headline).foregroundColor(.nexusBlue)
                            Spacer()
                            Text("\(participants.filter{$0.statut=="titulaire"}.count) / \(match.max_participants)")
                                .font(.subheadline).bold()
                                .padding(.horizontal, 10).padding(.vertical, 4)
                                .background(Color.nexusBlue.opacity(0.1))
                                .foregroundColor(.nexusBlue)
                                .cornerRadius(8)
                        }
                        
                        Divider()
                        
                        let titulaires = participants.filter { $0.statut == "titulaire" }
                        let teamA = titulaires.filter { $0.equipe == 1 }
                        let teamB = titulaires.filter { $0.equipe == 2 }
                        let noTeam = titulaires.filter { $0.equipe == nil || $0.equipe == 0 }
                        let isTeamSport = sport?.isTeamBased ?? true
                        
                        if isTeamSport && (!teamA.isEmpty || !teamB.isEmpty) {
                            // Mode equipes
                            HStack(alignment: .top, spacing: 0) {
                                TeamCol(title: "Groupe A", color: .blue, players: teamA, teamId: 1)
                                Divider()
                                TeamCol(title: "Groupe B", color: .orange, players: teamB, teamId: 2)
                            }
                            
                            // Joueurs sans equipe
                            if !noTeam.isEmpty {
                                Divider()
                                Text("Sans équipe :").font(.caption).bold().foregroundColor(.gray)
                                ForEach(noTeam) { p in
                                    HStack(spacing: 10) {
                                        NavigationLink(destination: UserProfileView(userId: p.id_joueur)) {
                                            Text(p.pseudo).font(.subheadline).foregroundColor(.primary)
                                        }
                                        Spacer()
                                        if isPart && match.statut != "termine" {
                                            HStack(spacing: 6) {
                                                Button("A") { Task { await assignTeam(playerId: p.id_joueur, team: 1) } }
                                                    .font(.caption2).bold()
                                                    .padding(.horizontal, 8).padding(.vertical, 4)
                                                    .background(Color.blue.opacity(0.1)).foregroundColor(.blue)
                                                    .cornerRadius(6)
                                                Button("B") { Task { await assignTeam(playerId: p.id_joueur, team: 2) } }
                                                    .font(.caption2).bold()
                                                    .padding(.horizontal, 8).padding(.vertical, 4)
                                                    .background(Color.orange.opacity(0.1)).foregroundColor(.orange)
                                                    .cornerRadius(6)
                                            }
                                        }
                                    }
                                }
                            }
                            
                            // Bouton melanger les equipes (orga)
                            if isOrga && titulaires.count >= 2 && match.statut != "termine" {
                                Button(action: { Task { await randomizeTeams() } }) {
                                    HStack {
                                        Image(systemName: "shuffle")
                                        Text("Mélanger les équipes")
                                    }
                                    .font(.caption).bold()
                                    .padding(.horizontal, 12).padding(.vertical, 8)
                                    .frame(maxWidth: .infinity)
                                    .background(Color.nexusBlue.opacity(0.1))
                                    .foregroundColor(.nexusBlue)
                                    .cornerRadius(8)
                                }
                                .padding(.top, 4)
                            }
                        } else {
                            // Mode sans equipes (running, flechettes, etc)
                            ForEach(titulaires) { p in
                                HStack(spacing: 10) {
                                    Image(systemName: "person.fill")
                                        .font(.caption).foregroundColor(.nexusBlue)
                                    NavigationLink(destination: UserProfileView(userId: p.id_joueur)) {
                                        Text(p.pseudo).font(.subheadline).foregroundColor(.primary)
                                    }
                                    Spacer()
                                    if isOrga && p.id_joueur != authVM.currentUser?.id && match.statut != "termine" {
                                        Button(action: { Task { await kickPlayer(playerId: p.id_joueur) } }) {
                                            Image(systemName: "xmark.circle.fill")
                                                .font(.caption).foregroundColor(.red.opacity(0.6))
                                        }
                                    }
                                }
                            }
                            
                            if titulaires.isEmpty {
                                Text("Aucun participant").font(.caption).foregroundColor(.gray).padding(.vertical, 4)
                            }
                        }
                        
                        // Liste d'attente
                        let waitList = participants.filter { $0.statut == "attente" }
                        if !waitList.isEmpty {
                            Divider()
                            HStack {
                                Image(systemName: "clock.fill").font(.caption).foregroundColor(.orange)
                                Text("En attente (\(waitList.count))").font(.caption).bold().foregroundColor(.orange)
                            }
                            ForEach(waitList) { p in
                                HStack(spacing: 10) {
                                    NavigationLink(destination: UserProfileView(userId: p.id_joueur)) {
                                        Text(p.pseudo).font(.subheadline).italic().foregroundColor(.gray)
                                    }
                                    Spacer()
                                    if isOrga && match.statut != "termine" {
                                        Button(action: { Task { await acceptWaitingPlayer(playerId: p.id_joueur) } }) {
                                            Text("Accepter")
                                                .font(.caption2).bold()
                                                .padding(.horizontal, 8).padding(.vertical, 4)
                                                .background(Color.green.opacity(0.1)).foregroundColor(.green)
                                                .cornerRadius(6)
                                        }
                                        Button(action: { Task { await kickPlayer(playerId: p.id_joueur) } }) {
                                            Image(systemName: "xmark.circle.fill")
                                                .font(.caption).foregroundColor(.red.opacity(0.6))
                                        }
                                    }
                                }
                            }
                        }
                    }.nexusCard()
                    
                    Spacer().frame(height: 50)
                }.padding()
            }
        }
        .navigationTitle("Fiche Rencontre")
        .onAppear { Task { await load(); await loadArbitre(); await subscribeRealtime() } }
        .onDisappear { realtimeTask?.cancel() }
        .sheet(isPresented: $showEditSheet) { CreateMatchView(sport: sport ?? Sport(id: 0, nom_sport: "Activité"), matchToEdit: match) }
        .sheet(isPresented: $showFinishSheet) { FinishMatchView(match: match) }
        .fullScreenCover(isPresented: $showRefereeSheet) { RefereeView(match: match, sport: sport) }
        .alert("Complet", isPresented: $showWaitAlert) { Button("OK", role: .cancel) {} } message: { Text("Vous êtes en liste d'attente.") }
        
        // --- SHEET INVITATION ---
        .sheet(isPresented: $showInviteSheet) {
            NavigationView {
                VStack {
                    InviteFriendsView(selectedFriends: $selectedFriendsToInvite)
                    
                    Button(action: sendPostInvites) {
                        Text("Envoyer les invitations")
                            .bold().frame(maxWidth: .infinity).padding()
                            .background(selectedFriendsToInvite.isEmpty ? Color.gray : Color.purple)
                            .foregroundColor(.white).cornerRadius(15).padding()
                    }
                    .disabled(selectedFriendsToInvite.isEmpty)
                }
                .navigationTitle("Inviter")
                .toolbar { ToolbarItem(placement: .cancellationAction) { Button("Fermer") { showInviteSheet = false } } }
            }
            .presentationDetents([.medium, .large])
        }
    }
    
    // --- LOGIQUE INVITATION ---
    func sendPostInvites() {
        Task {
            guard let myId = authVM.currentUser?.id else { return }
            struct P: Decodable { let pseudo: String }
            let me: P = try await supabase.from("joueurs").select("pseudo").eq("id", value: myId).single().execute().value
            
            let titleEvent = match.titre ?? match.lieu_nom
            
            for friendId in selectedFriendsToInvite {
                // 1. Notification
                let notif = NotifInviteIn(
                    user_id: friendId,
                    type: Constants.NotificationType.eventInvite,
                    title: "Invitation",
                    message: "\(me.pseudo) t'invite à : \(titleEvent)",
                    related_id: match.id
                )
                _ = try? await supabase.from("notifications").insert(notif).execute()
                
                // 2. Pré-inscription en attente
                let inscription = InscriptionParams(
                    id_match: match.id.uuidString,
                    id_joueur: friendId.uuidString,
                    statut: Constants.ParticipantStatus.attente
                )
                _ = try? await supabase.from("inscriptions").insert(inscription).execute()
            }
            selectedFriendsToInvite.removeAll()
            showInviteSheet = false
            await load() // Recharger les participants
        }
    }
    
    // Structure locale pour l'envoi
    struct NotifInviteIn: Encodable {
        let user_id: UUID; let type: String; let title: String; let message: String; let related_id: UUID
    }
    
    // --- LOGIQUE STANDARD (Join, Quit...) ---
    struct Pin: Identifiable { let id = UUID(); let c: CLLocationCoordinate2D }
    
    func TeamCol(title: String, color: Color, players: [Participant], teamId: Int) -> some View {
        VStack {
            Text(title).bold().foregroundColor(color)
            ForEach(players) { p in
                NavigationLink(destination: UserProfileView(userId: p.id_joueur)) {
                    Text(p.pseudo).font(.subheadline).foregroundColor(.primary)
                }
            }
            if isPart && match.statut != "termine" && !players.contains(where: { $0.id_joueur == authVM.currentUser?.id }) {
                Button("Rejoindre") { Task { await setTeam(teamId) } }.font(.caption).padding(6).background(color.opacity(0.1)).foregroundColor(color).cornerRadius(8)
            }
        }.frame(maxWidth: .infinity)
    }
    
    func join() async {
        guard let uid = authVM.currentUser?.id else { return }
        do {
            let s: String = try await supabase.rpc("rejoindre_match", params: ["p_match_id": match.id.uuidString, "p_user_id": uid.uuidString]).execute().value
            if s == "attente" { showWaitAlert = true }
            
            // Notifier l'organisateur qu'un joueur a rejoint
            if let orgaId = match.id_organisateur, orgaId != uid {
                let myPseudo = await getMyPseudo()
                let titleEvent = match.titre ?? match.lieu_nom
                let notif = NotifInviteIn(
                    user_id: orgaId,
                    type: Constants.NotificationType.playerJoined,
                    title: "Nouveau participant",
                    message: "\(myPseudo) a rejoint \(titleEvent)",
                    related_id: match.id
                )
                _ = try? await supabase.from("notifications").insert(notif).execute()
            }
            
            await load()
        } catch { print("Err join: \(error)") }
    }
    
    func quit() async {
        guard let uid = authVM.currentUser?.id else { return }
        do {
            try await supabase.from("inscriptions").delete().eq("id_match", value: match.id).eq("id_joueur", value: uid).execute()
            
            // Notifier l'organisateur qu'un joueur a quitté
            if let orgaId = match.id_organisateur, orgaId != uid {
                let myPseudo = await getMyPseudo()
                let titleEvent = match.titre ?? match.lieu_nom
                let notif = NotifInviteIn(
                    user_id: orgaId,
                    type: Constants.NotificationType.playerLeft,
                    title: "Désistement",
                    message: "\(myPseudo) a quitté \(titleEvent)",
                    related_id: match.id
                )
                _ = try? await supabase.from("notifications").insert(notif).execute()
            }
            
            await load()
        } catch { print("Err quit: \(error)") }
    }
    
    func load() async {
        await authVM.checkSession(); guard let uid = authVM.currentUser?.id else { return }
        isOrga = (match.id_organisateur == uid)
        isArbitre = (match.avec_arbitre == true && match.arbitre_id == uid)
        do {
            participants = try await supabase.from("inscriptions").select("id, id_joueur, statut, equipe, joueurs!inner(pseudo)").eq("id_match", value: match.id).order("created_at", ascending: true).execute().value
            isPart = participants.contains { $0.id_joueur == uid }
            if let oid = match.id_organisateur { let p: UserProfile = try await supabase.from("joueurs").select().eq("id", value: oid).single().execute().value; organizerPseudo = p.pseudo ?? "Inconnu" }
            CLGeocoder().geocodeAddressString(match.adresse) { p, _ in if let l = p?.first?.location { coord = l.coordinate; region.center = l.coordinate } }
        } catch { print("Err load: \(error)") }
    }
    func openGPS() { if let url = URL(string: "http://maps.apple.com/?q=\(match.adresse.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed) ?? "")") { UIApplication.shared.open(url) } }
    func setTeam(_ t: Int) async { guard let uid = authVM.currentUser?.id else {return}; do { try await supabase.from("inscriptions").update(["equipe": t]).eq("id_match", value: match.id).eq("id_joueur", value: uid).execute(); await load() } catch { print("Err team: \(error)") } }
    func deleteMatch() async {
        do {
            // Notifier tous les participants que le match est annulé
            let titleEvent = match.titre ?? match.lieu_nom
            for p in participants where p.id_joueur != authVM.currentUser?.id {
                let notif = NotifInviteIn(
                    user_id: p.id_joueur,
                    type: Constants.NotificationType.matchCancelled,
                    title: "Match annulé",
                    message: "\(titleEvent) a été annulé par l'organisateur",
                    related_id: match.id
                )
                _ = try? await supabase.from("notifications").insert(notif).execute()
            }
            try await supabase.from("matchs").delete().eq("id", value: match.id).execute()
        } catch { print("Err delete: \(error)") }
    }
    
    func getMyPseudo() async -> String {
        guard let uid = authVM.currentUser?.id else { return "Quelqu'un" }
        do {
            struct P: Decodable { let pseudo: String }
            let p: P = try await supabase.from("joueurs").select("pseudo").eq("id", value: uid).single().execute().value
            return p.pseudo
        } catch { return "Quelqu'un" }
    }
    
    // --- HELPERS SPORT CONFIG ---
    func sportConfigLabel(_ key: String) -> String {
        switch key {
        case "format": return "Format"
        case "terrain": return "Terrain"
        case "duree_mi_temps": return "Durée mi-temps"
        case "duree_quart": return "Durée quart-temps"
        case "nb_sets": return "Nombre de sets"
        case "surface": return "Surface"
        case "distance": return "Distance"
        case "type": return "Type"
        case "mode": return "Mode de jeu"
        case "legs": return "Manches"
        case "double_out": return "Double-out"
        default: return key.capitalized
        }
    }
    
    func sportConfigValue(_ key: String, value: String) -> String {
        switch key {
        case "duree_mi_temps", "duree_quart": return "\(value) min"
        case "distance": return "\(value) km"
        case "terrain":
            switch value {
            case "herbe": return "Herbe"
            case "synthétique": return "Synthétique"
            case "salle": return "Salle"
            default: return value.capitalized
            }
        case "surface":
            switch value {
            case "terre_battue": return "Terre battue"
            case "dur": return "Dur"
            case "gazon": return "Gazon"
            case "synthétique": return "Synthétique"
            default: return value.capitalized
            }
        case "type":
            switch value {
            case "route": return "Route"
            case "trail": return "Trail"
            case "piste": return "Piste"
            default: return value.capitalized
            }
        case "double_out": return value == "oui" ? "Activé" : "Désactivé"
        case "nb_sets": return "\(value) set(s)"
        case "legs": return "\(value) manche(s)"
        default: return value
        }
    }
    
    func loadArbitre() async {
        guard let refId = match.arbitre_id else { return }
        do {
            let profil: UserProfile = try await supabase.from("joueurs")
                .select()
                .eq("id", value: refId)
                .single()
                .execute()
                .value
            arbitrePseudo = profil.pseudo ?? "Inconnu"
        } catch {
            print("Err arbitre: \(error)")
        }
    }
    func kickPlayer(playerId: UUID) async {
        do {
            try await supabase.from("inscriptions").delete()
                .eq("id_match", value: match.id)
                .eq("id_joueur", value: playerId)
                .execute()
            await load()
        } catch { print("Err kick: \(error)") }
    }
    
    func acceptWaitingPlayer(playerId: UUID) async {
        do {
            try await supabase.from("inscriptions")
                .update(["statut": Constants.ParticipantStatus.titulaire])
                .eq("id_match", value: match.id)
                .eq("id_joueur", value: playerId)
                .execute()
            await load()
        } catch { print("Err accept: \(error)") }
    }
    
    func assignTeam(playerId: UUID, team: Int) async {
        do {
            try await supabase.from("inscriptions")
                .update(["equipe": team])
                .eq("id_match", value: match.id)
                .eq("id_joueur", value: playerId)
                .execute()
            await load()
        } catch { print("Err assign: \(error)") }
    }
    
    func randomizeTeams() async {
        let tits = participants.filter { $0.statut == "titulaire" }
        guard isOrga, !tits.isEmpty else { return }
        let shuff = tits.shuffled(); let mid = shuff.count / 2
        for p in shuff[0..<mid] { _ = try? await supabase.from("inscriptions").update(["equipe": 1]).eq("id", value: p.id).execute() }
        for p in shuff[mid..<shuff.count] { _ = try? await supabase.from("inscriptions").update(["equipe": 2]).eq("id", value: p.id).execute() }
        await load()
    }
    
    func subscribeRealtime() async {
        realtimeTask?.cancel()
        realtimeTask = Task {
            let channel = supabase.channel("match_detail_\(match.id.uuidString.prefix(8))")
            let inscriptionChanges = channel.postgresChange(AnyAction.self, schema: "public", table: "inscriptions", filter: "id_match=eq.\(match.id.uuidString)")
            
            await channel.subscribe()
            
            for await _ in inscriptionChanges {
                await load()
            }
        }
    }
}
