//
//  ErrorHandler.swift
//  NexusSport
//
//  Gestion centralisée des erreurs de l'application
//

import Foundation

/// Types d'erreurs spécifiques à l'application
enum AppError: LocalizedError {
    case networkError
    case authenticationFailed
    case invalidData
    case matchCreationFailed
    case notFound
    case unauthorized
    case serverError
    case custom(String)
    
    /// Message d'erreur affiché à l'utilisateur
    var errorDescription: String? {
        switch self {
        case .networkError:
            return "Impossible de se connecter au serveur. Vérifiez votre connexion internet."
            
        case .authenticationFailed:
            return "Email ou mot de passe incorrect."
            
        case .invalidData:
            return "Les données saisies sont invalides. Vérifiez les informations et réessayez."
            
        case .matchCreationFailed:
            return "Impossible de créer le match. Réessayez plus tard."
            
        case .notFound:
            return "L'élément recherché est introuvable."
            
        case .unauthorized:
            return "Vous n'avez pas les droits pour effectuer cette action."
            
        case .serverError:
            return "Une erreur serveur est survenue. Veuillez réessayer dans quelques instants."
            
        case .custom(let message):
            return message
        }
    }
}

/// Classe utilitaire pour gérer les erreurs
class ErrorHandler {
    
    /// Convertit une erreur technique en erreur utilisateur compréhensible
    /// - Parameter error: L'erreur à traiter
    /// - Returns: Une AppError avec un message adapté
    static func handle(_ error: Error) -> AppError {
        
        // Détection d'erreurs réseau
        if let urlError = error as? URLError {
            switch urlError.code {
            case .notConnectedToInternet, .networkConnectionLost:
                return .networkError
            case .timedOut:
                return .custom("La connexion a expiré. Réessayez.")
            case .cannotConnectToHost:
                return .serverError
            default:
                return .custom("Erreur réseau : \(urlError.localizedDescription)")
            }
        }
        
        // Détection d'erreurs de décodage
        if error is DecodingError {
            return .invalidData
        }
        
        // Par défaut, on retourne le message d'erreur brut
        return .custom(error.localizedDescription)
    }
    
    /// Log une erreur dans la console (utile pour le debug)
    /// - Parameters:
    ///   - error: L'erreur à logger
    ///   - context: Contexte de l'erreur (ex: "Création de match")
    static func log(_ error: Error, context: String) {
        print("🚨 [\(context)] Erreur : \(error.localizedDescription)")
        
        // En mode debug, on peut afficher plus d'infos
        #if DEBUG
        print("   Type: \(type(of: error))")
        print("   Détails: \(error)")
        #endif
    }
}
