import Foundation

// --- USER & SOCIAL ---
struct UserProfile: Decodable {
    var id: UUID; var pseudo: String?; var email: String?; var niveau: String?; var points_total: Int?; var avatar_url: String?
}

struct FriendRelation: Decodable, Identifiable {
    var id: UUID; var id_demandeur: UUID; var id_receveur: UUID; var statut: String
}

struct FriendDetail: Identifiable, Decodable {
    var id: UUID; var pseudo: String; var niveau: String?; var avatar_url: String?
}

struct UserSearch: Decodable, Identifiable {
    var id: UUID; var pseudo: String; var niveau: String?; var avatar_url: String?
}

struct NotificationItem: Decodable, Identifiable {
    var id: UUID; var titre: String; var message: String; var lu: Bool; var created_at: Date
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
    
    var score_a: Int?
    var score_b: Int?
    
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

// --- DTOs (Structures d'envoi) ---
struct ProfileInsert: Encodable { let id: String; let pseudo: String; let email: String; let niveau: String; let points_total: Int; let points_classement: Int }
struct ProfileUpdate: Encodable { let pseudo: String; let niveau: String }
struct ProfileImageUpdate: Encodable { let avatar_url: String }
struct InscriptionParams: Encodable { let id_match: String; let id_joueur: String; let statut: String }
struct CreateMatchParams: Encodable { let id_sport: Int; let lieu_nom: String; let adresse: String; let date_heure: String; let max_participants: Int; let id_organisateur: String; let statut: String }
struct UpdateMatchParams: Encodable { let id_sport: Int; let lieu_nom: String; let adresse: String; let date_heure: String; let max_participants: Int }

// AJOUTS ESSENTIELS POUR LA FIN DE MATCH :
struct PointsUpdate: Encodable { let points_total: Int }
struct MatchResultUpdate: Encodable { let score_a: Int; let score_b: Int; let statut: String }
