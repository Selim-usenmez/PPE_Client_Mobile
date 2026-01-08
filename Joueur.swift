//
//  Joueur.swift
//  NexusSport
//
//  Created by Usenmez Selim on 05/01/2026.
//

import Foundation

struct Joueur: Identifiable, Codable {
    // Identifiable utilise 'id' par défaut, mais on lie 'id_joueur' de la BDD
    var id: UUID { id_joueur }
    
    let id_joueur: UUID
    let pseudo: String
    let email: String
    
    // Champs ajoutés pour le cahier des charges
    let niveau_global: String?
    let points_classement: Int?
}
