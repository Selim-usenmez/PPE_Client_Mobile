import SwiftUI
import Foundation

// --- UTILISATEUR & SOCIAL ---
struct UserProfile: Decodable {
    var id: UUID; var pseudo: String?; var email: String?; var niveau: String?; var points_total: Int?; var avatar_url: String?
}

struct NotificationItem: Decodable, Identifiable {
    var id: UUID; var titre: String; var message: String; var lu: Bool; var created_at: Date
}

struct SocialUser: Identifiable, Decodable {
    let id: UUID; let pseudo: String; let avatar_url: String?; let niveau: String?
}

// --- SPORT & MATCH ---
struct Sport: Identifiable, Decodable {
    var id: Int
    var nom_sport: String
}

struct Match: Identifiable, Decodable {
    var id: UUID; var id_sport: Int; var id_organisateur: UUID?; var lieu_nom: String; var adresse: String
    var date_heure: Date; var max_participants: Int; var statut: String
    var participants_count: Int?
    var score_a: Int?; var score_b: Int?
    
    // Champs personnalisés
    var titre: String?
    var description: String?
    var icone: String?
    
    var visibilite: String? // "public" ou "prive"
    
    // Configuration spécifique au sport (JSONB)
    var sport_config: [String: String]?
    
    // Système d'arbitre
    var avec_arbitre: Bool?
    var arbitre_id: UUID?
    
    var dateFormatee: String {
        let formatter = DateFormatter(); formatter.locale = Locale(identifier: "fr_FR")
        formatter.dateStyle = .medium; formatter.timeStyle = .short
        return formatter.string(from: date_heure)
    }
}

struct Participant: Identifiable, Decodable {
    var id: UUID; var id_joueur: UUID; var pseudo: String; var statut: String; var equipe: Int?
    
    enum CodingKeys: String, CodingKey { case id, statut, id_joueur, joueurs, equipe }
    struct DynamicKey: CodingKey { var stringValue: String; var intValue: Int?; init?(stringValue: String) { self.stringValue = stringValue }; init?(intValue: Int) { return nil } }
    
    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.decode(UUID.self, forKey: .id)
        statut = try c.decode(String.self, forKey: .statut)
        id_joueur = try c.decode(UUID.self, forKey: .id_joueur)
        equipe = try c.decodeIfPresent(Int.self, forKey: .equipe) ?? 0
        let j = try c.nestedContainer(keyedBy: DynamicKey.self, forKey: .joueurs)
        pseudo = try j.decode(String.self, forKey: DynamicKey(stringValue: "pseudo")!)
    }
}

// --- DTOs (Envoi de données) ---
struct CreateMatchParams: Encodable {
    let id_sport: Int; let lieu_nom: String; let adresse: String; let date_heure: String; let max_participants: Int
    let id_organisateur: String; let statut: String
    let titre: String?; let description: String?; let icone: String?
    let visibilite: String?
    let sport_config: [String: String]?
    let avec_arbitre: Bool?
    let arbitre_id: String?
}

struct UpdateMatchParams: Encodable {
    let id_sport: Int; let lieu_nom: String; let adresse: String; let date_heure: String; let max_participants: Int
    let titre: String?; let description: String?; let icone: String?
    let visibilite: String?
    let sport_config: [String: String]?
    let avec_arbitre: Bool?
    let arbitre_id: String?
}

struct MatchResultUpdate: Encodable { let score_a: Int; let score_b: Int; let statut: String }
struct PointsUpdate: Encodable { let points_total: Int }
struct InscriptionParams: Encodable { let id_match: String; let id_joueur: String; let statut: String }

struct AuthProfileUpdate: Encodable { let pseudo: String; let niveau: String }
struct AuthProfileImageUpdate: Encodable { let avatar_url: String }

// --- EXTENSION INTELLIGENTE ---
extension Sport {
    var systemIcon: String {
        switch nom_sport.lowercased() {
        case let s where s.contains("foot"): return "sportscourt.fill"
        case let s where s.contains("tennis"): return "tennis.racket"
        case let s where s.contains("basket"): return "basketball.fill"
        case let s where s.contains("run"): return "figure.run"
        case let s where s.contains("ping"): return "table.furniture.fill"
        case let s where s.contains("fléchette") || s.contains("flechette"): return "target"
        case let s where s.contains("personnalisé"): return "wand.and.stars"
        default: return "figure.cooldown"
        }
    }
    
    var minPlayers: Int {
        let s = nom_sport.lowercased()
        if s.contains("tennis") || s.contains("ping") { return 2 }
        if s.contains("fléchette") || s.contains("flechette") { return 2 }
        return 4
    }
    
    var maxPlayersLimit: Double {
        let s = nom_sport.lowercased()
        if s.contains("tennis") || s.contains("padel") { return 4 }
        if s.contains("foot") { return 22 }
        if s.contains("basket") { return 10 }
        if s.contains("fléchette") || s.contains("flechette") { return 8 }
        if s.contains("run") || s.contains("personnalisé") { return 50 }
        return 20
    }
    
    var capacitySuggestions: [Int] {
        let s = nom_sport.lowercased()
        if s.contains("tennis") { return [2, 4] }
        if s.contains("foot") { return [10, 12, 14, 22] }
        if s.contains("fléchette") || s.contains("flechette") { return [2, 3, 4, 8] }
        return [4, 8, 10, 20]
    }
    
    var defaultCapacity: Int {
        let s = nom_sport.lowercased()
        if s.contains("tennis") { return 2 }
        if s.contains("fléchette") || s.contains("flechette") { return 2 }
        return 10
    }
    
    /// Indique si le sport utilise des équipes (A vs B) ou est individuel
    var isTeamBased: Bool {
        let s = nom_sport.lowercased()
        if s.contains("fléchette") || s.contains("flechette") { return false }
        if s.contains("run") { return false }
        return true
    }
}

