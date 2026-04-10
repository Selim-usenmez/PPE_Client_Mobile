//
//  AuthViewModel.swift
//  NexusSport (GSB Vitality)
//

import Foundation
import Supabase
import Combine
import UIKit

// ⚠️ J'ai supprimé les structures AuthProfileUpdate et AuthProfileImageUpdate ici
// car elles sont maintenant dans Models.swift.

@MainActor
class AuthViewModel: ObservableObject {
    @Published var currentUser: User?
    @Published var isLoading = false
    @Published var errorMessage: String?

    // --- SESSION ---
    func checkSession() async {
        do {
            let session = try await supabase.auth.session
            self.currentUser = session.user
        } catch {
            self.currentUser = nil
        }
    }

    // --- LOGIN ---
    func logIn(email: String, passe: String) async {
        isLoading = true
        errorMessage = nil
        do {
            let response = try await supabase.auth.signIn(email: email, password: passe)
            self.currentUser = response.user
            
            // Enregistrer le token push en attente
            AppDelegate.registerPendingToken()
        } catch {
            self.errorMessage = "Email ou mot de passe incorrect."
            print("Erreur connexion : \(error)")
        }
        isLoading = false
    }

    // --- SIGNUP ---
    func signUp(email: String, passe: String, pseudo: String, niveau: String) async {
        isLoading = true
        errorMessage = nil
        
        do {
            // On envoie le pseudo dans les métadonnées pour le Trigger SQL
            let metadata: [String: AnyJSON] = ["pseudo": .string(pseudo)]
            
            let authResponse = try await supabase.auth.signUp(
                email: email,
                password: passe,
                data: metadata
            )
            
            if let session = authResponse.session {
                self.currentUser = session.user
                
                // Petite pause pour laisser le temps au Trigger SQL de créer le profil
                try await Task.sleep(nanoseconds: 500_000_000)
                
                // On met à jour le niveau (que le Trigger ne connait pas)
                await updateProfile(id: session.user.id, pseudo: pseudo, niveau: niveau)
                
                // Enregistrer le token push en attente
                AppDelegate.registerPendingToken()
                
            } else {
                print("Vérification email requise.")
            }
            
        } catch {
            self.errorMessage = "Erreur inscription : \(error.localizedDescription)"
            print("❌ Erreur SignUp: \(error)")
        }
        
        isLoading = false
    }
    
    // --- UPDATE PROFILE ---
    func updateProfile(id: UUID, pseudo: String, niveau: String) async {
        do {
            // Utilise la structure définie dans Models.swift
            let updateData = AuthProfileUpdate(pseudo: pseudo, niveau: niveau)
            
            try await supabase
                .from("joueurs")
                .update(updateData)
                .eq("id", value: id.uuidString)
                .execute()
            
            print("✅ Profil mis à jour : \(pseudo) - \(niveau)")
        } catch {
            self.errorMessage = "Impossible de mettre à jour le profil."
            print("❌ Erreur update: \(error)")
        }
    }

    // --- UPLOAD IMAGE ---
    func uploadProfileImage(image: UIImage) async {
        guard let userId = currentUser?.id else { return }
        
        guard let imageData = image.jpegData(compressionQuality: 0.5) else { return }
        
        // Timestamp pour éviter le cache
        let timestamp = Int(Date().timeIntervalSince1970)
        let fileName = "\(userId.uuidString)_\(timestamp).jpg"
        
        do {
            // 1. Upload
            try await supabase.storage
                .from("avatars")
                .upload(
                    fileName,
                    data: imageData,
                    options: FileOptions(contentType: "image/jpeg", upsert: true)
                )
            
            // 2. Get URL
            let publicURL = try supabase.storage
                .from("avatars")
                .getPublicURL(path: fileName)
            
            let urlString = publicURL.absoluteString
            
            // 3. Update Database (Utilise la structure de Models.swift)
            let imageUpdate = AuthProfileImageUpdate(avatar_url: urlString)
            
            try await supabase
                .from("joueurs")
                .update(imageUpdate)
                .eq("id", value: userId.uuidString)
                .execute()
            
            print("✅ Image uploadée : \(urlString)")
            
            await checkSession()
            
        } catch {
            print("🚨 Erreur upload image : \(error)")
            self.errorMessage = "Erreur lors de l'envoi de la photo."
        }
    }
    
    // --- SIGN OUT SÉCURISÉ ---
    func signOut() async {
        do {
            // 1. Suppression du token de notification
            if let userId = currentUser?.id {
                _ = try? await supabase
                    .from("user_tokens")
                    .delete()
                    .eq("user_id", value: userId.uuidString)
                    .execute()
            }

            // 2. Déconnexion Supabase
            try await supabase.auth.signOut()
            
            // 3. Mise à jour locale
            await MainActor.run {
                self.currentUser = nil
            }
            
        } catch {
            print("Erreur déconnexion : \(error)")
        }
    }
    
    // --- DELETE ACCOUNT ---
    func deleteAccount() async {
        isLoading = true
        do {
            // 1. Appel serveur
            try await supabase.rpc("delete_user").execute()
            print("✅ Compte supprimé côté serveur.")

            // 2. Nettoyage local
            try? await supabase.auth.signOut()
            
            await MainActor.run {
                self.currentUser = nil
            }
            
        } catch {
            print("🚨 Erreur suppression : \(error)")
            self.errorMessage = "Erreur lors de la suppression."
        }
        isLoading = false
    }
}
