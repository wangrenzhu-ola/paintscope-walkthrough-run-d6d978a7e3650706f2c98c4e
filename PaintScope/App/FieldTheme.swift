import SwiftUI

enum FieldPalette {
    static let action = Color(red: 0.08, green: 0.33, blue: 0.25)
    static let actionSoft = Color(red: 0.86, green: 0.91, blue: 0.87)
    static let paper = Color(red: 0.97, green: 0.96, blue: 0.92)
    static let canvas = Color(red: 0.92, green: 0.91, blue: 0.86)
    static let ink = Color(red: 0.12, green: 0.14, blue: 0.13)
    static let secondaryInk = Color(red: 0.33, green: 0.35, blue: 0.33)
    static let caution = Color(red: 0.76, green: 0.45, blue: 0.08)
    static let danger = Color(red: 0.64, green: 0.17, blue: 0.14)
    static let rule = Color.black.opacity(0.10)
}

struct FieldCard: ViewModifier {
    func body(content: Content) -> some View {
        content
            .padding(16)
            .background(FieldPalette.paper)
            .cornerRadius(12)
            .overlay(
                RoundedRectangle(cornerRadius: 12)
                    .stroke(FieldPalette.rule, lineWidth: 1)
            )
    }
}

extension View {
    func fieldCard() -> some View {
        modifier(FieldCard())
    }
}

struct FieldSectionHeader: View {
    let eyebrow: String
    let title: String

    var body: some View {
        VStack(alignment: .leading, spacing: 3) {
            Text(eyebrow.uppercased())
                .font(.caption)
                .fontWeight(.bold)
                .tracking(1.2)
                .foregroundColor(FieldPalette.action)
            Text(title)
                .font(.title2)
                .fontWeight(.bold)
                .foregroundColor(FieldPalette.ink)
        }
        .accessibilityElement(children: .combine)
    }
}

struct StatusPill: View {
    let text: String
    let color: Color

    var body: some View {
        Text(text.uppercased())
            .font(.caption2)
            .fontWeight(.bold)
            .tracking(0.8)
            .foregroundColor(color)
            .padding(.horizontal, 9)
            .padding(.vertical, 5)
            .background(color.opacity(0.12))
            .clipShape(Capsule())
    }
}

struct PrimaryActionButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.headline)
            .foregroundColor(.white)
            .frame(maxWidth: .infinity)
            .padding(.vertical, 14)
            .background(FieldPalette.action.opacity(configuration.isPressed ? 0.78 : 1))
            .cornerRadius(10)
    }
}

struct SecondaryActionButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.headline)
            .foregroundColor(FieldPalette.action)
            .frame(maxWidth: .infinity)
            .padding(.vertical, 13)
            .background(FieldPalette.actionSoft.opacity(configuration.isPressed ? 0.65 : 1))
            .cornerRadius(10)
    }
}
