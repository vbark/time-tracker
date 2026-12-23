import Foundation
import Testing
import TimeTrackerLedger
@testable import TimeTracker

@MainActor
struct DateTests {
    /// Moves this process to a time zone the way the system does it, and back afterwards.
    /// Tests run on the main actor without suspending, so no other test sees it.
    private func inZone(_ name: String, _ body: () throws -> Void) rethrows {
        let previous = ProcessInfo.processInfo.environment["TZ"]
        setenv("TZ", name, 1)
        NSTimeZone.resetSystemTimeZone()
        defer {
            if let previous { setenv("TZ", previous, 1) } else { unsetenv("TZ") }
            NSTimeZone.resetSystemTimeZone()
        }
        try body()
    }

    private nonisolated func utc(_ text: String) -> Date { try! Date(text, strategy: .iso8601) }

    @Test(arguments: [("Europe/Stockholm", "Europe/London"), ("Europe/London", "Europe/Stockholm"),
                      ("Europe/Stockholm", "America/Los_Angeles"), ("Europe/Stockholm", "Asia/Tokyo")])
    func daysStayPutWhenTheTimeZoneChanges(from: String, to: String) throws {
        try withSandbox { box in
            try box.put(Sandbox.log("a", "b"), at: box.primary)
            inZone(from) {
                let vm = TimeTrackerViewModel(settings: box.settings)
                vm.selectedDate = DateFormatter.isoDate.date(from: "2026-11-03")!
                #expect(vm.selectedDayEntries.map(\.note) == ["b"])
                inZone(to) {
                    vm.timeZoneChanged()
                    #expect(DateFormatter.isoDate.string(from: vm.selectedDate) == "2026-11-03")
                    #expect(vm.selectedDayEntries.map(\.note) == ["b"] && vm.selectedDay?.workedHours == 1)
                    #expect(vm.ledger.days.count == 2)
                    #expect(vm.addManualEntry(startTime: "11:00", endTime: "12:00", note: "c", isOffDay: false))
                    #expect(box.text(box.primary).hasPrefix(Sandbox.log("a", "b")))
                    #expect(box.text(box.primary).contains("2026-11-03,11:00,12:00,01:00,false,false,c"))
                }
            }
        }
    }

    @Test func anOpenFormKeepsItsTimesWhenTheTimeZoneChanges() {
        inZone("Europe/Stockholm") {
            let draft = EntryDraft(startTime: "08:15", endTime: "12:30")
            inZone("America/New_York") {
                #expect(draft.startTime == "08:15" && draft.endTime == "12:30")
                #expect(draft == EntryDraft(startTime: "08:15", endTime: "12:30"))
            }
        }
    }

    @Test func aTimerOfMoreThanADayBlocksTheMorningItEndedOn() throws {
        try withSandbox { box in
            try inZone("Europe/Stockholm") {
                let long = TimeEntry(timerFrom: utc("2026-11-20T07:00:00Z"), to: utc("2026-11-21T08:00:00Z"))
                try box.put(String(decoding: CSVService.encode([long]), as: UTF8.self), at: box.primary)
                let ledger = TimeTrackerViewModel(settings: box.settings).ledger
                #expect(ledger.earliestStart(on: utc("2026-11-21T08:10:00Z"), before: 550) == 540)
                #expect(ledger.earliestStart(on: utc("2026-11-22T08:10:00Z"), before: 550) == 0)
            }
        }
    }

    @Test func timerLengthIsTheTimeThatPassed() {
        inZone("Europe/Stockholm") {
            func check(_ start: String, _ end: String, _ times: String, _ duration: String) {
                let entry = TimeEntry(timerFrom: utc(start), to: utc(end))
                #expect("\(entry.startTime)-\(entry.endTime)" == times && entry.duration == duration)
            }
            // Counted in clock minutes, as before.
            check("2026-11-20T07:00:59Z", "2026-11-20T08:00:01Z", "08:00-09:00", "01:00")
            check("2026-11-20T21:30:00Z", "2026-11-21T00:15:00Z", "22:30-01:15", "02:45")
            // Clocks go back, then forward.
            check("2026-10-25T00:30:00Z", "2026-10-25T01:45:00Z", "02:30-02:45", "01:15")
            check("2026-03-29T00:30:00Z", "2026-03-29T01:30:00Z", "01:30-03:30", "01:00")
            // Left running for more than a day.
            check("2026-11-20T07:00:00Z", "2026-11-21T08:00:00Z", "08:00-09:00", "25:00")
            #expect(TimeEntry(timerFrom: utc("2026-11-20T07:00:00Z"), to: utc("2026-11-21T08:00:00Z")).effectiveDurationHours == 25)
        }
    }
}
