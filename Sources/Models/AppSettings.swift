import SwiftUI

@Observable
@MainActor
final class AppSettings {
    @ObservationIgnored @AppStorage("dailyTargetHours") var dailyTargetHours: Double = 8.0
    @ObservationIgnored @AppStorage("csvFilePath") var csvFilePath: String = ""
    @ObservationIgnored @AppStorage("showMenuBarExtra") var showMenuBarExtra: Bool = true

    var weeklyTargetHours: Double { dailyTargetHours * 5 }

    var resolvedCSVURL: URL {
        if let sandbox = Self.sandboxDirectory {
            return sandbox.appendingPathComponent("time_log.csv")
        }
        if !csvFilePath.isEmpty {
            return URL(fileURLWithPath: csvFilePath)
        }
        return Self.defaultiCloudURL ?? Self.localBackupURL
    }

    /// Development override. When `TIMETRACKER_DATA_DIR` is set, the primary file and
    /// the backup both live in that directory, so a dev build never reads or writes
    /// the real time log.
    static var sandboxDirectory: URL? {
        guard let path = ProcessInfo.processInfo.environment["TIMETRACKER_DATA_DIR"],
              !path.isEmpty else { return nil }
        return URL(fileURLWithPath: path, isDirectory: true)
    }

    static var defaultiCloudURL: URL? {
        let home = FileManager.default.homeDirectoryForCurrentUser
        let iCloudDir = home
            .appendingPathComponent("Library/Mobile Documents/com~apple~CloudDocs/TimeTracker")
        return iCloudDir.appendingPathComponent("time_log.csv")
    }

    static var localBackupURL: URL {
        if let sandbox = sandboxDirectory {
            return sandbox.appendingPathComponent("time_log_backup.csv")
        }
        let appSupport = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first!
        let dir = appSupport.appendingPathComponent("TimeTracker")
        return dir.appendingPathComponent("time_log_backup.csv")
    }
}
