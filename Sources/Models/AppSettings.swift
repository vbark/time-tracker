import SwiftUI

@Observable
@MainActor
final class AppSettings {
    /// Where preferences and the running timer are kept.
    @ObservationIgnored let defaults: UserDefaults
    /// When set, the time log, its backup, its history and the preferences above are all
    /// separate from the real ones.
    @ObservationIgnored let sandboxDirectory: URL?

    @ObservationIgnored @AppStorage var dailyTargetHours: Double
    @ObservationIgnored @AppStorage var csvFilePath: String
    @ObservationIgnored @AppStorage("showMenuBarExtra") var showMenuBarExtra: Bool = true

    var weeklyTargetHours: Double { dailyTargetHours * 5 }

    init(sandboxDirectory: URL?, defaults: UserDefaults) {
        self.sandboxDirectory = sandboxDirectory
        self.defaults = defaults
        _dailyTargetHours = AppStorage(wrappedValue: 8.0, "dailyTargetHours", store: defaults)
        _csvFilePath = AppStorage(wrappedValue: "", "csvFilePath", store: defaults)
    }

    /// The real log, or the folder in `TIMETRACKER_DATA_DIR` for development.
    convenience init() {
        let path = ProcessInfo.processInfo.environment["TIMETRACKER_DATA_DIR"] ?? ""
        if path.isEmpty {
            self.init(sandboxDirectory: nil, defaults: .standard)
        } else {
            self.init(
                sandboxDirectory: URL(fileURLWithPath: path, isDirectory: true),
                defaults: UserDefaults(suiteName: "com.victor.timetracker.dev") ?? .standard
            )
        }
    }

    // MARK: - Files

    var resolvedCSVURL: URL { csvURL(forPath: csvFilePath) }

    /// The primary file for a stored path. An empty path is the default location.
    func csvURL(forPath path: String) -> URL {
        if !path.isEmpty { return URL(fileURLWithPath: path) }
        let folder = sandboxDirectory ?? FileManager.default.homeDirectoryForCurrentUser
            .appendingPathComponent("Library/Mobile Documents/com~apple~CloudDocs/TimeTracker")
        return folder.appendingPathComponent("time_log.csv")
    }

    var backupURL: URL { supportDirectory.appendingPathComponent("time_log_backup.csv") }
    var historyDirectory: URL { supportDirectory.appendingPathComponent("history") }

    private var supportDirectory: URL {
        sandboxDirectory ?? FileManager.default
            .urls(for: .applicationSupportDirectory, in: .userDomainMask).first!
            .appendingPathComponent("TimeTracker")
    }

    /// The primary file the backup was last written from. Nil before that was recorded;
    /// empty while the backup is being replaced with another log.
    var backupSourcePath: String? {
        get { defaults.string(forKey: "backupSourcePath") }
        set { defaults.set(newValue, forKey: "backupSourcePath") }
    }
}
