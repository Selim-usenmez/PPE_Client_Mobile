import SwiftUI
import Supabase

struct InviteFriendsView: View {
    @StateObject var socialVM = SocialViewModel()
    @Binding var selectedFriends: Set<UUID>
    
    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Sélectionnez des amis")
                .font(.headline)
                .padding(.horizontal)
            
            if socialVM.isLoading {
                HStack { Spacer(); ProgressView(); Spacer() }
            } else if socialVM.myFriends.isEmpty {
                Text("Aucun ami trouvé. Ajoutez des collègues dans l'onglet Réseau !")
                    .font(.caption).foregroundColor(.gray).padding(.horizontal)
            } else {
                List(socialVM.myFriends, id: \.id) { friend in
                    HStack {
                        // Avatar
                        if let url = friend.avatar_url, let u = URL(string: url) {
                            AsyncImage(url: u) { p in
                                if let i = p.image { i.resizable().scaledToFill() }
                                else { Color.gray.opacity(0.3) }
                            }.frame(width: 40, height: 40).clipShape(Circle())
                        } else {
                            Image(systemName: "person.circle.fill")
                                .resizable().frame(width: 40, height: 40).foregroundColor(.gray)
                        }
                        
                        Text(friend.pseudo).font(.body)
                        
                        Spacer()
                        
                        // Checkbox
                        Image(systemName: selectedFriends.contains(friend.id) ? "checkmark.circle.fill" : "circle")
                            .font(.title2)
                            .foregroundColor(selectedFriends.contains(friend.id) ? .purple : .gray)
                    }
                    .contentShape(Rectangle())
                    .onTapGesture {
                        if selectedFriends.contains(friend.id) {
                            selectedFriends.remove(friend.id)
                        } else {
                            selectedFriends.insert(friend.id)
                        }
                    }
                }
                .listStyle(.plain)
            }
        }
        .onAppear {
            Task { await socialVM.fetchFriends() }
        }
    }
}
