//
//  AddressViewModel.swift
//  NexusSport
//
//  Created by Usenmez Selim on 05/01/2026.
//

import SwiftUI
import MapKit
import Combine

class AddressViewModel: NSObject, ObservableObject, MKLocalSearchCompleterDelegate {
    @Published var query: String = "" // Ce que l'utilisateur tape
    @Published var suggestions: [MKLocalSearchCompletion] = [] // Les résultats d'Apple
    
    private let completer = MKLocalSearchCompleter()
    private var cancellable: AnyCancellable?
    
    override init() {
        super.init()
        completer.delegate = self
        completer.resultTypes = .address // On ne veut que des adresses, pas des points d'intérêt
        
        // On écoute ce que tape l'utilisateur et on l'envoie au completer
        cancellable = $query
            .debounce(for: .milliseconds(300), scheduler: RunLoop.main) // Petite pause pour pas surcharger
            .sink { text in
                if text.isEmpty {
                    self.suggestions = []
                } else {
                    self.completer.queryFragment = text
                }
            }
    }
    
    // Fonction appelée automatiquement par Apple quand il a trouvé des résultats
    func completerDidUpdateResults(_ completer: MKLocalSearchCompleter) {
        self.suggestions = completer.results
    }
    
    // Si erreur (pas de réseau etc)
    func completer(_ completer: MKLocalSearchCompleter, didFailWithError error: Error) {
        print("Erreur recherche adresse: \(error.localizedDescription)")
    }
}
