//
//  MatchDetailView.swift
//  NexusSport
//

import SwiftUI
import Supabase
import MapKit

struct MatchDetailView: View {
    let match: Match
    let sport: Sport
    @StateObject var authVM = AuthViewModel()
    @Environment(\.dismiss) var dismiss // Pour fermer la vue après suppression
    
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
    
    // NOUVEAU : État pour l'alerte de suppression
    @State private var showDeleteAlert = false
    
    var body: some View {
        ZStack {
            // Fond
            Color.nexusLight.edgesIgnoringSafeArea(.all)
            
            ScrollView {
                VStack(spacing: 20) {
                    
                    // --- CARTE 1 : INFOS, ORGANISATEUR & GPS ---
                    VStack(alignment: .leading, spacing: 15) {
                        HStack(alignment: .top) {
                            VStack(alignment: .leading, spacing: 5) {
                                Text(match.lieu_nom)
                                    .font(.title2).bold().foregroundColor(.nexusDark)
                                
                                // Affichage de l'organisateur
                                HStack {
                                    Image(systemName: "crown.fill").foregroundColor(.orange).font(.caption)
                                    Text("Organisé par \(organizerPseudo)")
                                        .font(.caption).foregroundColor(.gray)
                                }
                            }
                            
                            Spacer()
                            
                            // BOUTON GPS
                            Button(action: openGPS) {
                                Image(systemName: "location.circle.fill")
                                    .font(.system(size: 45))
                                    .foregroundColor(.nexusBlue)
                                    .shadow(color: .nexusBlue.opacity(0.3), radius: 5)
                            }
                        }
                        
                        Divider()
                        
                        HStack {
                            Label(match.dateFormatee, systemImage: "calendar")
                            Spacer()
                            Text(match.adresse).lineLimit(1)
                        }
                        .font(.subheadline).foregroundColor(.gray)
                        
                        // Map
                        Map(coordinateRegion: $region, annotationItems: coord != nil ? [Pin(c: coord!)] : []) { p in
                            MapMarker(coordinate: p.c, tint: .nexusBlue)
                        }
                        .frame(height: 180)
                        .cornerRadius(15)
                        .onTapGesture { openGPS() }
                        
                    }.nexusCard()
                    
                    // --- CARTE 2 : ACTIONS JOUEUR ---
                    if match.statut != "termine" {
                        VStack(spacing: 15) {
                            if isPart {
                                // 1. BOUTON CHAT
                                NavigationLink(destination: ChatView(matchId: match.id)) {
                                    HStack {
                                        Image(systemName: "bubble.left.and.bubble.right.fill")
                                        Text("Discussion d'équipe")
                                    }
                                }
                                .buttonStyle(NexusButtonStyle(color: .nexusBlue))
                                
                                // 2. BOUTON SE DÉSISTER
                                Button(action: { Task { await quit() } }) {
                                    if isLoadingAction { ProgressView().tint(.white) } else { Text("Se désister") }
                                }
                                .buttonStyle(NexusButtonStyle(color: .red.opacity(0.8)))
                                
                            } else {
                                // Bouton Rejoindre
                                Button(action: { Task { await join() } }) {
                                    if isLoadingAction { ProgressView().tint(.white) } else { Text("Rejoindre le match") }
                                }
                                .buttonStyle(NexusButtonStyle())
                                .disabled(participants.count >= match.max_participants)
                            }
                            
                            if participants.count >= match.max_participants && !isPart {
                                Text("⚠️ Match complet").font(.caption).foregroundColor(.orange)
                            }
                        }
                        .padding(.horizontal)
                    }
                    
                    // --- CARTE 3 : ACTIONS ORGANISATEUR (ADMIN) ---
                    if isOrga {
                        VStack(alignment: .leading, spacing: 15) {
                            Label("Zone Organisateur", systemImage: "gearshape.fill")
                                .font(.headline).foregroundColor(.nexusDark)
                            
                            Divider()
                            
                            // Si match EN COURS
                            if match.statut != "termine" {
                                HStack(spacing: 10) {
                                    Button(action: { showEditSheet = true }) {
                                        VStack { Image(systemName: "pencil"); Text("Modifier").font(.caption) }
                                    }.buttonStyle(NexusButtonStyle(color: .gray))
                                    
                                    Button(action: { Task { await randomizeTeams() } }) {
                                        VStack { Image(systemName: "shuffle"); Text("Mélanger").font(.caption) }
                                    }.buttonStyle(NexusButtonStyle(color: .orange))
                                }
                                
                                // BOUTON TERMINER (OUVRE LA SHEET)
                                Button(action: { showFinishSheet = true }) {
                                    HStack {
                                        Image(systemName: "flag.checkered")
                                        Text("Saisir le score & Terminer")
                                    }
                                }
                                .buttonStyle(NexusButtonStyle(color: .green))
                                .padding(.top, 5)
                                
                                // --- BOUTON ANNULER (SÉCURISÉ) ---
                                Button(role: .destructive, action: { showDeleteAlert = true }) {
                                    Label("Annuler l'événement", systemImage: "trash")
                                        .foregroundColor(.red).font(.caption)
                                        .frame(maxWidth: .infinity, alignment: .center)
                                        .padding(.top, 5)
                                }
                                // La pop-up de confirmation
                                .alert("Annuler l'événement ?", isPresented: $showDeleteAlert) {
                                    Button("Non, garder", role: .cancel) { }
                                    Button("Oui, supprimer", role: .destructive) {
                                        Task {
                                            await deleteMatch()
                                            dismiss() // On ferme la page après suppression
                                        }
                                    }
                                } message: {
                                    Text("Êtes-vous sûr ? Cette action est irréversible et supprimera le match pour tous les participants.")
                                }
                                
                            } else {
                                // Si match TERMINÉ
                                VStack(alignment: .center, spacing: 5) {
                                    Text("✅ Ce match est terminé").font(.headline).foregroundColor(.green)
                                    Text("Score final : \(match.score_a ?? 0) - \(match.score_b ?? 0)")
                                        .font(.title3).bold().foregroundColor(.nexusDark)
                                }
                                .frame(maxWidth: .infinity)
                            }
                            
                        }.nexusCard()
                    } else if match.statut == "termine" {
                        // Affichage pour les joueurs normaux si terminé
                        VStack(spacing: 5) {
                            Text("🏁 Match Terminé").font(.headline).foregroundColor(.gray)
                            Text("Score : \(match.score_a ?? 0) - \(match.score_b ?? 0)")
                                .font(.title2).bold().foregroundColor(.nexusDark)
                        }.nexusCard()
                    }
                    
                    // --- CARTE 4 : ÉQUIPES ---
                    VStack(alignment: .leading, spacing: 15) {
                        HStack {
                            Text("Joueurs").font(.headline).foregroundColor(.nexusDark)
                            Spacer()
                            Text("\(participants.count) / \(match.max_participants)")
                                .font(.subheadline).bold().foregroundColor(.nexusBlue)
                        }
                        
                        Divider()
                        
                        HStack(alignment: .top, spacing: 15) {
                            TeamColumn(
                                title: "Équipe A",
                                color: .nexusBlue,
                                players: participants.filter{$0.equipe == 1},
                                onJoin: { Task { await setTeam(1) } },
                                isUserPart: isPart,
                                isTermine: match.statut == "termine"
                            )
                            
                            Divider()
                            
                            TeamColumn(
                                title: "Équipe B",
                                color: .orange,
                                players: participants.filter{$0.equipe == 2},
                                onJoin: { Task { await setTeam(2) } },
                                isUserPart: isPart,
                                isTermine: match.statut == "termine"
                            )
                        }
                        
                        let waiting = participants.filter { $0.equipe == 0 || $0.equipe == nil }
                        if !waiting.isEmpty {
                            Divider()
                            Text("En attente :").font(.caption).foregroundColor(.gray)
                            ForEach(waiting) { p in
                                HStack {
                                    Text(p.pseudo).font(.subheadline)
                                    Spacer()
                                    if isOrga && match.statut != "termine" {
                                        Button("A") { Task { await assignPlayer(p.id_joueur, team: 1) } }
                                            .font(.caption).bold().padding(5).background(Color.nexusBlue.opacity(0.2)).cornerRadius(5)
                                        Button("B") { Task { await assignPlayer(p.id_joueur, team: 2) } }
                                            .font(.caption).bold().padding(5).background(Color.orange.opacity(0.2)).cornerRadius(5)
                                    }
                                }
                            }
                        }
                    }.nexusCard()
                    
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
                        Image(systemName: "message.fill").foregroundColor(.nexusBlue)
                    }
                }
            }
        }
        .onAppear { Task { await load() } }
        // SHEET ÉDITION
        .sheet(isPresented: $showEditSheet) {
            CreateMatchView(sport: sport, matchToEdit: match)
        }
        .onChange(of: showEditSheet) { isPresented in
            if !isPresented { Task { await load() } }
        }
        // SHEET FIN DE MATCH
        .sheet(isPresented: $showFinishSheet) {
            FinishMatchView(match: match)
        }
        .onChange(of: showFinishSheet) { isPresented in
            if !isPresented { Task { await load() } }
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
            // On ne peut plus rejoindre/changer si le match est fini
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
    
    func load() async {
        await authVM.checkSession()
        guard let uid = authVM.currentUser?.id else { return }
        isOrga = (match.id_organisateur == uid)
        do {
            participants = try await supabase.database.from("inscriptions")
                .select("id, id_joueur, statut, equipe, joueurs!inner(pseudo)")
                .eq("id_match", value: match.id)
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
    
    func join() async {
        isLoadingAction = true; guard let uid = authVM.currentUser?.id else { return }
        try? await supabase.database.from("inscriptions").insert(InscriptionParams(id_match: match.id.uuidString, id_joueur: uid.uuidString, statut: "titulaire")).execute()
        await load(); isLoadingAction = false
    }
    
    func quit() async {
        isLoadingAction = true; guard let uid = authVM.currentUser?.id else { return }
        try? await supabase.database.from("inscriptions").delete().eq("id_match", value: match.id).eq("id_joueur", value: uid).execute()
        await load(); isLoadingAction = false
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
        guard isOrga, !participants.isEmpty else { return }
        let shuffled = participants.shuffled()
        let mid = shuffled.count / 2
        let teamA = shuffled[0..<mid]
        let teamB = shuffled[mid..<shuffled.count]
        for p in teamA { try? await supabase.database.from("inscriptions").update(["equipe": 1]).eq("id", value: p.id).execute() }
        for p in teamB { try? await supabase.database.from("inscriptions").update(["equipe": 2]).eq("id", value: p.id).execute() }
        await load()
    }
}
