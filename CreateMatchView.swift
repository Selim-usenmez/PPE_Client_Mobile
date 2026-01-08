import SwiftUI
import Supabase
import MapKit

struct CreateMatchView: View {
    let sport: Sport
    var matchToEdit: Match? = nil
    @Environment(\.dismiss) var dismiss
    @StateObject private var addressVM = AddressViewModel()
    
    @State private var lieu = ""
    @State private var date = Date()
    @State private var nbParticipants = 10
    @State private var isSending = false
    @State private var showSuggestions = false

    var body: some View {
        NavigationView {
            ZStack {
                // Fond avec gradient subtil
                LinearGradient(
                    colors: [Color.nexusLight, Color.nexusLight.opacity(0.95)],
                    startPoint: .top,
                    endPoint: .bottom
                )
                .edgesIgnoringSafeArea(.all)
                
                ScrollView(showsIndicators: false) {
                    VStack(spacing: 20) {
                        
                        // En-tête visuel
                        HeaderSection(sportName: sport.nom_sport, isEdit: matchToEdit != nil)
                            .padding(.horizontal)
                            .padding(.top, 8)
                        
                        // CARTE 1 : LIEU
                        VStack(alignment: .leading, spacing: 16) {
                            SectionHeader(
                                icon: "location.fill",
                                title: "Lieu de rencontre",
                                subtitle: "Où se déroule le match ?"
                            )
                            
                            VStack(spacing: 12) {
                                CustomTextField(
                                    icon: "sportscourt.fill",
                                    placeholder: "Nom du lieu (ex: City Stade)",
                                    text: $lieu
                                )
                                
                                CustomTextField(
                                    icon: "mappin.circle.fill",
                                    placeholder: "Adresse complète",
                                    text: $addressVM.query,
                                    onEditingChanged: { editing in
                                        withAnimation(.easeInOut(duration: 0.2)) {
                                            showSuggestions = editing
                                        }
                                    }
                                )
                            }
                            
                            // Suggestions d'adresses
                            if showSuggestions && !addressVM.suggestions.isEmpty {
                                AddressSuggestionsView(
                                    suggestions: addressVM.suggestions,
                                    onSelect: { suggestion in
                                        addressVM.query = suggestion.title + " " + suggestion.subtitle
                                        withAnimation {
                                            showSuggestions = false
                                        }
                                        UIApplication.shared.sendAction(#selector(UIResponder.resignFirstResponder), to: nil, from: nil, for: nil)
                                    }
                                )
                                .transition(.opacity.combined(with: .scale(scale: 0.95)))
                            }
                        }
                        .nexusCard()
                        .padding(.horizontal)
                        
                        // CARTE 2 : DATE & HEURE
                        VStack(alignment: .leading, spacing: 16) {
                            SectionHeader(
                                icon: "calendar.badge.clock",
                                title: "Date et heure",
                                subtitle: "Quand commence le match ?"
                            )
                            
                            DatePicker(
                                "",
                                selection: $date,
                                in: Date()...,
                                displayedComponents: [.date, .hourAndMinute]
                            )
                            .datePickerStyle(.graphical)
                            .accentColor(.nexusBlue)
                            .labelsHidden()
                        }
                        .nexusCard()
                        .padding(.horizontal)
                        
                        // CARTE 3 : CAPACITÉ
                        VStack(alignment: .leading, spacing: 16) {
                            SectionHeader(
                                icon: "person.3.fill",
                                title: "Capacité",
                                subtitle: "Nombre de joueurs maximum"
                            )
                            
                            VStack(spacing: 16) {
                                // Slider visuel
                                VStack(spacing: 12) {
                                    HStack {
                                        Text("Joueurs maximum")
                                            .font(.system(size: 15))
                                            .foregroundColor(.gray)
                                        Spacer()
                                        Text("\(nbParticipants)")
                                            .font(.system(size: 24, weight: .bold))
                                            .foregroundColor(.nexusBlue)
                                            .frame(minWidth: 50)
                                            .padding(.horizontal, 12)
                                            .padding(.vertical, 6)
                                            .background(Color.nexusBlue.opacity(0.1))
                                            .clipShape(RoundedRectangle(cornerRadius: 12))
                                    }
                                    
                                    // Slider personnalisé
                                    Slider(
                                        value: Binding(
                                            get: { Double(nbParticipants) },
                                            set: { nbParticipants = Int($0) }
                                        ),
                                        in: 2...30,
                                        step: 1
                                    )
                                    .accentColor(.nexusBlue)
                                    
                                    HStack {
                                        Text("2")
                                            .font(.caption)
                                            .foregroundColor(.gray)
                                        Spacer()
                                        Text("30")
                                            .font(.caption)
                                            .foregroundColor(.gray)
                                    }
                                }
                                .padding()
                                .background(Color.gray.opacity(0.05))
                                .clipShape(RoundedRectangle(cornerRadius: 12))
                                
                                // Suggestions rapides
                                HStack(spacing: 10) {
                                    ForEach([6, 10, 14, 22], id: \.self) { value in
                                        QuickSelectButton(
                                            value: value,
                                            isSelected: nbParticipants == value,
                                            action: { nbParticipants = value }
                                        )
                                    }
                                }
                            }
                        }
                        .nexusCard()
                        .padding(.horizontal)
                        
                        // BOUTON D'ACTION
                        Button(action: saveOrUpdateMatch) {
                            HStack(spacing: 12) {
                                if isSending {
                                    ProgressView()
                                        .tint(.white)
                                } else {
                                    Image(systemName: matchToEdit != nil ? "checkmark.circle.fill" : "plus.circle.fill")
                                        .font(.system(size: 20))
                                    Text(matchToEdit != nil ? "Mettre à jour le match" : "Créer le match")
                                        .font(.system(size: 17, weight: .semibold))
                                }
                            }
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 16)
                            .background(
                                LinearGradient(
                                    colors: lieu.isEmpty || addressVM.query.isEmpty || isSending
                                        ? [Color.gray.opacity(0.3), Color.gray.opacity(0.3)]
                                        : [Color.nexusBlue, Color.nexusBlue.opacity(0.8)],
                                    startPoint: .leading,
                                    endPoint: .trailing
                                )
                            )
                            .foregroundColor(.white)
                            .clipShape(RoundedRectangle(cornerRadius: 16))
                            .shadow(
                                color: lieu.isEmpty || addressVM.query.isEmpty || isSending
                                    ? .clear
                                    : .nexusBlue.opacity(0.3),
                                radius: 12,
                                x: 0,
                                y: 6
                            )
                        }
                        .disabled(lieu.isEmpty || addressVM.query.isEmpty || isSending)
                        .padding(.horizontal)
                        .padding(.top, 8)
                        .padding(.bottom, 24)
                    }
                }
            }
            .navigationTitle(matchToEdit != nil ? "Modifier le match" : "Organiser un match")
            .navigationBarTitleDisplayMode(.inline)
            .onAppear {
                if let m = matchToEdit {
                    lieu = m.lieu_nom
                    addressVM.query = m.adresse
                    date = m.date_heure
                    nbParticipants = m.max_participants
                }
            }
        }
    }
    
