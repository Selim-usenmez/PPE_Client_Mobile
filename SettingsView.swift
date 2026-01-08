//
//  SettingsView.swift
//  NexusSport
//

import SwiftUI
import Supabase
import PhotosUI

struct SettingsView: View {
    @ObservedObject var authVM: AuthViewModel
    @Environment(\.dismiss) var dismiss
    
    // États pour le formulaire
    @State private var pseudo: String = ""
    @State private var niveau: String = "Débutant"
    @State private var isLoading = false
    
    // Gestion Photo
    @State private var selectedItem: PhotosPickerItem? = nil
    @State private var selectedImage: UIImage? = nil
    
    // --- NOUVEAU : États pour les pop-ups de confirmation ---
    @State private var showSignOutAlert = false
    @State private var showDeleteAlert = false
    
    let niveaux = ["Débutant", "Intermédiaire", "Confirmé", "Pro"]
    
    var body: some View {
        NavigationView {
            Form {
                // --- SECTION 1 : MODIFIER LE PROFIL ---
                Section(header: Text("Mon Profil Public")) {
                    
                    // Photo
                    HStack {
                        Spacer()
                        VStack {
                            if let img = selectedImage {
                                Image(uiImage: img)
                                    .resizable().scaledToFill()
                                    .frame(width: 80, height: 80).clipShape(Circle())
                            } else {
                                Image(systemName: "person.crop.circle.badge.plus")
                                    .resizable().scaledToFit()
                                    .frame(width: 80, height: 80).foregroundColor(.blue)
                            }
                            
                            PhotosPicker(selection: $selectedItem, matching: .images) {
                                Text("Changer la photo").font(.caption).bold()
                            }
                        }
                        Spacer()
                    }
                    .padding(.vertical)
                    
                    TextField("Pseudo", text: $pseudo)
                    
                    Picker("Niveau", selection: $niveau) {
                        ForEach(niveaux, id: \.self) { Text($0) }
                    }
                }
                
                // --- SECTION 2 : SAUVEGARDER ---
                Section {
                    Button(action: saveChanges) {
                        if isLoading {
                            ProgressView()
                        } else {
                            Text("Enregistrer les modifications")
                                .frame(maxWidth: .infinity, alignment: .center)
                                .foregroundColor(.blue)
                        }
                    }
                }
                
                // --- SECTION 3 : ZONE DE DANGER (COMPTE) ---
                Section(header: Text("Compte")) {
                    
                    // BOUTON DÉCONNEXION (Déclenche l'alerte)
                    Button("Se déconnecter", role: .destructive) {
                        showSignOutAlert = true
                    }
                    // Alerte de confirmation pour la déconnexion
                    .alert("Déconnexion", isPresented: $showSignOutAlert) {
                        Button("Annuler", role: .cancel) { }
                        Button("Oui, me déconnecter", role: .destructive) {
                            Task {
                                await authVM.signOut()
                                dismiss()
                            }
                        }
                    } message: {
                        Text("Voulez-vous vraiment quitter l'application ?")
                    }
                    
                    // BOUTON SUPPRESSION (Déclenche l'alerte)
                    Button("Supprimer mon compte", role: .destructive) {
                        showDeleteAlert = true
                    }
                    // Alerte de confirmation pour la suppression
                    .alert("Supprimer le compte", isPresented: $showDeleteAlert) {
                        Button("Annuler", role: .cancel) { }
                        Button("Oui, supprimer définitivement", role: .destructive) {
                            Task {
                                await authVM.deleteAccount()
                                dismiss()
                            }
                        }
                    } message: {
                        Text("Attention : Cette action est irréversible. Toutes vos données (matchs, amis, points) seront effacées.")
                    }
                }
            }
            .navigationTitle("Réglages")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button("Fermer") { dismiss() }
                }
            }
            .onAppear {
                Task { await loadCurrentUser() }
            }
            .onChange(of: selectedItem) { newItem in
                Task {
                    if let data = try? await newItem?.loadTransferable(type: Data.self),
                       let uiImage = UIImage(data: data) {
                        self.selectedImage = uiImage
                    }
                }
            }
        }
    }
    
    // --- LOGIQUE ---
    
    func loadCurrentUser() async {
        guard let id = authVM.currentUser?.id else { return }
        do {
            let user: UserProfile = try await supabase.database.from("joueurs")
                .select().eq("id", value: id).single().execute().value
            
            await MainActor.run {
                self.pseudo = user.pseudo ?? ""
                self.niveau = user.niveau ?? "Débutant"
            }
        } catch { print(error) }
    }
    
    func saveChanges() {
        Task {
            isLoading = true
            guard let id = authVM.currentUser?.id else { return }
            
            if let img = selectedImage {
                await authVM.uploadProfileImage(image: img)
            }
            
            await authVM.updateProfile(id: id, pseudo: pseudo, niveau: niveau)
            isLoading = false
            dismiss()
        }
    }
}
