import SwiftUI
import TimeTrackerLedger

/// What the detail side of the main window shows.
enum DetailPane: String, CaseIterable, Identifiable {
    case timer
    case statistics

    var id: String { rawValue }

    var title: String {
        switch self {
        case .timer: "Timer"
        case .statistics: "Statistics"
        }
    }
}

/// Where today stands against its target, counting the running timer.
struct TodayStatus {
    var workedHours: Double
    /// The daily target, less any time off logged today.
    var owedHours: Double
    /// When the running timer brings today to its target. Nil when the timer is
    /// stopped or the logged entries already cover the day.
    var targetReachedAt: Date?

    var remainingHours: Double { owedHours - workedHours }

    var progress: Double {
        owedHours > 0 ? min(1, max(0, workedHours / owedHours)) : 1
    }
}

@Observable
@MainActor
final class TimeTrackerViewModel {
    // MARK: - Dependencies

    var settings: AppSettings
    let storage: StorageService
    let launchAtLogin = LaunchAtLoginService()
    private let timerStore: TimerPersistenceService

    // MARK: - Entries

    private(set) var entries: [TimeEntry] = []

    // MARK: - Timer State

    private(set) var timerIsRunning = false
    private(set) var timerStartTime: Date?
    private(set) var timerElapsed: TimeInterval = 0
    private var timerTask: Task<Void, Never>?

    // MARK: - Calendar / Selection

    var selectedDate: Date = .now {
        didSet {
            followsToday = isToday(selectedDate)
            updateSelection()
        }
    }
    /// Whether today was selected, so the selection moves on with the date. The app runs for
    /// days, and an entry added in the morning must not land on yesterday.
    private var followsToday = true

    /// Whether the add-entry form is open in the timer pane.
    var isAddingEntry = false

    /// The current time, refreshed on the minute. Views read this instead of asking
    /// the system clock, so "now" and "today" keep moving while the timer is stopped.
    private(set) var now = Date.now
    private var clockTask: Task<Void, Never>?
    private var timeZoneTask: Task<Void, Never>?

    // MARK: - Derived State

    /// Every logged day with its sums. Rebuilt when entries or the daily target change.
    private(set) var ledger: Ledger

    /// The selected day's entries, earliest first.
    private(set) var selectedDayEntries: [TimeEntry] = []
    private var selectedDateString = ""
    /// The selected day's sums; nil when nothing is logged on it.
    private(set) var selectedDay: DayLog?
    /// The week and month around the selected date.
    private(set) var week: Period
    private(set) var month: Period

    var totalBalance: Double { ledger.total.balance }
    var dailyTarget: Double { ledger.dailyTarget }

    // MARK: - Init

    init(settings: AppSettings = AppSettings(), storage: StorageService? = nil) {
        self.settings = settings
        self.storage = storage ?? StorageService(settings: settings)
        timerStore = TimerPersistenceService(defaults: settings.defaults)
        let blank = Ledger(days: [], dailyTarget: settings.dailyTargetHours)
        ledger = blank
        week = blank.week(containing: .now)
        month = blank.month(containing: .now)
        loadData()
        restoreTimer()
        startClock()
        followTimeZone()
    }

    private func startClock() {
        clockTask = Task { [weak self] in
            while !Task.isCancelled {
                let untilNextMinute = 60 - Calendar.current.component(.second, from: .now)
                try? await Task.sleep(for: .seconds(untilNextMinute))
                guard let self else { break }
                self.clockTicked(at: .now)
            }
        }
    }

    func clockTicked(at date: Date) {
        now = date
        if followsToday, !isAddingEntry, !isToday(selectedDate) {
            selectedDate = date
        }
    }

    private func followTimeZone() {
        timeZoneTask = Task { [weak self] in
            for await _ in NotificationCenter.default.notifications(named: .NSSystemTimeZoneDidChange).map({ _ in }) {
                self?.timeZoneChanged()
            }
        }
    }

