//
//  MatchDetailView.swift
//  NexusSport
//

import SwiftUI
import Supabase
import MapKit

struct MatchDetailView: View {
    let match: Match
    let sport: Sport?
    @StateObject var authVM = AuthViewModel()
    @Environment(\.dismiss) var dismiss
    
    // --- ÉTATS ---
    @State private var participants: [Participant] = []
    @State private var organizerPseudo: String = "Chargement..."
    
    // Map
    @State private var region = MKCoordinateRegion(center: CLLocationCoordinate2D(latitude: 48.8566, longitude: 2.3522), span: MKCoordinateSpan(latitudeDelta: 0.01, longitudeDelta: 0.01))
    @State private var coord: CLLocationCoordinate2D?
    
    // Permissions & UI
    @State private var isOrga = false
    @State private var isPart = false
    @State private var showEditSheet = false
    @State private var showFinishSheet = false
    @State private var isLoadingAction = false
    @State private var showDeleteAlert = false
    
    // Alerte pour la file d'attente
    @State private var showWaitlistAlert = false
    
    var body: some View {
        ZStack {
            // CORRECTION ICI : On utilise une couleur système standard pour éviter le crash
            Color(uiColor: .systemGroupedBackground).edgesIgnoringSafeArea(.all)
            
            ScrollView {
                VStack(spacing: 20) {
                    
                    // 1. Infos et Carte
                    infoCard
                    
                    // 2. Actions Joueur
                    actionsCard
                    
                    // 3. Actions Admin
                    adminCard
                    
                    // 4. Liste des équipes
                    teamsCard
                    
                    Spacer().frame(height: 50)
                }
                .padding()
            }
        }
        .navigationTitle("Détails")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .navigationBarTrailing) {
                if isPart {
                    NavigationLink(destination: ChatView(matchId: match.id)) {
                        Image(systemName: "message.fill").foregroundColor(.blue)
                    }
                }
            }
        }
        .onAppear { Task { await load() } }
        
        // Sheets
        .sheet(isPresented: $showEditSheet) {
            CreateMatchView(sport: sport ?? Sport(id: 0, nom_sport: "Inconnu"), matchToEdit: match)
        }
        .onChange(of: showEditSheet) { isPresented in
            if !isPresented { Task { await load() } }
        }
        .sheet(isPresented: $showFinishSheet) {
            FinishMatchView(match: match)
        }
        .onChange(of: showFinishSheet) { isPresented in
            if !isPresented { Task { await load() } }
        }
        
        // --- ALERTE LISTE D'ATTENTE ---
        .alert("Match Complet", isPresented: $showWaitlistAlert) {
            Button("OK", role: .cancel) { }
        } message: {
            Text("Le match est plein. Vous avez été placé sur la liste d'attente. Vous serez notifié si une place se libère.")
        }
    }
    
    // MARK: - SOUS-VUES
    
    // 1. Carte d'infos
    var infoCard: some View {
        VStack(alignment: .leading, spacing: 15) {
            HStack(alignment: .top) {
                VStack(alignment: .leading, spacing: 5) {
                    Text(match.lieu_nom)
                        .font(.title2).bold().foregroundColor(.primary)
                    
                    HStack {
                        Image(systemName: "crown.fill").foregroundColor(.orange).font(.caption)
                        Text("Organisé par \(organizerPseudo)")
                            .font(.caption).foregroundColor(.gray)
                    }
                }
                Spacer()
                Button(action: openGPS) {
                    Image(systemName: "location.circle.fill")
                        .font(.system(size: 45))
                        .foregroundColor(.blue)
                        .shadow(color: .blue.opacity(0.3), radius: 5)
                }
            }
            
            Divider()
            
            HStack {
                Label(match.dateFormatee, systemImage: "calendar")
                Spacer()
                Text(match.adresse).lineLimit(1)
            }
            .font(.subheadline).foregroundColor(.gray)
            
            Map(coordinateRegion: $region, annotationItems: coord != nil ? [Pin(c: coord!)] : []) { p in
                MapMarker(coordinate: p.c, tint: .blue)
            }
            .frame(height: 180)
            .cornerRadius(15)
            .onTapGesture { openGPS() }
            
        }
        .padding()
        .background(Color.white)
        .cornerRadius(15)
        .shadow(color: .black.opacity(0.05), radius: 5, x: 0, y: 2)
    }
    
    // 2. Carte Actions Joueurs
    @ViewBuilder
    var actionsCard: some View {
        if match.statut != "termine" {
            VStack(spacing: 15) {
                if isPart {
                    NavigationLink(destination: ChatView(matchId: match.id)) {
                        HStack {
                            Image(systemName: "bubble.left.and.bubble.right.fill")
                            Text("Discussion d'équipe")
                        }
                        .padding()
                        .frame(maxWidth: .infinity)
                        .background(Color.blue)
                        .foregroundColor(.white)
                        .cornerRadius(10)
                    }
                    
                    Button(action: { Task { await quit() } }) {
                        if isLoadingAction { ProgressView().tint(.white) } else { Text("Se désister") }
                    }
                    .padding()
                    .frame(maxWidth: .infinity)
                    .background(Color.red.opacity(0.8))
                    .foregroundColor(.white)
                    .cornerRadius(10)
                    
                } else {
                    Button(action: { Task { await join() } }) {
                        if isLoadingAction { ProgressView().tint(.white) } else { Text("Rejoindre le match") }
                    }
                    .padding()
                    .frame(maxWidth: .infinity)
                    .background(Color.blue)
                    .foregroundColor(.white)
                    .cornerRadius(10)
                }
                
                // Indicateur si complet (uniquement pour ceux qui ne sont pas inscrits)
                if participants.filter({ $0.statut == "titulaire" }).count >= match.max_participants && !isPart {
                    Text("⚠️ Match complet - Inscription en liste d'attente").font(.caption).foregroundColor(.orange)
                }
            }
            .padding()
            .background(Color.white)
            .cornerRadius(15)
            .shadow(color: .black.opacity(0.05), radius: 5, x: 0, y: 2)
        } else {
            VStack(spacing: 5) {
                Text("🏁 Match Terminé").font(.headline).foregroundColor(.gray)
                Text("Score : \(match.score_a ?? 0) - \(match.score_b ?? 0)")
                    .font(.title2).bold().foregroundColor(.primary)
            }
            .padding()
            .frame(maxWidth: .infinity)
            .background(Color.white)
            .cornerRadius(15)
            .shadow(color: .black.opacity(0.05), radius: 5, x: 0, y: 2)
        }
    }
    
    // 3. Carte Admin
    @ViewBuilder
    var adminCard: some View {
        if isOrga {
            VStack(alignment: .leading, spacing: 15) {
                Label("Zone Organisateur", systemImage: "gearshape.fill")
                    .font(.headline).foregroundColor(.primary)
                
                Divider()
                
                if match.statut != "termine" {
                    HStack(spacing: 10) {
                        Button(action: { showEditSheet = true }) {
                            VStack { Image(systemName: "pencil"); Text("Modifier").font(.caption) }
                                .padding(10)
                                .frame(maxWidth: .infinity)
                                .background(Color.gray.opacity(0.2))
                                .cornerRadius(8)
                        }
                        
                        Button(action: { Task { await randomizeTeams() } }) {
                            VStack { Image(systemName: "shuffle"); Text("Mélanger").font(.caption) }
                                .padding(10)
                                .frame(maxWidth: .infinity)
                                .background(Color.orange.opacity(0.2))
                                .foregroundColor(.orange)
                                .cornerRadius(8)
                        }
                    }
                    
                    Button(action: { showFinishSheet = true }) {
                        HStack {
                            Image(systemName: "flag.checkered")
                            Text("Saisir le score & Terminer")
                        }
                        .padding()
                        .frame(maxWidth: .infinity)
                        .background(Color.green)
                        .foregroundColor(.white)
                        .cornerRadius(10)
                    }
                    
                    Button(role: .destructive, action: { showDeleteAlert = true }) {
                        Label("Annuler l'événement", systemImage: "trash")
                            .foregroundColor(.red).font(.caption)
                            .frame(maxWidth: .infinity, alignment: .center)
                            .padding(.top, 5)
                    }
                    .alert("Annuler l'événement ?", isPresented: $showDeleteAlert) {
                        Button("Non, garder", role: .cancel) { }
                        Button("Oui, supprimer", role: .destructive) {
                            Task {
                                await deleteMatch()
                                dismiss()
                            }
                        }
                    } message: {
                        Text("Êtes-vous sûr ? Cette action est irréversible.")
                    }
                    
                } else {
                    VStack(alignment: .center, spacing: 5) {
                        Text("✅ Ce match est terminé").font(.headline).foregroundColor(.green)
                        Text("Score final : \(match.score_a ?? 0) - \(match.score_b ?? 0)")
                            .font(.title3).bold().foregroundColor(.primary)
                    }
                    .frame(maxWidth: .infinity)
                }
            }
            .padding()
            .background(Color.white)
            .cornerRadius(15)
            .shadow(color: .black.opacity(0.05), radius: 5, x: 0, y: 2)
        }
    }
    
    // 4. Carte Équipes
    var teamsCard: some View {
        VStack(alignment: .leading, spacing: 15) {
            HStack {
                Text("Joueurs").font(.headline).foregroundColor(.primary)
                Spacer()
                // On compte uniquement les TITULAIRES pour l'affichage X / Max
                let titulairesCount = participants.filter { $0.statut == "titulaire" }.count
                Text("\(titulairesCount) / \(match.max_participants)")
                    .font(.subheadline).bold().foregroundColor(.blue)
            }
            
            Divider()
            
            HStack(alignment: .top, spacing: 15) {
                // On affiche dans les colonnes uniquement les TITULAIRES
                TeamColumn(
                    title: "Équipe A",
                    color: .blue,
                    players: participants.filter{$0.equipe == 1 && $0.statut == "titulaire"},
                    onJoin: { Task { await setTeam(1) } },
                    isUserPart: isPart,
                    isTermine: match.statut == "termine"
                )
                
                Divider()
                
                TeamColumn(
                    title: "Équipe B",
                    color: .orange,
                    players: participants.filter{$0.equipe == 2 && $0.statut == "titulaire"},
                    onJoin: { Task { await setTeam(2) } },
                    isUserPart: isPart,
                    isTermine: match.statut == "termine"
                )
            }
            
            // --- SECTION TITULAIRES SANS ÉQUIPE ---
            let titulairesSansEquipe = participants.filter { ($0.equipe == 0 || $0.equipe == nil) && $0.statut == "titulaire" }
            if !titulairesSansEquipe.isEmpty {
                Divider()
                Text("Joueurs à placer :").font(.caption).foregroundColor(.gray)
                ForEach(titulairesSansEquipe) { p in
                    playerRow(p)
                }
            }
            
            // --- SECTION LISTE D'ATTENTE ---
            let waitingList = participants.filter { $0.statut == "attente" }
            if !waitingList.isEmpty {
                Divider()
                HStack {
                    Image(systemName: "hourglass")
                    Text("Liste d'attente :")
                }
                .font(.caption).foregroundColor(.orange).bold()
                
                ForEach(waitingList) { p in
                    HStack {
                        Text(p.pseudo).font(.subheadline).italic().foregroundColor(.gray)
                        Spacer()
                    }
                }
            }
        }
        .padding()
        .background(Color.white)
        .cornerRadius(15)
        .shadow(color: .black.opacity(0.05), radius: 5, x: 0, y: 2)
    }
    
    // Vue ligne joueur (pour éviter la répétition)
    func playerRow(_ p: Participant) -> some View {
        HStack {
            Text(p.pseudo).font(.subheadline)
            Spacer()
            if isOrga && match.statut != "termine" {
                Button("A") { Task { await assignPlayer(p.id_joueur, team: 1) } }
                    .font(.caption).bold().padding(5).background(Color.blue.opacity(0.2)).cornerRadius(5)
                Button("B") { Task { await assignPlayer(p.id_joueur, team: 2) } }
                    .font(.caption).bold().padding(5).background(Color.orange.opacity(0.2)).cornerRadius(5)
            }
        }
    }
    
    // --- COLONNE D'ÉQUIPE ---
    func TeamColumn(title: String, color: Color, players: [Participant], onJoin: @escaping () -> Void, isUserPart: Bool, isTermine: Bool) -> some View {
        VStack {
            Text(title).bold().foregroundColor(color)
            if players.isEmpty {
                Text("-").font(.caption).foregroundColor(.gray)
            }
            ForEach(players) { p in
                HStack {
                    Image(systemName: "person.fill").font(.caption).foregroundColor(color)
                    Text(p.pseudo).font(.subheadline).lineLimit(1)
                }
            }
            if isUserPart && !isTermine && !players.contains(where: { $0.id_joueur == authVM.currentUser?.id }) {
                Button("Rejoindre", action: onJoin)
                    .font(.caption).padding(6)
                    .background(color.opacity(0.1)).foregroundColor(color)
                    .cornerRadius(8).padding(.top, 5)
            }
        }.frame(maxWidth: .infinity)
    }
    
    // --- LOGIQUE ---
    struct Pin: Identifiable { let id = UUID(); let c: CLLocationCoordinate2D }
    
    // 1. REJOINDRE
    func join() async {
        isLoadingAction = true
        guard let userId = authVM.currentUser?.id else { return }
        
        do {
            let status: String = try await supabase.database
                .rpc("rejoindre_match", params: [
                    "p_match_id": match.id.uuidString,
                    "p_user_id": userId.uuidString
                ])
                .execute()
                .value
            
            print("✅ Inscription réussie. Statut : \(status)")
            
            if status == "attente" {
                showWaitlistAlert = true
            }
            
            await load()
            
        } catch {
            print("❌ Erreur inscription : \(error)")
        }
        isLoadingAction = false
    }
    
    // 2. QUITTER
    func quit() async {
        isLoadingAction = true
        guard let userId = authVM.currentUser?.id else { return }
        
        do {
            try await supabase.database
                .from("inscriptions")
                .delete()
                .eq("id_match", value: match.id.uuidString)
                .eq("id_joueur", value: userId.uuidString)
                .execute()
            
            print("✅ Désinscription effectuée.")
            await load()
            
        } catch {
            print("❌ Erreur désinscription : \(error)")
        }
        isLoadingAction = false
    }
    
    func load() async {
        await authVM.checkSession()
        guard let uid = authVM.currentUser?.id else { return }
        isOrga = (match.id_organisateur == uid)
        do {
            // CORRECTION IMPORTANTE : On inclut 'created_at' dans le tri pour que le First-In-First-Out fonctionne
            participants = try await supabase.database.from("inscriptions")
                .select("id, id_joueur, statut, equipe, created_at, joueurs!inner(pseudo)")
                .eq("id_match", value: match.id)
                .order("created_at", ascending: true) // Important pour la file d'attente
                .execute().value
            
            isPart = participants.contains { $0.id_joueur == uid }
            
            if let orgaId = match.id_organisateur {
                let profile: UserProfile = try await supabase.database.from("joueurs").select().eq("id", value: orgaId).single().execute().value
                self.organizerPseudo = profile.pseudo ?? "Inconnu"
            }
            CLGeocoder().geocodeAddressString(match.adresse) { places, _ in
                if let loc = places?.first?.location {
                    coord = loc.coordinate
                    region.center = loc.coordinate
                }
            }
        } catch { print("Erreur load: \(error)") }
    }
    
    func openGPS() {
        let addressEncoded = match.adresse.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed) ?? ""
        if let url = URL(string: "http://maps.apple.com/?q=\(addressEncoded)") { UIApplication.shared.open(url) }
    }
    
    func setTeam(_ t: Int) async {
        guard let uid = authVM.currentUser?.id else { return }
        try? await supabase.database.from("inscriptions").update(["equipe": t]).eq("id_match", value: match.id).eq("id_joueur", value: uid).execute()
        await load()
    }
    
    func assignPlayer(_ playerId: UUID, team: Int) async {
        try? await supabase.database.from("inscriptions").update(["equipe": team]).eq("id_match", value: match.id).eq("id_joueur", value: playerId).execute()
        await load()
    }
    
    func deleteMatch() async {
        try? await supabase.database.from("matchs").delete().eq("id", value: match.id).execute()
    }
    
    func randomizeTeams() async {
        let titulaires = participants.filter { $0.statut == "titulaire" }
        guard isOrga, !titulaires.isEmpty else { return }
        
        let shuffled = titulaires.shuffled()
        let mid = shuffled.count / 2
        let teamA = shuffled[0..<mid]
        let teamB = shuffled[mid..<shuffled.count]
        
        for p in teamA { try? await supabase.database.from("inscriptions").update(["equipe": 1]).eq("id", value: p.id).execute() }
        for p in teamB { try? await supabase.database.from("inscriptions").update(["equipe": 2]).eq("id", value: p.id).execute() }
        await load()
    }
}
