import Foundation

struct Match: Identifiable, Decodable {
    var id: UUID
    var created_at: Date
    var id_organisateur: UUID? // <--- CORRECTION : Optionnel (?) car peut être null
    var id_sport: Int?         // <--- CORRECTION : Optionnel (?) par sécurité
    var date_heure: Date
    var lieu_nom: String
    var adresse: String
    var max_participants: Int
    var statut: String
    
    // Propriété optionnelle
    var participants_count: Int?

    var dateFormatee: String {
        let formatter = DateFormatter()
        formatter.dateStyle = .medium
        formatter.timeStyle = .short
        formatter.locale = Locale(identifier: "fr_FR")
        return formatter.string(from: date_heure)
    }
}
