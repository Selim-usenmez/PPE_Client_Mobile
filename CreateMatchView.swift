//
//  CreateMatchView.swift
//  NexusSport (GSB Vitality)
//

import SwiftUI
import Supabase
import MapKit

struct CreateMatchView: View {
    let sport: Sport
    var matchToEdit: Match? = nil
    @Environment(\.dismiss) var dismiss
    @StateObject private var addressVM = AddressViewModel()
    @StateObject private var authVM = AuthViewModel()
    
    // Champs standard
    @State private var lieu = ""
    @State private var date = Date()
    @State private var nbParticipants = 10
    
    // Champs pour le mode Personnalisé (ID 99)
    @State private var customTitle = ""
    @State private var customDescription = ""
    @State private var selectedIcon = "star.fill"
    
    // GESTION INVITATIONS INITIALES
    @State private var selectedFriendIDs: Set<UUID> = []
    
    // --- CONFIGURATION SPÉCIFIQUE AU SPORT ---
    // Football
    @State private var footballFormat = "5v5"
    @State private var footballTerrain = "synthétique"
    @State private var footballDureeMiTemps = "30"
    // Basketball
    @State private var basketFormat = "5v5"
    @State private var basketDureeQuart = "10"
    // Tennis
    @State private var tennisNbSets = "3"
    @State private var tennisSurface = "dur"
    // Running
    @State private var runningDistance = "10"
    @State private var runningDistanceCustom = ""
    @State private var runningType = "route"
    // Fléchettes
    @State private var flechettesMode = "501"
    @State private var flechettesLegs = "3"
    @State private var flechettesDoubleOut = true
    
    // --- SYSTÈME D'ARBITRE ---
    @State private var avecArbitre = false
    @State private var arbitreID: UUID? = nil
    @State private var showArbitrePicker = false
    @State private var friendsList: [SocialUser] = []
    
    // Liste d'icônes au choix
    let icons = ["star.fill", "figure.hiking", "bicycle", "carrot.fill", "cup.and.saucer.fill", "briefcase.fill", "party.popper.fill", "gamecontroller.fill"]
    
    @State private var isSending = false
    @State private var showSuggestions = false
    @State private var errorMessage: String?
    @State private var showErrorAlert = false
    
    // Est-ce le mode personnalisé ?
    var isCustomMode: Bool { return sport.id == Constants.SportID.personnalise }

    // MARK: - Sport Config Section
    
    @ViewBuilder
    var sportConfigSection: some View {
        VStack(alignment: .leading, spacing: 15) {
            switch sport.id {
            case Constants.SportID.football:
                SectionHeader(icon: "sportscourt.fill", title: "Config Football", subtitle: "Paramètres du match")
                
                Text("Format").font(.caption).foregroundColor(.gray)
                Picker("Format", selection: $footballFormat) {
                    Text("5v5").tag("5v5")
                    Text("7v7").tag("7v7")
                    Text("11v11").tag("11v11")
                }.pickerStyle(.segmented)
                
                Text("Type de terrain").font(.caption).foregroundColor(.gray)
                Picker("Terrain", selection: $footballTerrain) {
                    Text("Herbe").tag("herbe")
                    Text("Synthétique").tag("synthétique")
                    Text("Salle").tag("salle")
                }.pickerStyle(.segmented)
                
                Text("Durée mi-temps").font(.caption).foregroundColor(.gray)
                Picker("Durée", selection: $footballDureeMiTemps) {
                    Text("30 min").tag("30")
                    Text("45 min").tag("45")
                }.pickerStyle(.segmented)
                
            case Constants.SportID.basketball:
                SectionHeader(icon: "basketball.fill", title: "Config Basketball", subtitle: "Paramètres du match")
                
                Text("Format").font(.caption).foregroundColor(.gray)
                Picker("Format", selection: $basketFormat) {
                    Text("3x3").tag("3x3")
                    Text("5v5").tag("5v5")
                }.pickerStyle(.segmented)
                
                Text("Durée quart-temps").font(.caption).foregroundColor(.gray)
                Picker("Durée", selection: $basketDureeQuart) {
                    Text("8 min").tag("8")
                    Text("10 min").tag("10")
                    Text("12 min").tag("12")
                }.pickerStyle(.segmented)
                
            case Constants.SportID.tennis:
                SectionHeader(icon: "tennis.racket", title: "Config Tennis", subtitle: "Paramètres du match")
                
                Text("Nombre de sets").font(.caption).foregroundColor(.gray)
                Picker("Sets", selection: $tennisNbSets) {
                    Text("1 set").tag("1")
                    Text("3 sets").tag("3")
                    Text("5 sets").tag("5")
                }.pickerStyle(.segmented)
                
                Text("Surface").font(.caption).foregroundColor(.gray)
                Picker("Surface", selection: $tennisSurface) {
                    Text("Terre battue").tag("terre_battue")
                    Text("Dur").tag("dur")
                    Text("Gazon").tag("gazon")
                    Text("Synthétique").tag("synthétique")
                }.pickerStyle(.segmented)
                
            case Constants.SportID.running:
                SectionHeader(icon: "figure.run", title: "Config Running", subtitle: "Paramètres de la course")
                
                Text("Distance").font(.caption).foregroundColor(.gray)
                Picker("Distance", selection: $runningDistance) {
                    Text("5 km").tag("5")
                    Text("10 km").tag("10")
                    Text("21 km").tag("21")
                    Text("42 km").tag("42")
                }.pickerStyle(.segmented)
                
                Text("Type de course").font(.caption).foregroundColor(.gray)
                Picker("Type", selection: $runningType) {
                    Text("Route").tag("route")
                    Text("Trail").tag("trail")
                    Text("Piste").tag("piste")
                }.pickerStyle(.segmented)
                
            case Constants.SportID.flechettes:
                SectionHeader(icon: "target", title: "Config Fléchettes", subtitle: "Paramètres de la partie")
                
                Text("Mode de jeu").font(.caption).foregroundColor(.gray)
                Picker("Mode", selection: $flechettesMode) {
                    Text("301").tag("301")
                    Text("501").tag("501")
                    Text("Cricket").tag("cricket")
                }.pickerStyle(.segmented)
                
                Text("Nombre de manches (legs)").font(.caption).foregroundColor(.gray)
                Picker("Legs", selection: $flechettesLegs) {
                    Text("1").tag("1")
                    Text("3").tag("3")
                    Text("5").tag("5")
                    Text("7").tag("7")
                }.pickerStyle(.segmented)
                
                Toggle("Double-out", isOn: $flechettesDoubleOut)
                    .tint(.blue)
                
            default:
                EmptyView()
            }
        }
        .nexusCard()
        .padding(.horizontal)
    }
    
