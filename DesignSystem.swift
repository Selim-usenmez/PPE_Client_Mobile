import SwiftUI

extension Color {
    static let nexusDark = Color(red: 0.1, green: 0.1, blue: 0.2)
    static let nexusBlue = Color(red: 0.2, green: 0.4, blue: 0.8)
    static let nexusLight = Color(red: 0.96, green: 0.97, blue: 0.99)
    static let nexusCard = Color.white
}

struct NexusCardStyle: ViewModifier {
    func body(content: Content) -> some View {
        content.padding().background(Color.nexusCard).cornerRadius(20).shadow(color: .black.opacity(0.05), radius: 10, x: 0, y: 4)
    }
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

extension View { func nexusCard() -> some View { self.modifier(NexusCardStyle()) } }
