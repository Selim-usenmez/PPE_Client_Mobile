import SwiftUI
import MapKit

// 1. COULEURS & STYLES
extension Color {
    static let nexusDark = Color(red: 0.1, green: 0.1, blue: 0.2)
    static let nexusBlue = Color(red: 0.2, green: 0.4, blue: 0.8)
    static let nexusLight = Color(red: 0.96, green: 0.97, blue: 0.99)
    static let nexusCard = Color.white
}

struct NexusCardStyle: ViewModifier {
    func body(content: Content) -> some View {
        content.padding(16).background(Color.nexusCard).cornerRadius(16).shadow(color: .black.opacity(0.05), radius: 5, x: 0, y: 2)
    }
}

extension View {
    func nexusCard() -> some View { self.modifier(NexusCardStyle()) }
}

struct NexusButtonStyle: ButtonStyle {
    var color: Color = .nexusBlue
    func makeBody(configuration: Configuration) -> some View {
        configuration.label.padding().frame(maxWidth: .infinity).background(color).foregroundColor(.white).cornerRadius(15)
            .scaleEffect(configuration.isPressed ? 0.97 : 1.0).animation(.spring(), value: configuration.isPressed)
    }
}

struct NexusTextFieldStyle: TextFieldStyle {
    func _body(configuration: TextField<Self._Label>) -> some View {
        configuration.padding().background(Color(.systemGray6)).cornerRadius(12)
            .overlay(RoundedRectangle(cornerRadius: 12).stroke(Color.nexusBlue.opacity(0.3), lineWidth: 1))
    }
}

// 2. COMPOSANTS UI

struct SectionHeader: View {
    let icon: String; let title: String; let subtitle: String
    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: icon).font(.system(size: 22)).foregroundColor(.nexusBlue)
                .frame(width: 40, height: 40).background(Color.nexusBlue.opacity(0.1)).clipShape(Circle())
            VStack(alignment: .leading, spacing: 2) {
                Text(title).font(.system(size: 18, weight: .bold)).foregroundColor(.primary)
                Text(subtitle).font(.system(size: 13)).foregroundColor(.gray)
            }
            Spacer()
        }
    }
}

struct CustomTextField: View {
    let icon: String; let placeholder: String; @Binding var text: String
    var onEditingChanged: ((Bool) -> Void)? = nil
    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: icon).font(.system(size: 16)).foregroundColor(.nexusBlue).frame(width: 24)
            if let cb = onEditingChanged { TextField(placeholder, text: $text, onEditingChanged: cb) }
            else { TextField(placeholder, text: $text) }
        }
        .padding().background(Color(.secondarySystemBackground)).cornerRadius(12)
        .overlay(RoundedRectangle(cornerRadius: 12).stroke(Color.nexusBlue.opacity(0.1), lineWidth: 1))
    }
}

struct QuickSelectButton: View {
    let value: Int; let isSelected: Bool; let action: () -> Void
    var body: some View {
        Button(action: action) {
            Text("\(value)").font(.system(size: 15, weight: .semibold)).foregroundColor(isSelected ? .white : .nexusBlue)
                .frame(maxWidth: .infinity).padding(.vertical, 10).background(isSelected ? Color.nexusBlue : Color.nexusBlue.opacity(0.1)).cornerRadius(10)
        }
    }
}

struct AddressSuggestionsView: View {
    let suggestions: [MKLocalSearchCompletion]; let onSelect: (MKLocalSearchCompletion) -> Void
    var body: some View {
        VStack(spacing: 0) {
            ForEach(suggestions, id: \.self) { s in
                Button(action: { onSelect(s) }) {
                    HStack {
                        Image(systemName: "mappin.circle.fill").foregroundColor(.nexusBlue)
                        VStack(alignment: .leading) {
                            Text(s.title).font(.subheadline).bold().foregroundColor(.primary)
                            Text(s.subtitle).font(.caption).foregroundColor(.gray)
                        }
                        Spacer()
                    }.padding()
                }
                Divider()
            }
        }.background(Color.white).cornerRadius(10).shadow(radius: 2)
    }
}