    func saveOrUpdateMatch() {
        isSending = true
        Task {
            do {
                let user = try await supabase.auth.session.user
                let dStr = ISO8601DateFormatter().string(from: date)
                
                if let m = matchToEdit {
                    let up = UpdateMatchParams(id_sport: sport.id, lieu_nom: lieu, adresse: addressVM.query, date_heure: dStr, max_participants: nbParticipants)
                    try await supabase.database.from("matchs").update(up).eq("id", value: m.id).execute()
                } else {
                    let cr = CreateMatchParams(id_sport: sport.id, lieu_nom: lieu, adresse: addressVM.query, date_heure: dStr, max_participants: nbParticipants, id_organisateur: user.id.uuidString, statut: "ouvert")
                    let newM: Match = try await supabase.database.from("matchs").insert(cr).select().single().execute().value
                    let ins = InscriptionParams(id_match: newM.id.uuidString, id_joueur: user.id.uuidString, statut: "titulaire")
                    try await supabase.database.from("inscriptions").insert(ins).execute()
                }
                dismiss()
            } catch {
                print(error)
            }
            isSending = false
        }
    }
}

// COMPOSANT EN-TÊTE
struct HeaderSection: View {
    let sportName: String
    let isEdit: Bool
    
    var body: some View {
        HStack(spacing: 16) {
            ZStack {
                Circle()
                    .fill(
                        LinearGradient(
                            colors: [Color.nexusBlue.opacity(0.2), Color.nexusBlue.opacity(0.1)],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        )
                    )
                    .frame(width: 60, height: 60)
                
                Image(systemName: isEdit ? "pencil.circle.fill" : "plus.circle.fill")
                    .font(.system(size: 28))
                    .foregroundColor(.nexusBlue)
            }
            
            VStack(alignment: .leading, spacing: 4) {
                Text(isEdit ? "Modification" : "Nouveau match")
                    .font(.system(size: 14, weight: .medium))
                    .foregroundColor(.gray)
                Text(sportName)
                    .font(.system(size: 22, weight: .bold))
                    .foregroundColor(.nexusDark)
            }
            Spacer()
        }
        .padding()
        .background(Color.white)
        .clipShape(RoundedRectangle(cornerRadius: 16))
        .shadow(color: .black.opacity(0.04), radius: 8, x: 0, y: 2)
    }
}

