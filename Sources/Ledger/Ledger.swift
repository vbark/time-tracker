import Foundation

/// Totals for a set of logged days.
public struct PeriodSummary: Equatable, Sendable {
    public var workedHours = 0.0
    /// Hours owed for the days that were logged.
    public var expectedHours = 0.0
    public var balance = 0.0
    public var workedDays = 0
    /// Days with time off and no work.
    public var offDays = 0

    public init() {}

    public var averagePerWorkedDay: Double {
        workedDays > 0 ? workedHours / Double(workedDays) : 0
    }
}

/// A calendar week or month, with every date in it and the totals for the logged ones.
public struct Period: Equatable, Sendable {
    public var interval: DateInterval
    /// Start of every day in the period, logged or not.
    public var dates: [Date]
    public var summary: PeriodSummary
    /// Monday to Friday days in the period.
    public var weekdayCount: Int

    /// Hours owed if every weekday in the period is worked.
    public func fullTargetHours(dailyTarget: Double) -> Double {
        Double(weekdayCount) * dailyTarget
    }
}

/// The overtime balance after one logged day.
public struct BalancePoint: Equatable, Sendable, Identifiable {
    public var date: Date
    /// That day's contribution.
    public var change: Double
    /// Running total up to and including that day.
    public var balance: Double

    public var id: Date { date }
}

/// How one weekday usually goes, across every logged day that fell on it.
public struct WeekdayProfile: Equatable, Sendable, Identifiable {
    /// 1 is Monday, 7 is Sunday.
    public var weekday: Int
    public var dayCount: Int
    public var averageHours: Double
    /// Median first start and last finish, in minutes after midnight.
    public var typicalStartMinute: Int
    public var typicalEndMinute: Int
    public var earliestStartMinute: Int
    public var latestEndMinute: Int

    public var id: Int { weekday }
}

/// Every logged day in date order, with the sums the app shows.
///
/// A ledger is rebuilt whenever entries or the daily target change. Reading a week,
/// a month or a single day out of it is cheap.
public struct Ledger: Sendable {
    public let days: [DayLog]
    public let dailyTarget: Double
    public let calendar: Calendar

    public let total: PeriodSummary
    /// Running balance, one point per logged day.
    public let balanceHistory: [BalancePoint]
    /// Weeks and months that contain at least one logged day.
    public let trackedWeekCount: Int
    public let trackedMonthCount: Int
    /// Weekdays that have work logged, Monday first.
    public let weekdayProfiles: [WeekdayProfile]
    public let longestDay: DayLog?

    public init(days: [DayLog], dailyTarget: Double, calendar: Calendar = .isoWeek) {
        let sorted = days.sorted { $0.date < $1.date }
        self.days = sorted
        self.dailyTarget = dailyTarget
        self.calendar = calendar

        var total = PeriodSummary()
        var history: [BalancePoint] = []
        history.reserveCapacity(sorted.count)
        var weeks = Set<Date>()
        var months = Set<Date>()
        var longest: DayLog?

        for day in sorted {
            total.add(day, dailyTarget: dailyTarget)
            history.append(BalancePoint(
                date: day.date,
                change: day.balance(dailyTarget: dailyTarget),
                balance: total.balance
            ))
            if let week = calendar.dateInterval(of: .weekOfYear, for: day.date) {
                weeks.insert(week.start)
            }
            if let month = calendar.dateInterval(of: .month, for: day.date) {
                months.insert(month.start)
            }
            if day.workedHours > (longest?.workedHours ?? 0) {
                longest = day
            }
        }

        self.total = total
        self.balanceHistory = history
        self.trackedWeekCount = weeks.count
        self.trackedMonthCount = months.count
        self.longestDay = longest
        self.weekdayProfiles = Self.profiles(for: sorted, calendar: calendar)
    }

    public var isEmpty: Bool { days.isEmpty }

    public var averageWeeklyHours: Double {
        trackedWeekCount > 0 ? total.workedHours / Double(trackedWeekCount) : 0
    }

    public var averageMonthlyHours: Double {
        trackedMonthCount > 0 ? total.workedHours / Double(trackedMonthCount) : 0
    }

    // MARK: - Lookup

    public func day(on date: Date) -> DayLog? {
        let start = calendar.startOfDay(for: date)
        let index = firstIndex(onOrAfter: start)
        guard index < days.count, days[index].date == start else { return nil }
        return days[index]
    }

    public func days(in interval: DateInterval) -> ArraySlice<DayLog> {
        days[firstIndex(onOrAfter: interval.start)..<firstIndex(onOrAfter: interval.end)]
    }

    public func summary(in interval: DateInterval) -> PeriodSummary {
        var summary = PeriodSummary()
        for day in days(in: interval) {
            summary.add(day, dailyTarget: dailyTarget)
        }
        return summary
    }

    /// The running balance at the end of `date`.
    public func balance(asOf date: Date) -> Double {
        let end = calendar.startOfDay(for: date)
        let index = firstIndex(onOrAfter: end)
        if index < days.count, days[index].date == end {
            return balanceHistory[index].balance
        }
        return index > 0 ? balanceHistory[index - 1].balance : 0
    }

