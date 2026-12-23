import Foundation
import TimeTrackerLedger

@main
enum LedgerCheck {
    static func main() {
        let calendar = Calendar.isoWeek(in: TimeZone(identifier: "Europe/Stockholm")!)

        func date(_ year: Int, _ month: Int, _ day: Int) -> Date {
            calendar.date(from: DateComponents(year: year, month: month, day: day))!
        }
        func work(_ start: Int, _ end: Int) -> Session {
            Session(startMinute: start, endMinute: end)
        }
        func off(_ start: Int, _ end: Int) -> Session {
            Session(startMinute: start, endMinute: end, isOff: true)
        }
        func day(_ date: Date, _ sessions: [Session]) -> DayLog {
            DayLog(
                date: date,
                workedHours: sessions.filter { !$0.isOff }.reduce(0) { $0 + $1.durationHours },
                offCreditHours: sessions.filter(\.isOff).reduce(0) { $0 + $1.durationHours },
                hasWork: sessions.contains { !$0.isOff },
                hasOff: sessions.contains(where: \.isOff),
                sessions: sessions
            )
        }
        func close(_ a: Double, _ b: Double) -> Bool { abs(a - b) < 1e-9 }

        let target = 8.0
        // Deliberately out of order: the ledger sorts.
        let ledger = Ledger(
            days: [
                day(date(2026, 11, 17), [work(540, 900)]),                    // Tue  6h          -2
                day(date(2026, 11, 16), [work(780, 1050), work(480, 720)]),   // Mon  8.5h        +0.5
                day(date(2026, 11, 18), [off(540, 1020)]),                    // Wed  day off      0
                day(date(2026, 11, 19), [work(480, 720), off(780, 1020)]),    // Thu  4h + 4h off  0
                day(date(2026, 11, 20), [work(480, 780), off(780, 1020)]),    // Fri  5h + 4h off +1
                day(date(2026, 11, 12), [work(540, 720), off(780, 1020)]),    // Thu  3h + 4h off  0 (never negative)
                day(date(2026, 10, 30), [work(480, 1020)]),                   // Fri  9h          +1
            ],
            dailyTarget: target,
            calendar: calendar
        )

        // Per-day rules.
        let short = ledger.day(on: date(2026, 11, 12))!
        precondition(close(short.expectedHours(dailyTarget: target), 4), "time off reduces what is owed")
        precondition(close(short.balance(dailyTarget: target), 0), "a day with time off never goes negative")
        let dayOff = ledger.day(on: date(2026, 11, 18))!
        precondition(dayOff.isOffOnly && close(dayOff.expectedHours(dailyTarget: target), 0))
        precondition(ledger.day(on: date(2026, 11, 21)) == nil, "unlogged days have no entry")
        precondition(
            ledger.day(on: date(2026, 11, 16))!.sessions.map(\.startMinute) == [480, 780],
            "sessions are ordered by start"
        )

        // Totals.
        precondition(close(ledger.total.workedHours, 35.5))
        precondition(close(ledger.total.balance, 0.5))
        precondition(ledger.total.workedDays == 6 && ledger.total.offDays == 1)
        precondition(ledger.trackedWeekCount == 3 && ledger.trackedMonthCount == 2)
        precondition(close(ledger.averageWeeklyHours, 35.5 / 3))
        precondition(ledger.longestDay?.date == date(2026, 10, 30))

        // Running balance.
        precondition(ledger.balanceHistory.map(\.date) == ledger.days.map(\.date))
        let running = ledger.balanceHistory.map(\.balance)
        let expected = [1.0, 1.0, 1.5, -0.5, -0.5, -0.5, 0.5]
        precondition(zip(running, expected).allSatisfy(close), "running balance accumulates in date order")
        precondition(close(ledger.balance(asOf: date(2026, 11, 17)), -0.5))
        precondition(close(ledger.balance(asOf: date(2026, 11, 14)), 1.0), "gaps carry the last balance")
        precondition(close(ledger.balance(asOf: date(2026, 10, 1)), 0), "nothing before the first day")
        precondition(close(ledger.balance(asOf: date(2027, 1, 1)), 0.5))

        // How far back a session can start. Monday has work 08:00-12:00 and 13:00-17:30.
        let monday = date(2026, 11, 16)
        precondition(ledger.earliestStart(on: monday, before: 1080) == 1050, "stops at the last session")
        precondition(ledger.earliestStart(on: monday, before: 765) == 720, "later sessions do not matter")
        precondition(ledger.earliestStart(on: monday, before: 800) == 800, "no room inside a session")
        precondition(ledger.earliestStart(on: monday, before: 420) == 0, "midnight when nothing is before it")
        precondition(ledger.earliestStart(on: date(2026, 11, 18), before: 600) == 0, "time off is no limit")
        let overnight = Ledger(days: [day(date(2026, 11, 16), [work(1380, 60)])], dailyTarget: target, calendar: calendar)
        precondition(overnight.earliestStart(on: date(2026, 11, 17), before: 480) == 60, "yesterday past midnight")

        // Week: Monday to Sunday, whichever day is asked for.
        let week = ledger.week(containing: date(2026, 11, 22))
        precondition(week.dates.first == date(2026, 11, 16) && week.dates.count == 7)
        precondition(week.weekdayCount == 5)
        precondition(close(week.summary.workedHours, 23.5))
        precondition(close(week.summary.expectedHours, 24))
        precondition(close(week.summary.balance, -0.5))
        precondition(week.summary.workedDays == 4 && week.summary.offDays == 1)
        precondition(close(week.fullTargetHours(dailyTarget: target), 40))

        // Month.
        let month = ledger.month(containing: date(2026, 11, 3))
        precondition(month.dates.count == 30 && month.weekdayCount == 21)
        precondition(close(month.summary.workedHours, 26.5))
        precondition(close(month.summary.expectedHours, 28))
        precondition(month.summary.workedDays == 5)
        let empty = ledger.month(containing: date(2026, 2, 10))
        precondition(empty.dates.count == 28 && empty.summary == PeriodSummary())

        // Weekday profiles: Thursdays started 08:00 and 09:00, finished 12:00 both times.
        precondition(ledger.weekdayProfiles.map(\.weekday) == [1, 2, 4, 5], "only weekdays with work")
        let thursday = ledger.weekdayProfiles.first { $0.weekday == 4 }!
        precondition(thursday.dayCount == 2 && close(thursday.averageHours, 3.5))
        precondition(thursday.typicalStartMinute == 510 && thursday.typicalEndMinute == 720)
        precondition(thursday.earliestStartMinute == 480 && thursday.latestEndMinute == 720)

        // Sessions that cross midnight keep running past 24:00.
        let late = Session(startMinute: 1380, endMinute: 60)
        precondition(late.endMinute == 1500 && close(late.durationHours, 2))

        // Hours are rounded to the nearest minute, not truncated.
        let oneMinute = HoursParts(8 + 1.0 / 60)
        precondition(oneMinute.hours == 8 && oneMinute.minutes == 1 && !oneMinute.isNegative)
        let almostNine = HoursParts(8.999_999)
        precondition(almostNine.hours == 9 && almostNine.minutes == 0)
        let quarterUnder = HoursParts(-0.25)
        precondition(quarterUnder.isNegative && quarterUnder.hours == 0 && quarterUnder.minutes == 15)
        let noise = HoursParts(-0.000_1)
        precondition(noise.isZero && !noise.isNegative, "rounding to zero drops the sign")

        // An empty ledger answers everything with zeroes.
        let blank = Ledger(days: [], dailyTarget: target, calendar: calendar)
        precondition(blank.isEmpty && blank.total == PeriodSummary() && blank.weekdayProfiles.isEmpty)
        precondition(blank.week(containing: date(2026, 11, 21)).dates.count == 7)
        precondition(close(blank.balance(asOf: date(2026, 11, 21)), 0))

        fputs("LedgerCheck passed\n", stdout)
    }
}