    // MARK: - Arbitre Section
    
    @ViewBuilder
    var arbitreSection: some View {
        VStack(alignment: .leading, spacing: 15) {
            SectionHeader(icon: "person.badge.shield.checkmark.fill", title: "Arbitre", subtitle: "Optionnel")
            
            Toggle("Avec arbitre", isOn: $avecArbitre)
                .tint(.blue)
            
            if avecArbitre {
                if let selectedId = arbitreID,
                   let friend = friendsList.first(where: { $0.id == selectedId }) {
                    HStack {
                        Image(systemName: "person.badge.shield.checkmark.fill")
                            .foregroundColor(.orange)
                        Text(friend.pseudo).bold()
                        Spacer()
                        Button("Changer") { showArbitrePicker = true }
                            .font(.caption).foregroundColor(.blue)
                    }
                    .padding(10)
                    .background(Color.orange.opacity(0.1))
                    .cornerRadius(10)
                } else {
                    Button(action: { showArbitrePicker = true }) {
                        HStack {
                            Image(systemName: "plus.circle.fill")
                            Text("Choisir un arbitre")
                        }
                        .padding()
                        .frame(maxWidth: .infinity)
                        .background(Color.orange.opacity(0.1))
                        .foregroundColor(.orange)
                        .cornerRadius(10)
                    }
                }
            }
        }
        .nexusCard()
        .padding(.horizontal)
        .sheet(isPresented: $showArbitrePicker) {
            NavigationView {
                List(friendsList) { friend in
                    Button(action: {
                        arbitreID = friend.id
                        showArbitrePicker = false
                    }) {
                        HStack {
                            Image(systemName: "person.circle.fill")
                                .font(.title2).foregroundColor(.gray)
                            Text(friend.pseudo)
                            Spacer()
                            if arbitreID == friend.id {
                                Image(systemName: "checkmark.circle.fill")
                                    .foregroundColor(.orange)
                            }
                        }
                    }
                    .foregroundColor(.primary)
                }
                .navigationTitle("Choisir l'arbitre")
                .toolbar {
                    ToolbarItem(placement: .cancellationAction) {
                        Button("Fermer") { showArbitrePicker = false }
                    }
                }
            }
            .presentationDetents([.medium])
        }
    }
    
