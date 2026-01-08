import Foundation
import Supabase
import Combine
import UIKit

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
            // 1. Auth
            let authResponse = try await supabase.auth.signUp(email: email, password: passe)
            
            // 2. Profile Creation
            let newProfile = ProfileInsert(
                id: authResponse.user.id.uuidString,
                pseudo: pseudo,
                email: email,
                niveau: niveau,
                points_total: 0,
                points_classement: 0
            )
            
            try await supabase.database.from("joueurs").insert(newProfile).execute()
            self.currentUser = authResponse.user
            
        } catch {
            self.errorMessage = "Erreur inscription : \(error.localizedDescription)"
        }
        isLoading = false
    }
    
    // --- UPDATE PROFILE ---
    func updateProfile(id: UUID, pseudo: String, niveau: String) async {
        isLoading = true
        do {
            let updateData = ProfileUpdate(pseudo: pseudo, niveau: niveau)
            
            try await supabase.database
                .from("joueurs")
                .update(updateData)
                .eq("id", value: id.uuidString)
                .execute()
        } catch {
            self.errorMessage = "Impossible de mettre à jour le profil."
            print("Erreur update: \(error)")
        }
        isLoading = false
    }

    // --- UPLOAD IMAGE (CORRIGÉ) ---
        func uploadProfileImage(image: UIImage) async {
            guard let userId = currentUser?.id else { return }
            
            // Compression
            guard let imageData = image.jpegData(compressionQuality: 0.5) else { return }
            
            // ASTUCE ICI : On ajoute un timestamp (l'heure actuelle) pour que le nom soit unique
            // Cela force l'iPhone à recharger l'image au lieu de montrer la vieille version en cache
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
                    .getPublicURL(path: fileName) // <--- Essaie avec URL majuscule
                
                let urlString = publicURL.absoluteString
                
                // 3. Update Database
                let imageUpdate = ProfileImageUpdate(avatar_url: urlString)
                
                try await supabase.database
                    .from("joueurs")
                    .update(imageUpdate)
                    .eq("id", value: userId.uuidString)
                    .execute()
                
                print("✅ Image uploadée et profil mis à jour : \(urlString)")
                
                // 4. Petit bonus : On met à jour l'utilisateur localement pour voir l'effet direct
                await checkSession()
                
            } catch {
                print("🚨 Erreur upload image : \(error)")
                self.errorMessage = "Erreur lors de l'envoi de la photo."
            }
        }
    
    // --- SIGN OUT ---
    func signOut() async {
        do {
            try await supabase.auth.signOut()
            self.currentUser = nil
        } catch {
            print("Erreur déconnexion : \(error)")
        }
    }
    
    // --- DELETE ACCOUNT ---
    func deleteAccount() async {
        do {
            // Call secure SQL function "delete_user"
            try await supabase.database.rpc("delete_user").execute()
            self.currentUser = nil
        } catch {
            print("Erreur suppression compte: \(error)")
            self.errorMessage = "Impossible de supprimer le compte."
        }
    }
}
