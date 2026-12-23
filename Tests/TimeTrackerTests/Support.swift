import Foundation
@testable import TimeTracker

/// A time log in a folder of its own, with its own preferences.
@MainActor
final class Sandbox {
    let folder = FileManager.default.temporaryDirectory.appendingPathComponent("tt-\(UUID().uuidString)")
    let settings: AppSettings

    init() throws {
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        // A path as the name keeps the preferences file in this folder, not in ~/Library.
        let preferences = folder.appendingPathComponent("preferences").path
        settings = AppSettings(sandboxDirectory: folder, defaults: UserDefaults(suiteName: preferences)!)
    }

    func cleanUp() {
        setWritable(folder, true)
        try? FileManager.default.removeItem(at: folder)
    }

    var primary: URL { folder.appendingPathComponent("time_log.csv") }
    var backup: URL { settings.backupURL }

    nonisolated static let header = "date,start_time,end_time,duration,is_off_day,is_overtime_taken,note\n"

    nonisolated static func log(_ notes: String...) -> String {
        header + notes.enumerated()
            .map { "2026-11-\(String(format: "%02d", $0 + 2)),09:00,10:00,01:00,false,false,\($1)\n" }
            .joined()
    }

    func put(_ text: String, at url: URL, age: TimeInterval = 0) throws {
        try Data(text.utf8).write(to: url)
        try FileManager.default.setAttributes([.modificationDate: Date.now.addingTimeInterval(-age)], ofItemAtPath: url.path)
    }

    func text(_ url: URL) -> String { (try? String(contentsOf: url, encoding: .utf8)) ?? "missing" }

    func setWritable(_ url: URL, _ writable: Bool) {
        try? FileManager.default.setAttributes([.posixPermissions: writable ? 0o755 : 0o555], ofItemAtPath: url.path)
    }

    var history: [String: String] {
        let names = (try? FileManager.default.contentsOfDirectory(atPath: settings.historyDirectory.path)) ?? []
        return Dictionary(uniqueKeysWithValues: names.map {
            ($0, text(settings.historyDirectory.appendingPathComponent($0)))
        })
    }

    func kept(_ kind: String) -> [String] { history.filter { $0.key.hasPrefix(kind) }.map(\.value) }
}

@MainActor
func withSandbox(_ body: (Sandbox) throws -> Void) throws {
    let sandbox = try Sandbox()
    defer { sandbox.cleanUp() }
    try body(sandbox)
}

@MainActor
func entry(_ note: String, day: String = "2026-11-20") -> TimeEntry {
    TimeEntry(date: DateFormatter.isoDate.date(from: day)!, startTime: "09:00", endTime: "10:00", note: note)
}
