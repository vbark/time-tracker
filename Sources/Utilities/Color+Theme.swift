import SwiftUI

// Catppuccin Latte (light) / Mocha (dark).
//
// Colour carries meaning and nothing else: mauve is work and selection, green and red
// are the sign of a balance, peach asks for attention, grey is time off. Labels and
// figures that are not one of those wear ink.
extension Color {
    // MARK: Surfaces

    /// Base: the page.
    static let appBackground = Color(light: 0xEFF1F5, dark: 0x1E1E2E)
    /// Mantle: sidebar and window chrome.
    static let appChrome = Color(light: 0xE6E9EF, dark: 0x181825)
    /// A raised group, such as the timer or the entry list.
    static let cardBackground = Color(light: 0xF8F9FC, dark: 0x282839)
    /// Surface 0 / Surface 1: borders and dividers.
    static let hairline = Color(light: 0xCCD0DA, dark: 0x45475A).opacity(0.7)
    /// The empty lane behind a day's sessions, and unfilled meters.
    static let track = Color(light: 0x4C4F69, dark: 0xCDD6F4).opacity(0.08)

    // MARK: Ink

    /// Text.
    static let ink = Color(light: 0x4C4F69, dark: 0xCDD6F4)
    /// Subtext 0.
    static let inkSecondary = Color(light: 0x6C6F85, dark: 0xA6ADC8)
    /// Overlay 2 / Overlay 1: the quietest text that still reads.
    static let inkTertiary = Color(light: 0x7C7F93, dark: 0x7F849C)

    // MARK: Roles

    /// Mauve: selection and controls.
    static let accent = Color(light: 0x8839EF, dark: 0xCBA6F7)
    /// Text and icons on top of `accent`.
    static let onAccent = Color(light: 0xFFFFFF, dark: 0x11111B)
    /// Mauve as a chart fill. Stepped down in dark mode so bars do not glare.
    static let workFill = Color(light: 0x8839EF, dark: 0xA17DE0)
    /// Overlay 0: time off, drawn as context rather than as a series.
    static let offFill = Color(light: 0x9CA0B0, dark: 0x6C7086)

    /// Green and red as marks.
    static let positive = Color(light: 0x40A02B, dark: 0xA6E3A1)
    static let negative = Color(light: 0xD20F39, dark: 0xF38BA8)
    /// Peach.
    static let attention = Color(light: 0xFE640B, dark: 0xFAB387)

    /// Green and peach as text. Latte's own steps are too light to read at small sizes.
    static let positiveText = Color(light: 0x317A22, dark: 0xA6E3A1)
    static let attentionText = Color(light: 0xC2500A, dark: 0xFAB387)

    /// The colour of a signed balance. Zero is neutral.
    static func balanceText(for value: Double) -> Color {
        if abs(value) < 1.0 / 120 { return .inkSecondary }
        return value > 0 ? .positiveText : .negative
    }

    // MARK: Construction

    init(light: UInt32, dark: UInt32) {
        self.init(nsColor: NSColor(name: nil) { appearance in
            let isDark = appearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua
            return NSColor(hex: isDark ? dark : light)
        })
    }
}

extension NSColor {
    convenience init(hex: UInt32) {
        self.init(
            srgbRed: CGFloat((hex >> 16) & 0xFF) / 255,
            green: CGFloat((hex >> 8) & 0xFF) / 255,
            blue: CGFloat(hex & 0xFF) / 255,
            alpha: 1
        )
    }
}
