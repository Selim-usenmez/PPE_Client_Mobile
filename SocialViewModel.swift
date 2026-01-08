//
//  SocialViewModel.swift
//  NexusSport
//

import SwiftUI
import Supabase
import Combine

// Modèle pour un ami (utilisé par la liste d'amis)
struct FriendUser: Identifiable, Decodable {
    let id: UUID
    let pseudo: String
    let avatar_url: String?
    let niveau: String?
}

// C'est ici la CLASSE (ObservableObject) que ProfileView attend
class SocialViewModel: ObservableObject {
    @Published var myFriends: [FriendUser] = []
    @Published var isLoading = false
    
    // Fonction pour charger les amis confirmés
    func fetchFriends() async {
        guard let myId = supabase.auth.currentUser?.id else { return }
        
        await MainActor.run { isLoading = true }
        
        do {
            // 1. Trouver les relations "valide" où je suis soit demandeur, soit receveur
            struct Relation: Decodable {
                let id_demandeur: UUID
                let id_receveur: UUID
            }
            
            let relations: [Relation] = try await supabase.database.from("amis")
                .select("id_demandeur, id_receveur")
                .eq("statut", value: "valide")
                .or("id_demandeur.eq.\(myId),id_receveur.eq.\(myId)")
                .execute()
                .value
            
            // 2. Récupérer l'ID de l'ami (celui qui n'est pas moi)
            let friendIDs = relations.map { relation in
                relation.id_demandeur == myId ? relation.id_receveur : relation.id_demandeur
            }
            
            if friendIDs.isEmpty {
                await MainActor.run { self.myFriends = []; self.isLoading = false }
                return
            }
            
            // 3. Récupérer les infos complètes des amis
            let idsString = friendIDs.map { $0.uuidString }
            let friends: [FriendUser] = try await supabase.database.from("joueurs")
                .select("id, pseudo, avatar_url, niveau")
                .in("id", values: idsString)
                .execute()
                .value
            
            await MainActor.run {
                self.myFriends = friends
                self.isLoading = false
            }
            
        } catch {
            print("Erreur chargement amis: \(error)")
            await MainActor.run { isLoading = false }
        }
    }
}
