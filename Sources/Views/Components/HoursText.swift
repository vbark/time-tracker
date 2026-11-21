import SwiftUI
import TimeTrackerLedger

/// An amount of time such as "8h 05m" or "+25m".
///
/// Digits carry the weight and the unit letters step back, so a column of these reads
/// as numbers first. Set in SF Rounded like every other figure in the app.
struct HoursText: View {
    enum Precision {
        /// "8h 05m", or "45m" under an hour.
        case minutes
        /// "1,412h" for totals where minutes are noise.
        case hours
    }

    let hours: Double
    var signed = false
    var precision = Precision.minutes
    var size: CGFloat = 13
    var weight = Font.Weight.semibold
    var color = Color.ink
    /// Equal-width digits. Use in columns and for values that tick; leave off for a
    /// figure standing on its own.
    var tabular = true

    var body: some View {
        Text(attributed)
            .lineLimit(1)
            .fixedSize()
            .accessibilityLabel(HoursFormatter.spoken(hours, signed: signed))
    }

    private var attributed: AttributedString {
        let parts = HoursParts(hours)
        let digits = Font.system(size: size, weight: weight, design: .rounded)
        let digitFont = tabular ? digits.monospacedDigit() : digits
        let unitFont = Font.system(
            size: size >= 20 ? (size * 0.58).rounded() : size,
            weight: size >= 20 ? .medium : .regular,
            design: .rounded
        )
        let unitColor = color.opacity(0.7)

        var result = AttributedString()

        func figure(_ string: String) {
            var run = AttributedString(string)
            run.font = digitFont
            run.foregroundColor = color
            result.append(run)
        }
        func unit(_ string: String) {
            var run = AttributedString(string)
            run.font = unitFont
            run.foregroundColor = unitColor
            result.append(run)
        }

        if signed, !parts.isZero {
            figure(parts.isNegative ? "−" : "+")
        }

        switch precision {
        case .hours:
            let rounded = Int(abs(hours).rounded())
            figure(rounded.formatted(.number.grouping(.automatic)))
            unit("h")
        case .minutes:
            if parts.hours > 0 {
                figure(parts.hours.formatted(.number.grouping(.automatic)))
                unit("h ")
                figure(String(format: "%02d", parts.minutes))
                unit("m")
            } else {
                figure("\(parts.minutes)")
                unit("m")
            }
        }
        return result
    }
}

/// A daily or period target such as "8h" or "7h 45m", as plain secondary text.
struct TargetText: View {
    let hours: Double
    var prefix = "of "
    var size: CGFloat = 13

    var body: some View {
        Text(prefix + HoursFormatter.target(hours))
            .font(.system(size: size, design: .rounded))
            .foregroundStyle(Color.inkSecondary)
            .monospacedDigit()
            .lineLimit(1)
            .fixedSize()
    }
}