    /// Keeps the selected calendar day, and works out again when each day starts.
    func timeZoneChanged() {
        now = .now
        if let date = DateFormatter.isoDate.date(from: selectedDateString) {
            selectedDate = date
        }
        rebuildLedger()
    }

    // MARK: - Data Loading

    func loadData() {
        entries = storage.loadEntries()
        rebuildLedger()
    }

    func refreshData() {
        loadData()
    }

    /// Uses another file as the time log. An empty path is the default in iCloud Drive.
    func useTimeLog(atPath path: String) {
        guard let loaded = storage.switchPrimary(to: path, carrying: entries) else { return }
        entries = loaded
        rebuildLedger()
    }

    /// Changes the daily target and recalculates every balance against it.
    func setDailyTarget(_ hours: Double) {
        guard hours.isFinite else { return }
        settings.dailyTargetHours = min(24, max(0, hours))
        rebuildLedger()
    }

    // MARK: - Timer

    func toggleTimer() {
        timerIsRunning ? stopTimer() : startTimer()
    }

    /// How far back the timer can be started, for time worked before pressing Start.
    static let backdateOptions = [5, 10]

    /// Starts the timer, `minutesAgo` minutes in the past when given.
    /// The start never goes back past midnight or into work already logged today.
    func startTimer(minutesAgo: Int = 0) {
        guard !timerIsRunning else { return }
        let now = Date.now
        let limit = ledger.earliestStart(on: now, before: ClockFormat.minutes(from: now))
        timerIsRunning = true
        setTimerStart(max(now.addingTimeInterval(-Double(minutesAgo) * 60), time(limit, on: now)))
        startTimerTick()
    }

    /// The minutes of today the running timer's start can be moved back to, up to where it is
    /// now. Nil when there is no room, or when the timer has run past midnight.
    var earlierTimerStarts: ClosedRange<Int>? {
        guard let start = timerStartTime, ledger.calendar.isDate(start, inSameDayAs: .now) else { return nil }
        let minute = ClockFormat.minutes(from: start)
        let limit = ledger.earliestStart(on: start, before: minute)
        return limit < minute ? limit...minute : nil
    }

    /// Moves the running timer's start back, for when work began before pressing Start.
    func moveTimerStart(toMinute minute: Int) {
        guard let start = timerStartTime, let range = earlierTimerStarts,
              range.contains(minute), minute < range.upperBound else { return }
        setTimerStart(time(minute, on: start))
    }

    private func setTimerStart(_ start: Date) {
        timerStartTime = start
        timerElapsed = Date.now.timeIntervalSince(start)
        timerStore.save(startTime: start)
    }

    private func time(_ minute: Int, on date: Date) -> Date {
        ledger.calendar.date(bySettingHour: minute / 60, minute: minute % 60, second: 0, of: date) ?? date
    }

    func stopTimer() {
        guard let start = timerStartTime else { return }

        // If the session cannot be saved, keep the timer running rather than lose it.
        guard addEntry(TimeEntry(timerFrom: start, to: .now)) else { return }

        timerIsRunning = false
        timerTask?.cancel()
        timerTask = nil
        timerStartTime = nil
        timerElapsed = 0
        timerStore.clear()
        triggerConfetti()
    }

    private func triggerConfetti() {
        guard settings.sandboxDirectory == nil,
              let url = URL(string: "raycast-x://extensions/raycast/raycast/confetti") else { return }
        NSWorkspace.shared.open(url)
    }

    var timerDisplay: String {
        let total = Int(timerElapsed)
        let h = total / 3600
        let m = (total % 3600) / 60
        let s = total % 60
        return String(format: "%02d:%02d:%02d", h, m, s)
    }

    /// The day the running timer started on.
    var timerDay: Date? {
        guard timerIsRunning, let start = timerStartTime else { return nil }
        return ledger.calendar.startOfDay(for: start)
    }

