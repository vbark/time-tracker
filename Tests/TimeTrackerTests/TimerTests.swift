import Foundation
import Testing
@testable import TimeTracker

@MainActor
struct TimerTests {
    /// A view model whose timer started at noon today, or nil just after midnight and before
    /// noon, when that is not a time a timer can have started.
    private func running(_ box: Sandbox, minutesAgo: Double) -> TimeTrackerViewModel? {
        let start = Date.now.addingTimeInterval(-minutesAgo * 60)
        guard Calendar.current.isDate(start.addingTimeInterval(-7200), inSameDayAs: .now) else { return nil }
        TimerPersistenceService(defaults: box.settings.defaults).save(startTime: start)
        return TimeTrackerViewModel(settings: box.settings)
    }

    @Test func movingTheStartIsStoredAtOnceAndOnlyGoesBack() throws {
        try withSandbox { box in
            guard let vm = running(box, minutesAgo: 10), let start = vm.timerStartTime,
                  let range = vm.earlierTimerStarts else { return }
            let minute = ClockFormat.minutes(from: start)
            #expect(range == 0...minute)

            vm.moveTimerStart(toMinute: minute + 5)
            #expect(vm.timerStartTime == start, "not later")

            vm.moveTimerStart(toMinute: minute - 48)
            #expect(ClockFormat.minutes(from: vm.timerStartTime!) == minute - 48)
            #expect(vm.timerElapsed > 57 * 60)
            #expect(TimerPersistenceService(defaults: box.settings.defaults).restore() == vm.timerStartTime)
        }
    }

    @Test func aTimerFromYesterdayCannotBeMoved() throws {
        try withSandbox { box in
            TimerPersistenceService(defaults: box.settings.defaults).save(startTime: .now.addingTimeInterval(-86_400))
            #expect(TimeTrackerViewModel(settings: box.settings).earlierTimerStarts == nil)
        }
    }
}
