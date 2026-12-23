import Foundation

/// A single time-tracking entry, compatible with the legacy CSV format.
/// CSV columns: date, start_time, end_time, duration, is_off_day, is_overtime_taken, note
struct TimeEntry: Identifiable, Codable, Equatable, Hashable {
    let id: UUID
    /// The calendar day as "yyyy-MM-dd". Kept as text because a day is not a moment: midnight
    /// here is still the day before in a time zone further west.
    var dateString: String
    var startTime: String          // "HH:mm" format
    var endTime: String            // "HH:mm" format
    var duration: String           // "HH:mm" computed duration
    var isOffDay: Bool
    var isOvertimeTaken: Bool
    var note: String

    init(
        id: UUID = UUID(),
        date: Date,
        startTime: String,
        endTime: String,
        duration: String? = nil,
        isOffDay: Bool = false,
        isOvertimeTaken: Bool = false,
        note: String = ""
    ) {
        self.id = id
        self.dateString = DateFormatter.isoDate.string(from: date)
        self.startTime = startTime
        self.endTime = endTime
        self.duration = duration ?? Self.calculateDuration(start: startTime, end: endTime, isOffDay: isOffDay)
        self.isOffDay = isOffDay
        self.isOvertimeTaken = isOvertimeTaken
        self.note = note
    }

    /// A timer session. Its length is the time that passed, which the clock times alone
    /// cannot tell when the clocks change, the Mac changes time zone, or a day goes by.
    init(timerFrom start: Date, to end: Date) {
        let minutes = max(0, Self.wholeMinutes(end) - Self.wholeMinutes(start))
        self.init(
            date: start,
            startTime: DateFormatter.hourMinute.string(from: start),
            endTime: DateFormatter.hourMinute.string(from: end),
            duration: String(format: "%02d:%02d", minutes / 60, minutes % 60),
            note: "Timer session"
        )
    }

    private static func wholeMinutes(_ date: Date) -> Int {
        Int((date.timeIntervalSince1970 / 60).rounded(.down))
    }

    /// Start of the entry's day in the current time zone.
    var date: Date {
        DateFormatter.isoDate.date(from: dateString) ?? .distantPast
    }

    // MARK: - Duration Calculation

    /// Compute "HH:mm" duration from start/end time strings.
    static func calculateDuration(start: String, end: String, isOffDay: Bool) -> String {
        let formatter = DateFormatter.hourMinute
        guard let startDate = formatter.date(from: start),
              var endDate = formatter.date(from: end) else {
            return "00:00"
        }

        // Handle crossing midnight
        if endDate < startDate {
            endDate = endDate.addingTimeInterval(24 * 3600)
        }

        let seconds = Int(endDate.timeIntervalSince(startDate))
        let hours = seconds / 3600
        let minutes = (seconds % 3600) / 60
        return String(format: "%02d:%02d", hours, minutes)
    }

    /// Duration in decimal hours (e.g. "07:30" -> 7.5)
    var durationHours: Double {
        Self.hours(from: duration)
    }

    /// Stored duration, or start/end when legacy rows still have "00:00".
    var effectiveDurationHours: Double {
        let stored = durationHours
        if stored > 0 { return stored }
        return Self.hours(from: Self.calculateDuration(start: startTime, end: endTime, isOffDay: false))
    }

    private static func hours(from duration: String) -> Double {
        let parts = duration.split(separator: ":")
        guard parts.count == 2,
              let h = Double(parts[0]),
              let m = Double(parts[1]) else { return 0 }
        let hours = h + m / 60.0
        // "nan" and "1e99" also parse as numbers, and cannot be shown as hours.
        return (0..<10_000).contains(hours) ? hours : 0
    }
}
