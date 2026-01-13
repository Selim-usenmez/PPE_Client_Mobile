//
//  ChatView.swift
//  NexusSport
//

import SwiftUI
import Supabase
import Combine

// Structures de données
struct ChatViewSender: Decodable { let pseudo: String? }
struct ChatMessage: Identifiable, Decodable, Equatable {
    let id: UUID
    let user_id: UUID
    let content: String
    let created_at: String
    let sender: ChatViewSender?
    
    enum CodingKeys: String, CodingKey { case id, user_id, content, created_at, sender = "sender" }
    
    var pseudoAuteur: String { sender?.pseudo ?? "Inconnu" }
    
    static func == (lhs: ChatMessage, rhs: ChatMessage) -> Bool {
        return lhs.id == rhs.id
    }
}

struct ChatView: View {
    let matchId: UUID
    @StateObject var authVM = AuthViewModel()
    
    // Données
    @State private var messages: [ChatMessage] = []
    @State private var blockedUserIDs: Set<UUID> = []
    
    // Interface
    @State private var text = ""
    @State private var messageToReport: ChatMessage? = nil
    
    // Gestion Realtime
    @State private var realtimeTask: Task<Void, Never>? = nil
    
    // Champs du formulaire de signalement
    @State private var reportReason: String = "Insultes"
    @State private var reportComment: String = ""
    @State private var blockAlso: Bool = false
    let reasons = ["Insultes / Harcèlement", "Spam / Pub", "Contenu inapproprié", "Arnaque", "Autre"]
    
    var body: some View {
        VStack {
            // LISTE DES MESSAGES
            ScrollViewReader { proxy in
                List(messages) { msg in
                    HStack {
                        // CAS 1 : C'est MOI
                        if msg.user_id == authVM.currentUser?.id {
                            Spacer()
                            Text(msg.content)
                                .padding()
                                .background(Color.blue)
                                .foregroundColor(.white)
                                .cornerRadius(10)
                        }
                        // CAS 2 : UTILISATEUR BLOQUÉ
                        else if blockedUserIDs.contains(msg.user_id) {
                            HStack {
                                Image(systemName: "hand.raised.slash.fill").foregroundColor(.gray)
                                Text("Message masqué (Bloqué)")
                                    .font(.caption).italic().foregroundColor(.gray)
                            }
                            .padding(10)
                            .background(Color.gray.opacity(0.1))
                            .cornerRadius(8)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .contextMenu {
                                Button("Débloquer cet utilisateur") {
                                    Task { await unblockUser(userId: msg.user_id) }
                                }
                            }
                        }
                        // CAS 3 : MESSAGE REÇU
                        else {
                            VStack(alignment: .leading) {
                                Text(msg.pseudoAuteur).font(.caption).foregroundColor(.gray)
                                Text(msg.content)
                                    .padding()
                                    .background(Color.gray.opacity(0.2))
                                    .cornerRadius(10)
                            }
                            .contextMenu {
                                Button(role: .destructive) {
                                    self.reportReason = "Insultes"
                                    self.reportComment = ""
                                    self.blockAlso = false
                                    self.messageToReport = msg
                                } label: { Label("Signaler / Bloquer", systemImage: "flag") }
                            }
                            Spacer()
                        }
                    }
                    .listRowSeparator(.hidden)
                    .id(msg.id)
                }
                .listStyle(.plain)
                .onChange(of: messages) { _ in
                    if let lastId = messages.last?.id {
                        withAnimation { proxy.scrollTo(lastId, anchor: .bottom) }
                    }
                }
            }
            
            // ZONE DE SAISIE
            HStack {
                TextField("Message...", text: $text)
                    .textFieldStyle(.roundedBorder)
                Button(action: send) {
                    Image(systemName: "paperplane.fill")
                }
            }
            .padding()
        }
        .navigationTitle("Chat")
        .task {
            await authVM.checkSession()
            await load()
            await subscribe()
        }
        .onDisappear {
            realtimeTask?.cancel()
        }
        
        // SHEET SIGNALEMENT
        .sheet(item: $messageToReport) { msg in
            NavigationView {
                Form {
                    Section(header: Text("Signalement")) {
                        Text("Message : \"\(msg.content)\"").font(.caption).foregroundColor(.gray)
                        Picker("Motif", selection: $reportReason) {
                            ForEach(reasons, id: \.self) { r in Text(r) }
                        }
                        TextField("Commentaire...", text: $reportComment)
                    }
                    Section(header: Text("Actions")) {
                        Toggle(isOn: $blockAlso) {
                            Label("Bloquer \(msg.pseudoAuteur)", systemImage: "hand.raised.fill").foregroundColor(.red)
                        }
                    }
                    Button(action: { Task { await submitReport(msg: msg) } }) {
                        Text("Envoyer").frame(maxWidth: .infinity, alignment: .center).foregroundColor(.white).padding().background(Color.red).cornerRadius(10)
                    }.listRowBackground(Color.clear)
                }
                .navigationTitle("Signaler")
                .toolbar { ToolbarItem(placement: .navigationBarLeading) { Button("Annuler") { messageToReport = nil } } }
            }
            .presentationDetents([.medium])
        }
    }
    