// COMPOSANT EN-TÊTE DE SECTION
struct SectionHeader: View {
    let icon: String
    let title: String
    let subtitle: String
    
    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: icon)
                .font(.system(size: 22))
                .foregroundColor(.nexusBlue)
                .frame(width: 40, height: 40)
                .background(Color.nexusBlue.opacity(0.1))
                .clipShape(Circle())
            
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(.system(size: 18, weight: .bold))
                    .foregroundColor(.nexusDark)
                Text(subtitle)
                    .font(.system(size: 13))
                    .foregroundColor(.gray)
            }
            Spacer()
        }
    }
}

// COMPOSANT TEXTFIELD PERSONNALISÉ
struct CustomTextField: View {
    let icon: String
    let placeholder: String
    @Binding var text: String
    var onEditingChanged: ((Bool) -> Void)? = nil
    
    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: icon)
                .font(.system(size: 16))
                .foregroundColor(.nexusBlue)
                .frame(width: 24)
            
            if let onEditingChanged = onEditingChanged {
                TextField(placeholder, text: $text, onEditingChanged: onEditingChanged)
                    .font(.system(size: 16))
                    .foregroundColor(.nexusDark)
            } else {
                TextField(placeholder, text: $text)
                    .font(.system(size: 16))
                    .foregroundColor(.nexusDark)
            }
        }
        .padding()
        .background(Color.gray.opacity(0.06))
        .clipShape(RoundedRectangle(cornerRadius: 12))
        .overlay(
            RoundedRectangle(cornerRadius: 12)
                .stroke(Color.nexusBlue.opacity(0.2), lineWidth: 1)
        )
    }
}

// COMPOSANT SUGGESTIONS D'ADRESSES
struct AddressSuggestionsView: View {
    let suggestions: [MKLocalSearchCompletion]
    let onSelect: (MKLocalSearchCompletion) -> Void
    
    var body: some View {
        VStack(spacing: 0) {
            ForEach(suggestions, id: \.self) { suggestion in
                Button(action: { onSelect(suggestion) }) {
                    HStack(spacing: 12) {
                        Image(systemName: "mappin.circle.fill")
                            .font(.system(size: 20))
                            .foregroundColor(.nexusBlue)
                        
                        VStack(alignment: .leading, spacing: 3) {
                            Text(suggestion.title)
                                .font(.system(size: 15, weight: .medium))
                                .foregroundColor(.nexusDark)
                            Text(suggestion.subtitle)
                                .font(.system(size: 13))
                                .foregroundColor(.gray)
                        }
                        Spacer()
                        
                        Image(systemName: "arrow.up.left")
                            .font(.system(size: 12))
                            .foregroundColor(.gray.opacity(0.5))
                    }
                    .padding()
                }
                
                if suggestion != suggestions.last {
                    Divider()
                        .padding(.leading, 52)
                }
            }
        }
        .background(Color.white)
        .clipShape(RoundedRectangle(cornerRadius: 12))
        .shadow(color: .black.opacity(0.08), radius: 12, x: 0, y: 4)
    }
}

// COMPOSANT BOUTON SÉLECTION RAPIDE
struct QuickSelectButton: View {
    let value: Int
    let isSelected: Bool
    let action: () -> Void
    
    var body: some View {
        Button(action: action) {
            Text("\(value)")
                .font(.system(size: 15, weight: .semibold))
                .foregroundColor(isSelected ? .white : .nexusBlue)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 10)
                .background(
                    isSelected
                        ? LinearGradient(
                            colors: [Color.nexusBlue, Color.nexusBlue.opacity(0.8)],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        )
                        : LinearGradient(
                            colors: [Color.nexusBlue.opacity(0.1), Color.nexusBlue.opacity(0.1)],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        )
                )
                .clipShape(RoundedRectangle(cornerRadius: 10))
                .overlay(
                    RoundedRectangle(cornerRadius: 10)
                        .stroke(Color.nexusBlue.opacity(isSelected ? 0 : 0.3), lineWidth: 1)
                )
        }
    }
}
