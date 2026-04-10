//
//  Constants.swift
//  NexusSport
//
//  Fichier de constantes pour éviter les valeurs "magiques" dans le code
//

import Foundation

enum Constants {
    
    // MARK: - Sport IDs
    
    /// Identifiants des différents sports
    enum SportID {
        static let football = 1
        static let basketball = 2
        static let tennis = 3
        static let running = 4
        static let flechettes = 5
        static let personnalise = 99
    }
    
    // MARK: - Match
    
    /// Types de visibilité des matchs
    enum MatchVisibility {
        static let publicMatch = "public"
        static let privateMatch = "prive"
    }
    
    /// Statuts possibles d'un match
    enum MatchStatus {
        static let ouvert = "ouvert"
        static let enCours = "en_cours"
        static let ferme = "ferme"
        static let termine = "termine"
        static let annule = "annule"
    }
    
    // MARK: - Participants
    
    /// Statuts des participants à un match
    enum ParticipantStatus {
        static let titulaire = "titulaire"
        static let remplacant = "remplacant"
        static let attente = "attente"
    }
    
    // MARK: - Notifications
    
    /// Types de notifications
    enum NotificationType {
        static let eventInvite = "event_invite"
        static let matchReminder = "match_reminder"
        static let friendRequest = "friend_request"
        static let friendAccepted = "friend_accepted"
        static let matchUpdate = "match_update"
        static let matchCancelled = "match_cancelled"
        static let matchFinished = "match_finished"
        static let playerJoined = "player_joined"
        static let playerLeft = "player_left"
        static let chat = "chat"
        static let privateMessage = "private_message"
    }
    
    // MARK: - Social
    
    /// Statuts des relations d'amitié
    enum FriendshipStatus {
        static let pending = "en_attente"
        static let accepted = "valide"
        static let refused = "refuse"
    }
    
    // MARK: - UI
    
    /// Constantes pour l'interface utilisateur
    enum UI {
        static let defaultCardRadius: CGFloat = 16
        static let defaultPadding: CGFloat = 16
        static let defaultAnimationDuration: Double = 0.3
        static let maxAvatarSize: CGFloat = 100
    }
}