    /// How far back a session starting at `minute` on `date` could reach without going past
    /// midnight or into work already logged. Time off is no limit: work done during it counts.
    public func earliestStart(on date: Date, before minute: Int) -> Int {
        let today = calendar.startOfDay(for: date)
        let overnight = days[..<firstIndex(onOrAfter: today)].flatMap { day in
            day.workSessions.filter { $0.endMinute > 1440 }.map { session in
                let daysAgo = calendar.dateComponents([.day], from: day.date, to: today).day ?? 0
                return session.endMinute - daysAgo * 1440
            }
        }
        let earlier = day(on: date)?.workSessions.filter { $0.startMinute < minute }.map(\.endMinute) ?? []
        return min(minute, max(0, (overnight + earlier).max() ?? 0))
    }

    // MARK: - Periods

    /// The Monday-to-Sunday week that contains `date`.
    public func week(containing date: Date) -> Period {
        period(.weekOfYear, containing: date)
    }

    public func month(containing date: Date) -> Period {
        period(.month, containing: date)
    }

    private func period(_ component: Calendar.Component, containing date: Date) -> Period {
        let fallback = DateInterval(start: calendar.startOfDay(for: date), duration: 86_400)
        let interval = calendar.dateInterval(of: component, for: date) ?? fallback

        var dates: [Date] = []
        var weekdays = 0
        var cursor = interval.start
        while cursor < interval.end {
            dates.append(cursor)
            if Self.weekday(of: cursor, in: calendar) <= 5 {
                weekdays += 1
            }
            guard let next = calendar.date(byAdding: .day, value: 1, to: cursor) else { break }
            cursor = next
        }

        return Period(
            interval: interval,
            dates: dates,
            summary: summary(in: interval),
            weekdayCount: weekdays
        )
    }

    // MARK: - Helpers

    /// 1 is Monday, 7 is Sunday, whatever the calendar's own first weekday is.
    public static func weekday(of date: Date, in calendar: Calendar) -> Int {
        (calendar.component(.weekday, from: date) + 5) % 7 + 1
    }

    /// Index of the first logged day on or after `date`; `days.count` when there is none.
    private func firstIndex(onOrAfter date: Date) -> Int {
        var low = 0
        var high = days.count
        while low < high {
            let mid = (low + high) / 2
            if days[mid].date < date {
                low = mid + 1
            } else {
                high = mid
            }
        }
        return low
    }

    private static func profiles(for days: [DayLog], calendar: Calendar) -> [WeekdayProfile] {
        var hours: [Int: [Double]] = [:]
        var starts: [Int: [Int]] = [:]
        var ends: [Int: [Int]] = [:]

        for day in days where day.hasWork {
            let weekday = weekday(of: day.date, in: calendar)
            hours[weekday, default: []].append(day.workedHours)
            let work = day.workSessions
            if let first = work.map(\.startMinute).min(), let last = work.map(\.endMinute).max() {
                starts[weekday, default: []].append(first)
                ends[weekday, default: []].append(last)
            }
        }

        return (1...7).compactMap { weekday in
            guard let worked = hours[weekday], !worked.isEmpty,
                  let dayStarts = starts[weekday], let dayEnds = ends[weekday],
                  let earliest = dayStarts.min(), let latest = dayEnds.max() else { return nil }
            return WeekdayProfile(
                weekday: weekday,
                dayCount: worked.count,
                averageHours: worked.reduce(0, +) / Double(worked.count),
                typicalStartMinute: median(dayStarts),
                typicalEndMinute: median(dayEnds),
                earliestStartMinute: earliest,
                latestEndMinute: latest
            )
        }
    }

    private static func median(_ values: [Int]) -> Int {
        let sorted = values.sorted()
        let mid = sorted.count / 2
        return sorted.count.isMultiple(of: 2) ? (sorted[mid - 1] + sorted[mid]) / 2 : sorted[mid]
    }
}

extension PeriodSummary {
    mutating func add(_ day: DayLog, dailyTarget: Double) {
        workedHours += day.workedHours
        expectedHours += day.expectedHours(dailyTarget: dailyTarget)
        balance += day.balance(dailyTarget: dailyTarget)
        if day.hasWork {
            workedDays += 1
        } else if day.hasOff {
            offDays += 1
        }
    }
}

extension Calendar {
    /// ISO 8601 weeks (Monday first, week 1 holds the year's first Thursday) in the
    /// given time zone. The week rules are set outright so no locale can change them.
    public static func isoWeek(in timeZone: TimeZone) -> Calendar {
        var calendar = Calendar(identifier: .iso8601)
        calendar.timeZone = timeZone
        calendar.firstWeekday = 2
        calendar.minimumDaysInFirstWeek = 4
        return calendar
    }

    /// ISO 8601 weeks in the current time zone.
    public static var isoWeek: Calendar {
        isoWeek(in: .current)
    }
}
