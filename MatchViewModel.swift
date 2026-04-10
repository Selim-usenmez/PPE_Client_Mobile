//
//  MatchViewModel.swift
//  NexusSport (GSB Vitality)
//

import SwiftUI
import Supabase
import Combine

/// ViewModel qui gère toute la logique de création/modification de matchs
@MainActor
class MatchViewModel: ObservableObject {
    
    // MARK: - Published Properties (États observables)
    
    @Published var lieu = ""
    @Published var date = Date()
    @Published var nbParticipants = 10
    
    // Champs personnalisés
    @Published var customTitle = ""
    @Published var customDescription = ""
    @Published var selectedIcon = "star.fill"
    
    // Invitations
    @Published var selectedFriendIDs: Set<UUID> = []
    
    // États UI
    @Published var isSending = false
    @Published var errorMessage: String?
    @Published var showErrorAlert = false
    
    // Configuration sport
    @Published var sportConfig: [String: String]? = nil
    
    // Arbitre
    @Published var avecArbitre = false
    @Published var arbitreID: UUID? = nil
    
    // MARK: - Properties
    
    let sport: Sport
    var matchToEdit: Match?
    
    /// Liste d'icônes disponibles pour le mode personnalisé
    let icons = [
        "star.fill", "figure.hiking", "bicycle", "carrot.fill",
        "cup.and.saucer.fill", "briefcase.fill", "party.popper.fill", "gamecontroller.fill"
    ]
    
    // MARK: - Computed Properties
    
    /// Indique si on est en mode personnalisé (ID 99)
    var isCustomMode: Bool {
        return sport.id == 99
    }
    
    /// Vérifie si le formulaire est valide
    var isValid: Bool {
        let baseValid = !lieu.isEmpty && !isSending
        
        if isCustomMode {
            return baseValid && !customTitle.isEmpty
        }
        
        return baseValid
    }
    
    // MARK: - Initializer
    
    init(sport: Sport, matchToEdit: Match? = nil) {
        self.sport = sport
        self.matchToEdit = matchToEdit
        self.nbParticipants = sport.defaultCapacity
        
        // Si on modifie un match existant, on charge ses données
        if let match = matchToEdit {
            loadMatchData(match)
        }
    }
    
    // MARK: - Methods
    
    /// Charge les données d'un match existant (pour la modification)
    private func loadMatchData(_ match: Match) {
        lieu = match.lieu_nom
        date = match.date_heure
        nbParticipants = match.max_participants
        
        if let title = match.titre {
            customTitle = title
        }
        
        if let desc = match.description {
            customDescription = desc
        }
        
        if let icon = match.icone {
            selectedIcon = icon
        }
        
        sportConfig = match.sport_config
        avecArbitre = match.avec_arbitre ?? false
        arbitreID = match.arbitre_id
    }
    
    /// Sauvegarde ou met à jour un match
    func save(addressQuery: String, onSuccess: @escaping () -> Void) {
        // Protection contre les double-clics
        guard !isSending else { return }
        
        isSending = true
        
        Task {
            do {
                let user = try await supabase.auth.session.user
                let dateString = ISO8601DateFormatter().string(from: date)
                
                // Détermine les champs optionnels
                let finalTitle = isCustomMode ? customTitle : nil
                let finalDescription = isCustomMode ? customDescription : nil
                let finalIcon = isCustomMode ? selectedIcon : nil
                
                // Détermine la visibilité
                let visibility = isCustomMode ? "prive" : "public"
                
                let hasArbitre = avecArbitre ? true : nil
                let refId = avecArbitre ? arbitreID?.uuidString : nil
                
                var newMatchId: UUID?
                
                if let matchToUpdate = matchToEdit {
                    // ===== MODE MODIFICATION =====
                    newMatchId = try await updateMatch(
                        matchId: matchToUpdate.id,
                        dateString: dateString,
                        addressQuery: addressQuery,
                        title: finalTitle,
                        description: finalDescription,
                        icon: finalIcon,
                        visibility: visibility,
                        config: sportConfig,
                        hasArbitre: hasArbitre,
                        refId: refId
                    )
                } else {
                    // ===== MODE CRÉATION =====
                    newMatchId = try await createMatch(
                        userId: user.id,
                        dateString: dateString,
                        addressQuery: addressQuery,
                        title: finalTitle,
                        description: finalDescription,
                        icon: finalIcon,
                        visibility: visibility,
                        config: sportConfig,
                        hasArbitre: hasArbitre,
                        refId: refId
                    )
                }
                
                // Envoi des invitations si nécessaire
                if let matchId = newMatchId, !selectedFriendIDs.isEmpty {
                    await sendInvitations(matchId: matchId, friendIDs: selectedFriendIDs)
                }
                
                // Succès !
                isSending = false
                onSuccess()
                
            } catch {
                // Gestion d'erreur
                handleError(error)
            }
        }
    }
    
