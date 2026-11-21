import Foundation

/// A block of time on one day's timeline, in minutes after midnight.
public struct Session: Equatable, Sendable {
    public var startMinute: Int
    /// Never earlier than `startMinute`; runs past 1440 when the block crosses midnight.
    public var endMinute: Int
    public var isOff: Bool

    public init(startMinute: Int, endMinute: Int, isOff: Bool = false) {
        self.startMinute = startMinute
        self.endMinute = endMinute < startMinute ? endMinute + 1440 : endMinute
        self.isOff = isOff
    }

    public var durationHours: Double {
        Double(endMinute - startMinute) / 60
    }
}

/// Everything logged on one calendar day.
public struct DayLog: Equatable, Sendable, Identifiable {
    /// Start of the day.
    public var date: Date
    public var workedHours: Double
    /// Hours covered by time off (a full day off is usually the whole daily target).
    public var offCreditHours: Double
    public var hasWork: Bool
    public var hasOff: Bool
    /// Work and time-off blocks, earliest first.
    public var sessions: [Session]

    public init(
        date: Date,
        workedHours: Double,
        offCreditHours: Double = 0,
        hasWork: Bool,
        hasOff: Bool = false,
        sessions: [Session] = []
    ) {
        self.date = date
        self.workedHours = workedHours
        self.offCreditHours = offCreditHours
        self.hasWork = hasWork
        self.hasOff = hasOff
        self.sessions = sessions.sorted { $0.startMinute < $1.startMinute }
    }

    public var id: Date { date }

    /// Time off and nothing else.
    public var isOffOnly: Bool { hasOff && !hasWork }

    /// Hours owed on this day: the daily target, less any time-off credit.
    public func expectedHours(dailyTarget: Double) -> Double {
        hasOff ? max(0, dailyTarget - offCreditHours) : dailyTarget
    }

    /// Hours over or under what was owed. A day with time off never goes negative.
    public func balance(dailyTarget: Double) -> Double {
        let owed = expectedHours(dailyTarget: dailyTarget)
        return hasOff ? max(0, workedHours - owed) : workedHours - owed
    }

    public var workSessions: [Session] {
        sessions.filter { !$0.isOff }
    }
}

/// Decimal hours split into whole hours and minutes, rounded to the nearest minute.
public struct HoursParts: Equatable, Sendable {
    public var isNegative: Bool
    public var hours: Int
    public var minutes: Int

    public init(_ value: Double) {
        let totalMinutes = Int((abs(value) * 60).rounded())
        isNegative = value < 0 && totalMinutes > 0
        hours = totalMinutes / 60
        minutes = totalMinutes % 60
    }

    public var isZero: Bool { hours == 0 && minutes == 0 }
}