    /// The running timer as a block on its day's timeline.
    var liveSession: Session? {
        guard timerIsRunning, let start = timerStartTime else { return nil }
        let startMinute = ClockFormat.minutes(from: start)
        return Session(startMinute: startMinute, endMinute: startMinute + Int(timerElapsed / 60))
    }

    /// The running timer's block, when it belongs on `date`.
    func liveSession(on date: Date) -> Session? {
        guard let timerDay, ledger.calendar.isDate(date, inSameDayAs: timerDay) else { return nil }
        return liveSession
    }

    /// Hours worked on `date`, counting the running timer when it started that day.
    func workedHours(on date: Date) -> Double {
        let logged = ledger.day(on: date)?.workedHours ?? 0
        return logged + (liveSession(on: date) == nil ? 0 : timerElapsed / 3600)
    }

    var today: TodayStatus {
        let log = ledger.day(on: now)
        let owed = log?.expectedHours(dailyTarget: dailyTarget) ?? dailyTarget
        var worked = log?.workedHours ?? 0
        var reachedAt: Date?

        if let start = timerStartTime, liveSession(on: now) != nil {
            let neededFromTimer = owed - worked
            if neededFromTimer > 0 {
                reachedAt = start.addingTimeInterval(neededFromTimer * 3600)
            }
            worked += timerElapsed / 3600
        }

        return TodayStatus(workedHours: worked, owedHours: owed, targetReachedAt: reachedAt)
    }

    private func startTimerTick() {
        timerTask?.cancel()
        timerTask = Task { [weak self] in
            while !Task.isCancelled {
                try? await Task.sleep(for: .seconds(1))
                guard let self, let start = self.timerStartTime else { break }
                self.timerElapsed = Date.now.timeIntervalSince(start)
            }
        }
    }

    private func restoreTimer() {
        if let savedStart = timerStore.restore() {
            timerIsRunning = true
            timerStartTime = savedStart
            timerElapsed = Date.now.timeIntervalSince(savedStart)
            startTimerTick()
        }
    }

    // MARK: - Entry CRUD

    /// Returns false, and leaves the entries as they were, when nothing could be saved.
    @discardableResult
    func addEntry(_ entry: TimeEntry) -> Bool {
        entries.append(entry)
        guard storage.saveEntries(entries) else {
            entries.removeLast()
            return false
        }
        rebuildLedger()
        return true
    }

    @discardableResult
    func addManualEntry(startTime: String, endTime: String, note: String, isOffDay: Bool) -> Bool {
        let entry = TimeEntry(
            date: selectedDate,
            startTime: startTime,
            endTime: endTime,
            isOffDay: isOffDay,
            note: note
        )
        return addEntry(entry)
    }

    @discardableResult
    func deleteEntry(_ entry: TimeEntry) -> Bool {
        change(entry) { entries.remove(at: $0) }
    }

    @discardableResult
    func updateEntry(_ entry: TimeEntry) -> Bool {
        change(entry) { entries[$0] = entry }
    }

    /// Returns false, and leaves the entries as they were, when nothing could be saved.
    private func change(_ entry: TimeEntry, _ apply: (Int) -> Void) -> Bool {
        guard let index = entries.firstIndex(where: { $0.id == entry.id }) else {
            // Entries get new ids on every load.
            storage.report("Not saved: the time log was reloaded. Close this entry and open it again.", warning: true)
            return false
        }
        let backup = entries
        apply(index)
        guard storage.saveEntries(entries) else {
            entries = backup
            return false
        }
        rebuildLedger()
        return true
    }

    // MARK: - Navigation

    func goToToday() {
        now = .now
        selectedDate = now
    }

    func previousMonth() {
        if let newDate = Calendar.current.date(byAdding: .month, value: -1, to: selectedDate) {
            selectedDate = newDate
        }
    }