    // --- 1. CHARGEMENT ---
    func load() async {
        if authVM.currentUser == nil { await authVM.checkSession() }
        
        guard let myId = authVM.currentUser?.id else { return }
        
        do {
            struct BlockEntry: Decodable { let blocked_id: UUID }
            let blocks: [BlockEntry] = try await supabase.database.from("bloques")
                .select("blocked_id").eq("blocker_id", value: myId).execute().value
            self.blockedUserIDs = Set(blocks.map { $0.blocked_id })
            
            self.messages = try await supabase.database.from("messages")
                .select("id, user_id, content, created_at, sender:joueurs(pseudo)")
                .eq("match_id", value: matchId.uuidString)
                .order("created_at", ascending: true)
                .execute().value
        } catch { print("❌ Erreur load: \(error)") }
    }
    
    // --- 2. TEMPS RÉEL (REALTIME) ---
    func subscribe() async {
        realtimeTask?.cancel()
        realtimeTask = Task {
            let channel = supabase.channel("match_\(matchId)")
            let insertions = channel.postgresChange(InsertAction.self, schema: "public", table: "messages", filter: "match_id=eq.\(matchId.uuidString)")
            
            await channel.subscribe()
            
            for await _ in insertions {
                await load()
            }
        }
    }
    
    // --- 3. ENVOI AVEC NOTIFICATIONS ENRICHIES ---
    // --- 3. ENVOI AVEC FORMATAGE "PSEUDO - EVENT / DATE" ---
    // ✅ VERSION CORRIGÉE ET AVEC LOGS DE DEBUG