    var body: some View {
        NavigationView {
            ZStack {
                Color(uiColor: .systemGroupedBackground).edgesIgnoringSafeArea(.all)
                
                ScrollView(showsIndicators: false) {
                    VStack(spacing: 20) {
                        
                        // 1. EN-TÊTE
                        HStack(spacing: 16) {
                            ZStack {
                                Circle().fill((isCustomMode ? Color.purple : Color.blue).opacity(0.1)).frame(width: 60, height: 60)
                                Image(systemName: isCustomMode ? selectedIcon : sport.systemIcon)
                                    .font(.system(size: 28))
                                    .foregroundColor(isCustomMode ? .purple : .blue)
                            }
                            VStack(alignment: .leading, spacing: 4) {
                                Text(matchToEdit != nil ? "Modification" : "Organisation")
                                    .font(.caption).foregroundColor(.gray).textCase(.uppercase)
                                
                                Text(isCustomMode && !customTitle.isEmpty ? customTitle : sport.nom_sport)
                                    .font(.title2).bold().foregroundColor(.primary)
                            }
                            Spacer()
                        }
                        .nexusCard()
                        .padding(.horizontal).padding(.top, 8)
                        
                        // 2. CONFIGURATION (Mode Personnalisé)
                        if isCustomMode {
                            VStack(alignment: .leading, spacing: 15) {
                                SectionHeader(icon: "pencil.and.outline", title: "Détails", subtitle: "Personnalisez votre activité")
                                
                                TextField("Nom de l'événement (Ex: Afterwork)", text: $customTitle)
                                    .padding().background(Color(.secondarySystemBackground)).cornerRadius(10)
                                
                                Text("Choisir une icône :").font(.caption).foregroundColor(.gray)
                                ScrollView(.horizontal, showsIndicators: false) {
                                    HStack(spacing: 15) {
                                        ForEach(icons, id: \.self) { icon in
                                            Button(action: { selectedIcon = icon }) {
                                                Image(systemName: icon).font(.title2)
                                                    .frame(width: 44, height: 44)
                                                    .background(selectedIcon == icon ? Color.purple : Color.gray.opacity(0.1))
                                                    .foregroundColor(selectedIcon == icon ? .white : .purple)
                                                    .clipShape(Circle())
                                            }
                                        }
                                    }
                                }
                                
                                TextField("Description (Optionnel)", text: $customDescription)
                                    .padding().background(Color(.secondarySystemBackground)).cornerRadius(10)
                            }
                            .nexusCard()
                            .padding(.horizontal)
                        }
                        
                        // 3. INVITATION AMIS (Si mode personnalisé)
                        if isCustomMode {
                            VStack(alignment: .leading) {
                                InviteFriendsView(selectedFriends: $selectedFriendIDs)
                            }
                            .nexusCard()
                            .padding(.horizontal)
                        }
                        
                        // 4. CONFIGURATION SPORT (si pas personnalisé)
                        if !isCustomMode {
                            sportConfigSection
                        }
                        
                        // 5. ARBITRE
                        arbitreSection
                        
                        // 6. LIEU
                        VStack(alignment: .leading, spacing: 15) {
                            SectionHeader(icon: "location.fill", title: "Lieu", subtitle: "Où se retrouver ?")
                            VStack(spacing: 10) {
                                CustomTextField(icon: "building.2.fill", placeholder: "Nom du lieu", text: $lieu)
                                CustomTextField(icon: "mappin.circle.fill", placeholder: "Adresse GPS", text: $addressVM.query, onEditingChanged: { e in withAnimation { showSuggestions = e } })
                            }
                            if showSuggestions && !addressVM.suggestions.isEmpty {
                                AddressSuggestionsView(suggestions: addressVM.suggestions) { s in
                                    addressVM.query = s.title + " " + s.subtitle
                                    withAnimation { showSuggestions = false }
                                    UIApplication.shared.sendAction(#selector(UIResponder.resignFirstResponder), to: nil, from: nil, for: nil)
                                }
                            }
                        }.nexusCard().padding(.horizontal)
                        
                        // 7. DATE
                        VStack(alignment: .leading, spacing: 15) {
                            SectionHeader(icon: "calendar", title: "Date", subtitle: "Quand ?")
                            DatePicker("", selection: $date, in: Date()..., displayedComponents: [.date, .hourAndMinute])
                                .datePickerStyle(.graphical)
                        }.nexusCard().padding(.horizontal)
                        
                        // 8. CAPACITÉ
                        VStack(alignment: .leading, spacing: 15) {
                            SectionHeader(icon: "person.2.fill", title: "Capacité", subtitle: "Jauge max")
                            VStack {
                                HStack {
                                    Text("Participants max")
                                    Spacer()
                                    Text("\(nbParticipants)").bold().foregroundColor(.blue)
                                }
                                Slider(value: Binding(get: {Double(nbParticipants)}, set: {nbParticipants = Int($0)}), in: Double(sport.minPlayers)...sport.maxPlayersLimit, step: 1)
                                HStack {
                                    ForEach(sport.capacitySuggestions, id: \.self) { val in
                                        QuickSelectButton(value: val, isSelected: nbParticipants == val) { nbParticipants = val }
                                    }
                                }
                            }
                        }.nexusCard().padding(.horizontal)
                        
                        // BOUTON FINAL
                        Button(action: save) {
                            if isSending { ProgressView().tint(.white) } else {
                                Text(matchToEdit != nil ? "Mettre à jour" : (selectedFriendIDs.isEmpty ? "Créer" : "Créer et Inviter")).bold().font(.title3)
                            }
                        }
                        .frame(maxWidth: .infinity).padding()
                        .background(isValid ? (isCustomMode ? Color.purple : Color.blue) : Color.gray)
                        .foregroundColor(.white).cornerRadius(15).padding()
                        .disabled(!isValid)
                    }
                }
            }
            .navigationTitle(isCustomMode ? "Sur mesure" : "Organisation")
            .navigationBarTitleDisplayMode(.inline)
            .onAppear {
                initData()
                Task {
                    await authVM.checkSession()
                    await loadFriends()
                }
            }
            .alert("Erreur", isPresented: $showErrorAlert) {
                Button("OK", role: .cancel) { }
            } message: {
                Text(errorMessage ?? "Erreur inconnue")
            }
        }
    }
    
    // MARK: - LOGIQUE
    
    var isValid: Bool {
        let baseValid = !lieu.isEmpty && !addressVM.query.isEmpty && !isSending
        if isCustomMode { return baseValid && !customTitle.isEmpty }
        return baseValid
    }
    
    /// Construit le dictionnaire sport_config selon le sport sélectionné
    var currentSportConfig: [String: String]? {
        switch sport.id {
        case Constants.SportID.football:
            return ["format": footballFormat, "terrain": footballTerrain, "duree_mi_temps": footballDureeMiTemps]
        case Constants.SportID.basketball:
            return ["format": basketFormat, "duree_quart": basketDureeQuart]
        case Constants.SportID.tennis:
            return ["nb_sets": tennisNbSets, "surface": tennisSurface]
        case Constants.SportID.running:
            return ["distance": runningDistance, "type": runningType]
        case Constants.SportID.flechettes:
            return ["mode": flechettesMode, "legs": flechettesLegs, "double_out": flechettesDoubleOut ? "oui" : "non"]
        default:
            return nil
        }
    }
    
    func initData() {
        if let m = matchToEdit {
            lieu = m.lieu_nom; addressVM.query = m.adresse; date = m.date_heure; nbParticipants = m.max_participants
            if let t = m.titre { customTitle = t }
            if let d = m.description { customDescription = d }
            if let i = m.icone { selectedIcon = i }
            
            // Charger la config sport existante
            if let config = m.sport_config {
                switch sport.id {
                case Constants.SportID.football:
                    footballFormat = config["format"] ?? "5v5"
                    footballTerrain = config["terrain"] ?? "synthétique"
                    footballDureeMiTemps = config["duree_mi_temps"] ?? "30"
                case Constants.SportID.basketball:
                    basketFormat = config["format"] ?? "5v5"
                    basketDureeQuart = config["duree_quart"] ?? "10"
                case Constants.SportID.tennis:
                    tennisNbSets = config["nb_sets"] ?? "3"
                    tennisSurface = config["surface"] ?? "dur"
                case Constants.SportID.running:
                    runningDistance = config["distance"] ?? "10"
                    runningType = config["type"] ?? "route"
                case Constants.SportID.flechettes:
                    flechettesMode = config["mode"] ?? "501"
                    flechettesLegs = config["legs"] ?? "3"
                    flechettesDoubleOut = config["double_out"] == "oui"
                default: break
                }
            }
            
            // Charger l'arbitre
            avecArbitre = m.avec_arbitre ?? false
            arbitreID = m.arbitre_id
        } else {
            nbParticipants = sport.defaultCapacity
        }
    }
    
    /// Charge la liste d'amis pour le picker arbitre
    func loadFriends() async {
        guard let myId = try? await supabase.auth.session.user.id else { return }
        do {
            struct Relation: Decodable {
                let id_demandeur: UUID
                let id_receveur: UUID
            }
            
            let relations: [Relation] = try await supabase.from("amis")
                .select("id_demandeur, id_receveur")
                .eq("statut", value: Constants.FriendshipStatus.accepted)
                .or("id_demandeur.eq.\(myId),id_receveur.eq.\(myId)")
                .execute()
                .value
            
            let friendIDs = relations.map { $0.id_demandeur == myId ? $0.id_receveur : $0.id_demandeur }
            
            guard !friendIDs.isEmpty else { return }
            
            let idsString = friendIDs.map { $0.uuidString }
            friendsList = try await supabase.from("joueurs")
                .select("id, pseudo, avatar_url, niveau")
                .in("id", values: idsString)
                .execute()
                .value
        } catch {
            print("Erreur chargement amis: \(error)")
        }
    }
    
    func save() {
        isSending = true
        Task {
            do {
                let user = try await supabase.auth.session.user
                let dStr = ISO8601DateFormatter().string(from: date)
                
                // Champs optionnels
                let fTitle = isCustomMode ? customTitle : nil
                let fDesc = isCustomMode ? customDescription : nil
                let fIcon = isCustomMode ? selectedIcon : nil
                
                // Visibilité : custom -> privé, sinon -> public
                let visibility = isCustomMode ? Constants.MatchVisibility.privateMatch : Constants.MatchVisibility.publicMatch
                
                // Sport config et arbitre
                let config = currentSportConfig
                let hasArbitre = avecArbitre ? true : nil
                let refId = avecArbitre ? arbitreID?.uuidString : nil
                
                var newMatchId: UUID?
                
                if let m = matchToEdit {
                    let up = UpdateMatchParams(
                        id_sport: sport.id, lieu_nom: lieu, adresse: addressVM.query, date_heure: dStr, max_participants: nbParticipants,
                        titre: fTitle, description: fDesc, icone: fIcon,
                        visibilite: visibility,
                        sport_config: config,
                        avec_arbitre: hasArbitre,
                        arbitre_id: refId
                    )
                    try await supabase.from("matchs").update(up).eq("id", value: m.id).execute()
                    newMatchId = m.id
                } else {
                    let cr = CreateMatchParams(
                        id_sport: sport.id, lieu_nom: lieu, adresse: addressVM.query, date_heure: dStr, max_participants: nbParticipants,
                        id_organisateur: user.id.uuidString, statut: Constants.MatchStatus.ouvert,
                        titre: fTitle, description: fDesc, icone: fIcon,
                        visibilite: visibility,
                        sport_config: config,
                        avec_arbitre: hasArbitre,
                        arbitre_id: refId
                    )
                    let newM: Match = try await supabase.from("matchs").insert(cr).select().single().execute().value
                    newMatchId = newM.id
                    
                    let ins = InscriptionParams(id_match: newM.id.uuidString, id_joueur: user.id.uuidString, statut: Constants.ParticipantStatus.titulaire)
                    try await supabase.from("inscriptions").insert(ins).execute()
                }
                
                // Envoi des invitations si nécessaire
                if let mid = newMatchId, !selectedFriendIDs.isEmpty {
                    await sendInvites(matchId: mid, friendIDs: selectedFriendIDs)
                }
                
                dismiss()
            } catch {
                print("Erreur: \(error)")
                errorMessage = error.localizedDescription
                showErrorAlert = true
            }
            isSending = false
        }
    }
    
    // Fonction d'envoi groupé : notif + pré-inscription en attente
    func sendInvites(matchId: UUID, friendIDs: Set<UUID>) async {
        guard let myId = authVM.currentUser?.id else { return }
        
        // Structure locale pour l'envoi
        struct NotifInviteIn: Encodable {
            let user_id: UUID; let type: String; let title: String; let message: String; let related_id: UUID
        }
        
        // Récupérer le pseudo de l'envoyeur
        var myPseudo = "Quelqu'un"
        if let p: UserProfile = try? await supabase.from("joueurs").select().eq("id", value: myId).single().execute().value {
            myPseudo = p.pseudo ?? "Quelqu'un"
        }
        
        let eventTitle = customTitle.isEmpty ? sport.nom_sport : customTitle
        
        for friendId in friendIDs {
            // 1. Notification
            let notif = NotifInviteIn(
                user_id: friendId,
                type: Constants.NotificationType.eventInvite,
                title: "Invitation",
                message: "\(myPseudo) t'invite à : \(eventTitle)",
                related_id: matchId
            )
            _ = try? await supabase.from("notifications").insert(notif).execute()
            
            // 2. Pré-inscription en attente (pour que l'invité voie l'événement)
            let inscription = InscriptionParams(
                id_match: matchId.uuidString,
                id_joueur: friendId.uuidString,
                statut: Constants.ParticipantStatus.attente
            )
            _ = try? await supabase.from("inscriptions").insert(inscription).execute()
        }
    }
}