    func nextMonth() {
        if let newDate = Calendar.current.date(byAdding: .month, value: 1, to: selectedDate) {
            selectedDate = newDate
        }
    }

    var selectedDateIsToday: Bool {
        isToday(selectedDate)
    }

    func isToday(_ date: Date) -> Bool {
        ledger.calendar.isDate(date, inSameDayAs: now)
    }

    // MARK: - Export

    func exportData() -> String {
        var output = "TIME TRACKER EXPORT\n"
        output += String(repeating: "=", count: 50) + "\n\n"
        output += "Generated: \(DateFormatter.fullDate.string(from: .now))\n"
        output += "Total Balance: \(HoursFormatter.signedBalance(totalBalance))\n"
        output += "Days Worked: \(ledger.total.workedDays)\n\n"

        let entriesByDay = Dictionary(grouping: entries) { ledger.calendar.startOfDay(for: $0.date) }
        for day in ledger.days.reversed() {
            let dayEntries = entriesByDay[day.date] ?? []

            output += "\n\(DateFormatter.isoDate.string(from: day.date))"
            if day.isOffOnly {
                output += " [OFF DAY]"
            } else {
                let overtime = HoursFormatter.signedBalance(day.balance(dailyTarget: dailyTarget))
                output += " - \(String(format: "%.2f", day.workedHours))h (OT: \(overtime))"
            }
            output += "\n" + String(repeating: "-", count: 30) + "\n"

            for e in dayEntries {
                if e.isOffDay {
                    output += "  OFF DAY"
                } else {
                    output += "  \(e.startTime) - \(e.endTime) (\(e.duration))"
                }
                if !e.note.isEmpty {
                    output += " - \(e.note)"
                }
                output += "\n"
            }
        }
        return output
    }

    // MARK: - Derived State

    private func rebuildLedger() {
        let calendar = Calendar.isoWeek
        let entriesByDay = Dictionary(grouping: entries) { calendar.startOfDay(for: $0.date) }
        ledger = Ledger(
            days: entriesByDay.map { DayLog(date: $0.key, entries: $0.value) },
            dailyTarget: settings.dailyTargetHours,
            calendar: calendar
        )
        updateSelection()
    }

    private func updateSelection() {
        selectedDateString = DateFormatter.isoDate.string(from: selectedDate)
        selectedDayEntries = entries
            .filter { $0.dateString == selectedDateString }
            .sorted { ($0.session?.startMinute ?? 0) < ($1.session?.startMinute ?? 0) }
        selectedDay = ledger.day(on: selectedDate)
        week = ledger.week(containing: selectedDate)
        month = ledger.month(containing: selectedDate)
    }
}

// MARK: - Entries as ledger input

extension TimeEntry {
    /// The entry as a block on its day's timeline; nil when a time does not parse.
    var session: Session? {
        guard let start = ClockFormat.minutes(from: startTime),
              let end = ClockFormat.minutes(from: endTime) else { return nil }
        var session = Session(startMinute: start, endMinute: end, isOff: isOffDay)
        // A timer that ran for more than a day: the clock times leave out the whole days.
        let wholeDays = ((durationHours - session.durationHours) / 24).rounded()
        if wholeDays > 0 { session.endMinute += Int(wholeDays) * 1440 }
        return session
    }
}

extension DayLog {
    init(date: Date, entries: [TimeEntry]) {
        var worked = 0.0
        var offCredit = 0.0
        var hasWork = false
        var hasOff = false

        for entry in entries {
            if entry.isOffDay {
                offCredit += entry.effectiveDurationHours
                hasOff = true
            } else {
                worked += entry.effectiveDurationHours
                hasWork = true
            }
        }

        self.init(
            date: date,
            workedHours: worked,
            offCreditHours: offCredit,
            hasWork: hasWork,
            hasOff: hasOff,
            sessions: entries.compactMap(\.session)
        )
    }
}