    /// Crée un nouveau match
    private func createMatch(
        userId: UUID,
        dateString: String,
        addressQuery: String,
        title: String?,
        description: String?,
        icon: String?,
        visibility: String,
        config: [String: String]?,
        hasArbitre: Bool?,
        refId: String?
    ) async throws -> UUID {
        let params = CreateMatchParams(
            id_sport: sport.id,
            lieu_nom: lieu,
            adresse: addressQuery,
            date_heure: dateString,
            max_participants: nbParticipants,
            id_organisateur: userId.uuidString,
            statut: "ouvert",
            titre: title,
            description: description,
            icone: icon,
            visibilite: visibility,
            sport_config: config,
            avec_arbitre: hasArbitre,
            arbitre_id: refId
        )
        
        let newMatch: Match = try await supabase
            .from("matchs")
            .insert(params)
            .select()
            .single()
            .execute()
            .value
        
        // Inscription automatique de l'organisateur
        let inscription = InscriptionParams(
            id_match: newMatch.id.uuidString,
            id_joueur: userId.uuidString,
            statut: "titulaire"
        )
        
        try await supabase
            .from("inscriptions")
            .insert(inscription)
            .execute()
        
        return newMatch.id
    }
    
    /// Met à jour un match existant
    private func updateMatch(
        matchId: UUID,
        dateString: String,
        addressQuery: String,
        title: String?,
        description: String?,
        icon: String?,
        visibility: String,
        config: [String: String]?,
        hasArbitre: Bool?,
        refId: String?
    ) async throws -> UUID {
        let params = UpdateMatchParams(
            id_sport: sport.id,
            lieu_nom: lieu,
            adresse: addressQuery,
            date_heure: dateString,
            max_participants: nbParticipants,
            titre: title,
            description: description,
            icone: icon,
            visibilite: visibility,
            sport_config: config,
            avec_arbitre: hasArbitre,
            arbitre_id: refId
        )
        
        try await supabase
            .from("matchs")
            .update(params)
            .eq("id", value: matchId)
            .execute()
        
        return matchId
    }
    
    /// Envoie des invitations à une liste d'amis
    private func sendInvitations(matchId: UUID, friendIDs: Set<UUID>) async {
        // Récupération du pseudo de l'utilisateur connecté
        guard supabase.auth.currentUser != nil else { return }
        
        // Structure pour l'envoi de notification
        struct NotificationInsert: Encodable {
            let user_id: UUID
            let type: String
            let title: String
            let message: String
            let related_id: UUID
        }
        
        // Titre de l'événement pour la notification
        let eventTitle = customTitle.isEmpty ? sport.nom_sport : customTitle
        
        // Envoi de chaque invitation
        for friendId in friendIDs {
            let notification = NotificationInsert(
                user_id: friendId,
                type: "event_invite",
                title: "Invitation",
                message: "Vous êtes invité à : \(eventTitle)",
                related_id: matchId
            )
            
            do {
                try await supabase
                    .from("notifications")
                    .insert(notification)
                    .execute()
            } catch {
                print("⚠️ Erreur envoi invitation pour \(friendId): \(error)")
            }
        }
    }
    
    /// Gère les erreurs
    private func handleError(_ error: Error) {
        print("🚨 Erreur: \(error)")
        errorMessage = error.localizedDescription
        showErrorAlert = true
        isSending = false
    }
}
