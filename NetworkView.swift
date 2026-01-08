import SwiftUI
import Supabase

struct NetworkView: View {
    @StateObject var authVM = AuthViewModel()
    @State private var searchText = ""
    // J'utilise une structure locale pour éviter les conflits si UserSearch n'existe pas
    struct NetUser: Identifiable, Decodable { let id: UUID; let pseudo: String; let avatar_url: String? }
    @State private var searchResults: [NetUser] = []
    @State private var sentIDs: Set<UUID> = []
    @State private var infoMessage = ""
    
    var body: some View {
        NavigationView {
            VStack {
                TextField("Rechercher un joueur...", text: $searchText)
                    .textFieldStyle(.roundedBorder).padding()
                    .onChange(of: searchText) { val in if val.count > 2 { Task { await search() } } }
                
                List(searchResults) { user in
                    HStack {
                        Text(user.pseudo).bold()
                        Spacer()
                        if sentIDs.contains(user.id) {
                            Text("Envoyé").foregroundColor(.orange)
                        } else {
                            Button("Ajouter") { Task { await sendRequest(to: user.id) } }.buttonStyle(.borderedProminent)
                        }
                    }
                }
                if !infoMessage.isEmpty { Text(infoMessage).padding().foregroundColor(.green) }
            }
            .navigationTitle("Réseau")
            .onAppear { Task { await authVM.checkSession() } }
        }
    }
    
    func search() async {
        do {
            let myId = authVM.currentUser?.id.uuidString ?? ""
            searchResults = try await supabase.database.from("joueurs")
                .select("id, pseudo, avatar_url")
                .ilike("pseudo", value: "\(searchText)%")
                .neq("id", value: myId)
                .execute().value
        } catch { print(error) }
    }
    
    func sendRequest(to userId: UUID) async {
        guard let myId = authVM.currentUser?.id else { return }
        do {
            // 1. Créer Amitié
            struct AmiIn: Encodable { let id_demandeur: String; let id_receveur: String; let statut: String }
            try await supabase.database.from("amis").insert(AmiIn(id_demandeur: myId.uuidString, id_receveur: userId.uuidString, statut: "attente")).execute()
            
            // 2. Récupérer Pseudo
            struct PseudoOnly: Decodable { let pseudo: String }
            let p: PseudoOnly = try await supabase.database.from("joueurs").select("pseudo").eq("id", value: myId.uuidString).single().execute().value
            
            // 3. Notif
            struct NotifIn: Encodable { let user_id: UUID; let type: String; let title: String; let message: String; let related_id: UUID }
            try await supabase.database.from("notifications").insert(NotifIn(user_id: userId, type: "friend_request", title: "Demande d'ami", message: "\(p.pseudo) t'ajoute.", related_id: myId)).execute()
            
            sentIDs.insert(userId)
            infoMessage = "Demande envoyée !"
        } catch {
            print("Erreur: \(error)")
            infoMessage = "Erreur (voir console)"
        }
    }
}
