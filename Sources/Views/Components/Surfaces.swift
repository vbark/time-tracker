import SwiftUI

extension View {
    /// A raised group on the page: one flat surface with a hairline edge, no shadow.
    func card(radius: CGFloat = 14) -> some View {
        background {
            RoundedRectangle(cornerRadius: radius, style: .continuous)
                .fill(Color.cardBackground)
                .stroke(Color.hairline, lineWidth: 1)
        }
    }
}

extension Font {
    /// SF Rounded, the face for every figure and title in the app.
    static func rounded(_ size: CGFloat, _ weight: Font.Weight = .regular) -> Font {
        .system(size: size, weight: weight, design: .rounded)
    }
}

/// A section's name, with an optional line of context beside it.
struct SectionTitle: View {
    let title: String
    var detail: String?

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 8) {
            Text(title)
                .font(.rounded(15, .semibold))
                .foregroundStyle(Color.ink)
            if let detail {
                Text(detail)
                    .font(.system(size: 12))
                    .foregroundStyle(Color.inkSecondary)
            }
        }
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.isHeader)
    }
}

/// The filled button for the one action that matters in a view.
struct ProminentButtonStyle: ButtonStyle {
    var fill = Color.accent
    var label = Color.onAccent
    var height: CGFloat = 34

    func makeBody(configuration: Configuration) -> some View {
        Appearance(configuration: configuration, style: self)
    }

    private struct Appearance: View {
        let configuration: Configuration
        let style: ProminentButtonStyle
        @Environment(\.isEnabled) private var isEnabled

        var body: some View {
            configuration.label
                .font(.rounded(13, .semibold))
                .foregroundStyle(style.label)
                .padding(.horizontal, 18)
                .frame(height: style.height)
                .background(style.fill.opacity(configuration.isPressed ? 0.78 : 1), in: Capsule())
                .opacity(isEnabled ? 1 : 0.45)
                .contentShape(Capsule())
        }
    }
}

/// A text button that stays out of the way until hovered.
struct QuietButtonStyle: ButtonStyle {
    var color = Color.accent

    func makeBody(configuration: Configuration) -> some View {
        Appearance(configuration: configuration, color: color)
    }

    private struct Appearance: View {
        let configuration: Configuration
        let color: Color
        @State private var isHovered = false

        var body: some View {
            configuration.label
                .font(.system(size: 12, weight: .medium))
                .foregroundStyle(color)
                .padding(.horizontal, 8)
                .frame(height: 24)
                .background(
                    color.opacity(configuration.isPressed ? 0.2 : (isHovered ? 0.12 : 0)),
                    in: RoundedRectangle(cornerRadius: 6, style: .continuous)
                )
                .contentShape(Rectangle())
                .onHover { isHovered = $0 }
        }
    }
}

/// A row of label and value, for the details list.
struct DetailRow<Value: View>: View {
    let label: String
    @ViewBuilder var value: Value

    var body: some View {
        HStack(alignment: .firstTextBaseline) {
            Text(label)
                .font(.system(size: 12))
                .foregroundStyle(Color.inkSecondary)
            Spacer(minLength: 12)
            value
        }
        .padding(.vertical, 6)
        .accessibilityElement(children: .combine)
    }
}
