import Foundation
import Testing
@testable import TimeTracker

@MainActor
struct CSVTests {
    private func parse(_ text: String) throws -> [TimeEntry] { try CSVService.parse(Data(text.utf8)) }

    @Test(arguments: [
        "plain", "a, b", "say \"hi\"", "\"", "\"\"", "line one\nline two", "a\r\nb", " spaces ", "åäö 🎄", "",
        "ends with quote\"", ",", "\n",
    ])
    func notesSurviveRoundTrips(note: String) throws {
        let once = try CSVService.parse(CSVService.encode([entry(note), entry("next")]))
        let twice = try CSVService.parse(CSVService.encode(once))
        #expect(twice.map(\.note) == [note, "next"])
    }

    @Test func oddTimesAreKeptAsWritten() throws {
        let rows = try parse(Sandbox.header + "2026-11-02,\"08,30\",late,1e99:00,false,false,x\n")
        #expect(rows[0].startTime == "08,30" && rows[0].endTime == "late" && rows[0].duration == "1e99:00")
        #expect(rows[0].effectiveDurationHours == 0)
        let again = try CSVService.parse(CSVService.encode(rows))
        #expect(again[0].startTime == "08,30" && again[0].note == "x")
    }

    @Test func readsOlderAndForeignFiles() throws {
        let noNote = "date,start_time,end_time,duration,is_off_day,is_overtime_taken\r\n2026-11-02,09:00,10:00,01:00,False,True\r\n"
        let rows = try parse("\u{FEFF}" + noNote + "\r\n")
        #expect(rows.count == 1 && rows[0].isOvertimeTaken && rows[0].note.isEmpty)
        #expect(try parse("date,start_time,end_time,duration,is_off_day\n2026-11-02,09:00,10:00,01:00,true\n")[0].isOffDay)
        #expect(try parse(Sandbox.header).isEmpty)
        #expect(try parse(Sandbox.header + "2026-11-02,09:00,10:00,01:00,false").count == 1)
    }

    @Test(arguments: [
        "", "\n", "hello", "a,b,c,d,e\n1,2,3,4,5\n",
        Sandbox.header + "2026-11-02,09:00\n",
        Sandbox.header + "yesterday,09:00,10:00,01:00,false,false,\n",
        Sandbox.header + "2026-11-02,09:00,10:00,01:00,maybe,false,\n",
        Sandbox.header + "2026-11-02,09:00,10:00,01:00,false,false,a,b\n",
        Sandbox.header + "2026-11-02,09:00,10:00,01:00,false,false,\"open\n",
        Sandbox.header + "2026-11-02,09:00,10:00,01:00,false,false,\"a\"b\n",
        "date,start_time,end_time,duration,is_off_day,is_overtime_taken\n2026-11-02,09:00,10:00,01:00,false,false,lost\n",
    ])
    func refusesWhatItCouldNotWriteBack(text: String) {
        #expect(throws: CSVError.self) { try parse(text) }
    }
}
