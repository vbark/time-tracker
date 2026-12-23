import Foundation
import TimeTrackerLedger

// MARK: - Reusable DateFormatters (static, never created in body)

extension DateFormatter {
    /// "yyyy-MM-dd" for CSV date column
    static let isoDate: DateFormatter = {
        let f = DateFormatter()
        f.dateFormat = "yyyy-MM-dd"
        f.locale = Locale(identifier: "en_US_POSIX")
        return f
    }()

    /// "HH:mm" for CSV time columns
    static let hourMinute: DateFormatter = {
        let f = DateFormatter()
        f.dateFormat = "HH:mm"
        f.locale = Locale(identifier: "en_US_POSIX")
        return f
    }()

    /// "HH:mm" for the time pickers in the entry form, which show GMT too. The picked time
    /// stays the same if the Mac changes time zone while a form is open.
    static let formTime: DateFormatter = {
        let f = DateFormatter()
        f.dateFormat = "HH:mm"
        f.locale = Locale(identifier: "en_US_POSIX")
        f.timeZone = .gmt
        return f
    }()

    /// "EEEE, MMMM d, yyyy" for the plain-text export
    static let fullDate: DateFormatter = {
        let f = DateFormatter()
        f.dateFormat = "EEEE, MMMM d, yyyy"
        return f
    }()

    /// "MMMM yyyy" for calendar month label
    static let monthYear: DateFormatter = {
        let f = DateFormatter()
        f.dateFormat = "MMMM yyyy"
        return f
    }()
}

// MARK: - Dates as the interface shows them

enum DayFormat {
    /// "Saturday 21 November", with the year when it is not the current one.
    static func long(_ date: Date) -> String {
        let style = Date.FormatStyle.dateTime.weekday(.wide).day().month(.wide)
        let sameYear = Calendar.current.isDate(date, equalTo: .now, toGranularity: .year)
        return date.formatted(sameYear ? style : style.year())
    }

    /// "Sat 21"
    static func short(_ date: Date) -> String {
        date.formatted(.dateTime.weekday(.abbreviated).day())
    }

    /// "Sat 21 Nov", with the year when it is not the current one.
    static func medium(_ date: Date) -> String {
        let style = Date.FormatStyle.dateTime.weekday(.abbreviated).day().month(.abbreviated)
        let sameYear = Calendar.current.isDate(date, equalTo: .now, toGranularity: .year)
        return date.formatted(sameYear ? style : style.year())
    }

    /// "16 – 22 November" for a week, spelling out both months when it straddles two.
    static func range(_ interval: DateInterval) -> String {
        let calendar = Calendar.current
        let last = calendar.date(byAdding: .day, value: -1, to: interval.end) ?? interval.end
        let sameMonth = calendar.isDate(interval.start, equalTo: last, toGranularity: .month)
        let start = sameMonth
            ? interval.start.formatted(.dateTime.day())
            : interval.start.formatted(.dateTime.day().month(.wide))
        return "\(start) – \(last.formatted(.dateTime.day().month(.wide)))"
    }
}

enum ClockFormat {
    /// Minutes after midnight as "08:05". Wraps past 24:00.
    static func string(minutes: Int) -> String {
        let wrapped = ((minutes % 1440) + 1440) % 1440
        return String(format: "%02d:%02d", wrapped / 60, wrapped % 60)
    }

    /// "HH:mm" as minutes after midnight, or nil when it is not a time.
    static func minutes(from string: String) -> Int? {
        let parts = string.split(separator: ":")
        guard parts.count == 2,
              let h = Int(parts[0]), let m = Int(parts[1]),
              (0..<24).contains(h), (0..<60).contains(m) else { return nil }
        return h * 60 + m
    }

    static func minutes(from date: Date) -> Int {
        let parts = Calendar.current.dateComponents([.hour, .minute], from: date)
        return (parts.hour ?? 0) * 60 + (parts.minute ?? 0)
    }
}

// MARK: - Hours as plain text

/// Plain strings for the export, tooltips and VoiceOver. On screen, use `HoursText`.
enum HoursFormatter {
    /// Decimal hours -> "+Xh Ym" or "-Xh Ym" (signed balance)
    static func signedBalance(_ hours: Double) -> String {
        let parts = HoursParts(hours)
        return "\(parts.isNegative ? "-" : "+")\(parts.hours)h \(parts.minutes)m"
    }

    /// Decimal hours -> "Xh Ym" (unsigned duration)
    static func duration(_ hours: Double) -> String {
        let parts = HoursParts(hours)
        return "\(parts.hours)h \(parts.minutes)m"
    }

    /// Decimal hours -> "8h 05m", or "45m" under an hour: the shape `HoursText` draws.
    static func compact(_ hours: Double) -> String {
        let parts = HoursParts(hours)
        return parts.hours > 0
            ? "\(parts.hours)h \(String(format: "%02d", parts.minutes))m"
            : "\(parts.minutes)m"
    }

    /// Decimal hours -> "Xh", or "Xh Ym" when the target is not a whole number of hours.
    static func target(_ hours: Double) -> String {
        let parts = HoursParts(hours)
        return parts.minutes == 0 ? "\(parts.hours)h" : "\(parts.hours)h \(parts.minutes)m"
    }

    /// "8 hours 5 minutes" for VoiceOver.
    static func spoken(_ hours: Double, signed: Bool = false) -> String {
        let parts = HoursParts(hours)
        var words: [String] = []
        if parts.hours > 0 { words.append("\(parts.hours) \(parts.hours == 1 ? "hour" : "hours")") }
        if parts.minutes > 0 || parts.hours == 0 {
            words.append("\(parts.minutes) \(parts.minutes == 1 ? "minute" : "minutes")")
        }
        let prefix = signed && !parts.isZero ? (parts.isNegative ? "minus " : "plus ") : ""
        return prefix + words.joined(separator: " ")
    }
}
