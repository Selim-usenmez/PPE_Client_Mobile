import SwiftUI

struct LoginView: View {
    @ObservedObject var authVM: AuthViewModel
    @State private var email = ""
    @State private var password = ""
    @State private var pseudo = ""
    @State private var isLoginMode = true
    @State private var selectedNiveau = "Débutant"

    var body: some View {
        ZStack {
            // Fond Dégradé Pro
            LinearGradient(gradient: Gradient(colors: [.nexusDark, .nexusBlue.opacity(0.8)]), startPoint: .topLeading, endPoint: .bottomTrailing)
                .edgesIgnoringSafeArea(.all)
            
            VStack(spacing: 30) {
                // Logo & Titre
                VStack(spacing: 10) {
                    Image(systemName: "figure.run.circle.fill")
                        .resizable()
                        .frame(width: 90, height: 90)
                        .foregroundColor(.white)
                        .shadow(color: .black.opacity(0.2), radius: 10, x: 0, y: 5)
                    
                    Text("NexusSport")
                        .font(.system(size: 42, weight: .bold, design: .rounded))
                        .foregroundColor(.white)
                    
                    Text(isLoginMode ? "Connecte-toi pour jouer" : "Rejoins la communauté")
                        .font(.subheadline)
                        .foregroundColor(.nexusLight.opacity(0.8))
                }
                .padding(.top, 50)
                
                // Carte Formulaire
                VStack(spacing: 20) {
                    if !isLoginMode {
                        TextField("Pseudo", text: $pseudo)
                            .textFieldStyle(NexusTextFieldStyle())
                        
                        Picker("Niveau", selection: $selectedNiveau) {
                            Text("Débutant").tag("Débutant")
                            Text("Intermédiaire").tag("Intermédiaire")
                            Text("Pro").tag("Pro")
                        }
                        .pickerStyle(.segmented)
                        .padding(.vertical, 5)
                    }
                    
                    TextField("Email", text: $email)
                        .textFieldStyle(NexusTextFieldStyle())
                        .keyboardType(.emailAddress)
                        .autocapitalization(.none)
                    
                    SecureField("Mot de passe", text: $password)
                        .textFieldStyle(NexusTextFieldStyle())
                    
                    if let error = authVM.errorMessage {
                        Text(error)
                            .foregroundColor(.red)
                            .font(.caption)
                            .multilineTextAlignment(.center)
                    }
                    
                    Button(action: {
                        Task {
                            // Appel Auth
                            if isLoginMode {
                                await authVM.logIn(email: email, passe: password)
                            } else {
                                await authVM.signUp(email: email, passe: password, pseudo: pseudo, niveau: selectedNiveau)
                            }
                            
                            // Si erreur après la tentative -> VIBRATION
                            if authVM.errorMessage != nil {
                                HapticManager.shared.notification(type: .error)
                            }
                        }
                    }) {
                        if authVM.isLoading {
                            ProgressView().tint(.white)
                        } else {
                            Text(isLoginMode ? "Se connecter" : "Créer un compte").bold()
                        }
                    }
                    .buttonStyle(NexusButtonStyle(color: .nexusDark)) // Bouton foncé sur fond blanc
                    .padding(.top, 10)
                }
                .padding(30)
                .background(Color.white)
                .cornerRadius(25)
                .shadow(color: .black.opacity(0.1), radius: 20, x: 0, y: 10)
                .padding(.horizontal)
                
                Spacer()
                
                // Toggle Mode
                Button(action: { withAnimation { isLoginMode.toggle() } }) {
                    HStack {
                        Text(isLoginMode ? "Pas de compte ?" : "Déjà membre ?")
                            .foregroundColor(.white.opacity(0.7))
                        Text(isLoginMode ? "S'inscrire" : "Se connecter")
                            .foregroundColor(.white)
                            .bold()
                    }
                }
                .padding(.bottom, 30)
            }
        }
    }
}