    func send() {
        guard let uid = authVM.currentUser?.id, !text.isEmpty else {
            print("❌ Pas d'user ou text vide")
            return
        }
        let content = text
        text = ""
        
        Task {
            do {
                // A. Insérer le message
                print("📝 Insertion du message...")
                try await supabase.database.from("messages")
                    .insert(MsgIn(match_id: matchId.uuidString, user_id: uid.uuidString, content: content))
                    .execute()
                print("✅ Message inséré")
                
                // B. Rechargement immédiat
                await load()
                
                
                                struct MatchInfo: Decodable {
                                    let lieu_nom: String
                                    let date_heure: String
                                    let sport: SportDetail?
                                }
                                struct SportDetail: Decodable {
                                    let nom_sport: String
                                }
                                
                                print("🔍 Récupération infos match...")
                                let matchInfo: MatchInfo = try await supabase.database
                                    .from("matchs")
                                    .select("lieu_nom, date_heure, sport:sports(nom_sport)")
                                    .eq("id", value: matchId.uuidString)
                                    .single()
                                    .execute()
                                    .value
                                print("✅ Match info: \(matchInfo.lieu_nom)")
                                
                                // D. Récupérer le pseudo de l'expéditeur
                                struct PseudoOnly: Decodable { let pseudo: String }
                                print("🔍 Récupération pseudo...")
                                let p: PseudoOnly = try await supabase.database
                                    .from("joueurs")
                                    .select("pseudo")
                                    .eq("id", value: uid.uuidString)
                                    .single()
                                    .execute()
                                    .value
                                print("✅ Pseudo: \(p.pseudo)")
                                
                                // E. Récupérer les autres participants (SANS l'envoyeur)
                                struct PartSimple: Decodable { let id_joueur: UUID }
                                print("🔍 Récupération participants...")
                                let others: [PartSimple] = try await supabase.database
                                    .from("inscriptions")
                                    .select("id_joueur")
                                    .eq("id_match", value: matchId.uuidString)
                                    .neq("id_joueur", value: uid.uuidString)
                                    .execute()
                                    .value
                                print("✅ Participants trouvés: \(others.count)")
                                
                                // Exclure aussi les utilisateurs bloqués
                                let validOthers = others.filter { !blockedUserIDs.contains($0.id_joueur) }
                                print("✅ Participants valides (non bloqués): \(validOthers.count)")
                                
                                // F. PRÉPARATION DU VISUEL
                                // 1. Formatage de la date
                                var dateStr = ""
                                let dateFormatters = [
                                    "yyyy-MM-dd'T'HH:mm:ss.SSSZ",  // ISO8601 avec ms
                                    "yyyy-MM-dd'T'HH:mm:ssZ",       // ISO8601
                                    "yyyy-MM-dd HH:mm:ss",          // Format simple
                                    "dd/MM/yyyy HH:mm:ss"           // Format FR
                                ]
                                
                                for formatString in dateFormatters {
                                    let formatter = DateFormatter()
                                    formatter.dateFormat = formatString
                                    formatter.locale = Locale(identifier: "en_US_POSIX")
                                    formatter.timeZone = TimeZone(secondsFromGMT: 0)
                                    
                                    if let dateObj = formatter.date(from: matchInfo.date_heure) {
                                        let printFormatter = DateFormatter()
                                        printFormatter.dateFormat = "dd/MM"
                                        dateStr = printFormatter.string(from: dateObj)
                                        break
                                    }
                                }
                                print("✅ Date formatée: \(dateStr) (raw: \(matchInfo.date_heure))")
                                
                                // 2. Création du sous-titre
                                let matchName = matchInfo.lieu_nom
                                let sportName = matchInfo.sport?.nom_sport ?? "Sport"
                                let subtitle = "\(matchName) / \(dateStr)"
                
                print("✅ Subtitle: \(subtitle)")
                
                // 3. Création des notifications
                print("📤 Création de \(validOthers.count) notifications...")
                let notifs = validOthers.map {
                    NotifInEnriched(
                        user_id: $0.id_joueur,
                        type: "chat",
                        title: p.pseudo,
                        subtitle: subtitle,
                        message: content,
                        related_id: matchId,
                        sender_name: p.pseudo,
                        match_name: matchName,
                        sport_name: sportName
                    )
                }
                
                if !notifs.isEmpty {
                    print("📥 Insertion des \(notifs.count) notifications en base...")
                    print("🔍 Première notification: \(notifs[0])")
                    
                    try await supabase.database
                        .from("notifications")
                        .insert(notifs)
                        .execute()
                    
                    print("✅ \(notifs.count) notifications insérées avec succès !")
                    print("   - Titre: \(p.pseudo)")
                    print("   - Subtitle: \(subtitle)")
                    print("   - Message: \(content)")
                } else {
                    print("⚠️ Pas de participants pour envoyer des notifs")
                }
                
            } catch {
                print("❌ Erreur complète:")
                print("   Type: \(type(of: error))")
                print("   Message: \(error.localizedDescription)")
                print("   Full: \(error)")
                
                // Afficher plus de détails sur l'erreur Supabase
                if let decodingError = error as? DecodingError {
                    print("   Erreur décodage: \(decodingError)")
                }
            }
        }
    }
    
    // --- 4. SÉCURITÉ ---
    func submitReport(msg: ChatMessage) async {
        guard let myId = authVM.currentUser?.id else { return }
        let reason = reportComment.isEmpty ? reportReason : "\(reportReason) - \(reportComment)"
        do {
            try await supabase.database.from("signalements").insert(ReportIn(reporter_id: myId, reported_id: msg.user_id, message_id: msg.id, reason: reason)).execute()
            if blockAlso {
                try await supabase.database.from("bloques").insert(BlockIn(blocker_id: myId, blocked_id: msg.user_id)).execute()
                try? await supabase.database.from("amis").delete().eq("id_demandeur", value: myId.uuidString).eq("id_receveur", value: msg.user_id.uuidString).execute()
                try? await supabase.database.from("amis").delete().eq("id_demandeur", value: msg.user_id.uuidString).eq("id_receveur", value: myId.uuidString).execute()
            }
            messageToReport = nil
            await load()
        } catch { print("❌ Erreur report: \(error)") }
    }
    
    func unblockUser(userId: UUID) async {
        guard let myId = authVM.currentUser?.id else { return }
        try? await supabase.database.from("bloques").delete().eq("blocker_id", value: myId.uuidString).eq("blocked_id", value: userId.uuidString).execute()
        await load()
    }
    
    // Structures internes
    struct MsgIn: Encodable {
        let match_id: String
        let user_id: String
        let content: String
    }
    
    struct ReportIn: Encodable {
        let reporter_id: UUID
        let reported_id: UUID
        let message_id: UUID
        let reason: String
    }
    
    struct BlockIn: Encodable {
        let blocker_id: UUID
        let blocked_id: UUID
    }
    
    struct NotifInEnriched: Encodable {
        let user_id: UUID
        let type: String
        let title: String
        let subtitle: String
        let message: String
        let related_id: UUID
        let sender_name: String
        let match_name: String
        let sport_name: String
    }
}
