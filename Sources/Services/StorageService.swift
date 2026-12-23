import Foundation

/// Coordinates reading/writing between iCloud Drive primary file and local backup.
/// Mirrors the Python app's dual-storage pattern: always write to both, load from newest.
///
/// Nothing is replaced unless its contents are known. The primary is only written over when
/// it still holds what was last read or written here, and a file that holds something other
/// than the current log is copied to the history folder first.
@Observable
@MainActor
final class StorageService {
    private(set) var statusMessage = "Initializing..."
    private(set) var hasWarning = false

    /// True after a load in which the files exist but none could be read.
    private var loadFailed = false
    /// The current log as it is on disk, for the day's copy. Nil when it has no entries.
    private var current: Data?
    /// The primary's bytes as last read or written. Nil when there was no readable file.
    private var primarySeen: Data?
    /// The primary holds something other than the loaded log.
    private var primaryDiffers = false
    /// The backup's bytes, when they are known to hold the current log.
    private var backupSeen: Data?

    private let settings: AppSettings
    private static let dailyCopiesKept = 60

    init(settings: AppSettings) {
        self.settings = settings
    }

    // MARK: - Paths

    var primaryURL: URL { settings.resolvedCSVURL }
    var backupURL: URL { settings.backupURL }

    private var isSingleFile: Bool {
        primaryURL.resolvingSymlinksInPath().path == backupURL.resolvingSymlinksInPath().path
    }

    // MARK: - Loading

    private struct LogFile {
        var modified: Date
        var data: Data?
        var entries: [TimeEntry]?
        var problem = ""

        func holds(_ other: [TimeEntry]) -> Bool {
            guard let entries, entries.count == other.count else { return false }
            return zip(entries, other).allSatisfy { $0.hasSameContent(as: $1) }
        }
    }

    /// Nil when there is no file.
    private func read(_ url: URL) -> LogFile? {
        guard FileManager.default.fileExists(atPath: url.path) else { return nil }
        let attributes = try? FileManager.default.attributesOfItem(atPath: url.path)
        var file = LogFile(modified: attributes?[.modificationDate] as? Date ?? .distantPast)
        do {
            let data = try Data(contentsOf: url)
            file.data = data
            file.entries = try CSVService.parse(data)
        } catch {
            file.problem = error.localizedDescription
        }
        return file
    }

    /// Load entries from the newest readable file. A file without entries never wins over one
    /// that has some, and a backup of another log is not considered.
    func loadEntries(preferPrimary: Bool = false) -> [TimeEntry] {
        for url in [primaryURL, backupURL] {
            try? FileManager.default.createDirectory(
                at: url.deletingLastPathComponent(), withIntermediateDirectories: true
            )
        }

        let primary = read(primaryURL)
        let backup = isSingleFile ? nil : read(backupURL)
        // A backup from before its source was recorded belongs to the file in use now.
        if isSingleFile || (backup != nil && settings.backupSourcePath == nil) {
            settings.backupSourcePath = primaryURL.path
        }
        let ownBackup = settings.backupSourcePath == primaryURL.path ? backup : nil

        // A change made outside the app is newer than the backup whatever its date says:
        // iCloud Drive delivers files with the date they were saved on the other Mac.
        let changedOutside = primarySeen != nil && primary?.data != primarySeen
            && primary?.entries?.isEmpty == false

        primarySeen = primary?.data
        primaryDiffers = false
        backupSeen = nil
        current = nil
        loadFailed = false

        guard primary != nil || ownBackup != nil else {
            report("No data file found. Add an entry to get started.", warning: false)
            return []
        }

        let readable = [primary, ownBackup].compactMap { $0 }.filter { $0.entries != nil }
        let best = (preferPrimary || changedOutside) && primary?.entries != nil ? primary : readable.max {
            ($0.entries!.isEmpty ? 0 : 1, $0.modified) < ($1.entries!.isEmpty ? 0 : 1, $1.modified)
        }
        guard let best, let entries = best.entries else {
            loadFailed = true
            let problem = (primary ?? ownBackup)?.problem ?? ""
            report("The time log could not be read: \(problem).", warning: true)
            return []
        }

        current = entries.isEmpty ? nil : best.data
        let primaryHolds = primary?.holds(entries) ?? false
        let backupHolds = ownBackup?.holds(entries) ?? false
        primaryDiffers = primary != nil && !primaryHolds
        if backupHolds { backupSeen = ownBackup?.data }

        if isSingleFile {
            report("Using local storage.", warning: false)
        } else if primaryHolds {
            if backupHolds {
                report("Synced to primary and backup.", warning: false)
            } else if !writeBackup(CSVService.encode(entries)) {
                report("Loaded from primary. The backup could not be updated.", warning: true)
            } else if let ownBackup, ownBackup.entries == nil {
                report("The backup was damaged and has been replaced. The old one is in the history folder.", warning: true)
            } else if ownBackup != nil {
                report("Loaded from primary, which differed from the backup. The old backup is in the history folder.", warning: true)
            } else {
                report("Loaded from primary. Backup synced.", warning: false)
            }
        } else if let primary {
            let reason = primary.entries == nil ? "could not be read: \(primary.problem)" : "is older or empty"
            report(
                "Loaded from backup. The primary file \(reason). It is copied to the history folder before it is replaced.",
                warning: true
            )
        } else {
            report("Loaded from backup. The primary file is missing.", warning: true)
        }
        return entries
    }

    // MARK: - Saving

    /// Persist entries to both primary and backup locations.
    /// Returns true if at least one write succeeded.
    @discardableResult
    func saveEntries(_ entries: [TimeEntry]) -> Bool {
        // After a failed read the app holds none of the log. Saving now would replace
        // every entry on disk with the one being added, so it is refused.
        guard !loadFailed else {
            report("Not saved: the time log could not be read. Check the file, then reload.", warning: true)
            return false
        }

        let data = CSVService.encode(entries)
        historyFailed = false
        replacedBackup = false
        let primary = writePrimary(data)
        if primary == .changedOnDisk {
            report("Not saved: the time log was changed outside the app. Reload, then try again.", warning: true)
            return false
        }
        keepDailyCopy()
        let backupSaved = !isSingleFile && writeBackup(data)
        if primary == .written || backupSaved { current = entries.isEmpty ? nil : data }

        switch (primary == .written, backupSaved) {
        case (false, false):
            report("Not saved: the time log could not be written.", warning: true)
            return false
        case (false, true):
            report("Primary unavailable. Saved to backup only.", warning: true)
        case (true, false) where !isSingleFile:
            report("Saved to primary. Backup sync failed.", warning: true)
        case (true, _):
            if historyFailed {
                report("Saved, but today's copy could not be added to the history folder.", warning: true)
            } else if replacedBackup {
                report("Saved. The backup had been changed outside the app, and that version is in the history folder.", warning: true)
            } else {
                report(isSingleFile ? "Using local storage." : "Synced to primary and backup.", warning: false)
            }
        }
        return true
    }

    private enum PrimaryWrite { case written, changedOnDisk, failed }

    /// Checks and replaces the primary in one coordinated step, so iCloud Drive cannot bring
    /// in another version between the two.
    private func writePrimary(_ data: Data) -> PrimaryWrite {
        var outcome = PrimaryWrite.failed
        NSFileCoordinator().coordinate(writingItemAt: primaryURL, options: .forReplacing, error: nil) { url in
            outcome = replacePrimary(at: url, with: data)
        }
        return outcome
    }

    private func replacePrimary(at url: URL, with data: Data) -> PrimaryWrite {
        if FileManager.default.fileExists(atPath: url.path) {
            // A file that is there but cannot be read is left alone.
            guard let found = try? Data(contentsOf: url) else { return .failed }
            guard found == primarySeen else { return .changedOnDisk }
            if primaryDiffers {
                guard setAside(found, as: "replaced_primary") else { return .failed }
            }
        }
        keepDailyCopy()
        guard write(data, to: url) else { return .failed }
        primarySeen = data
        primaryDiffers = false
        return .written
    }

    private func writeBackup(_ data: Data) -> Bool {
        if FileManager.default.fileExists(atPath: backupURL.path) {
            guard let found = try? Data(contentsOf: backupURL) else { return false }
            if found != backupSeen {
                guard setAside(found, as: "replaced_backup") else { return false }
                replacedBackup = true
            }
        }
        // While the contents change hands the backup belongs to no log, so an interruption
        // here cannot leave it standing in for the wrong one.
        if settings.backupSourcePath != primaryURL.path { settings.backupSourcePath = "" }
        guard write(data, to: backupURL) else { return false }
        settings.backupSourcePath = primaryURL.path
        backupSeen = data
        return true
    }

    private func write(_ data: Data, to url: URL) -> Bool {
        do {
            try FileManager.default.createDirectory(
                at: url.deletingLastPathComponent(), withIntermediateDirectories: true
            )
            try data.write(to: url, options: .atomic)
            return true
        } catch {
            return false
        }
    }

    // MARK: - History

    private var historyFailed = false
    /// The last backup write replaced something this app had not put there.
    private var replacedBackup = false

    /// Keeps the log as it was before the day's first change, whichever file it came from.
    private func keepDailyCopy() {
        guard let current else { return }
        let folder = settings.historyDirectory
        let name = Self.dailyName(DateFormatter.isoDate.string(from: .now))
        if FileManager.default.fileExists(atPath: folder.appendingPathComponent(name).path) { return }
        guard addToHistory(current, name: name) else {
            historyFailed = true
            return
        }

        let copies = ((try? FileManager.default.contentsOfDirectory(
            at: folder, includingPropertiesForKeys: [.isRegularFileKey]
        )) ?? []).filter(isDailyCopy).sorted { $0.lastPathComponent < $1.lastPathComponent }
        for old in copies.dropLast(Self.dailyCopiesKept) {
            try? FileManager.default.removeItem(at: old)
        }
    }

    private static func dailyName(_ day: String) -> String { "time_log_\(day).csv" }

    /// Only files this app named, and never the one in use, may be pruned.
    private func isDailyCopy(_ url: URL) -> Bool {
        guard (try? url.resourceValues(forKeys: [.isRegularFileKey]))?.isRegularFile == true,
              url.resolvingSymlinksInPath().path != primaryURL.resolvingSymlinksInPath().path else { return false }
        let day = String(url.deletingPathExtension().lastPathComponent.dropFirst("time_log_".count))
        guard let date = DateFormatter.isoDate.date(from: day) else { return false }
        return url.lastPathComponent == Self.dailyName(DateFormatter.isoDate.string(from: date))
    }

    /// Keeps a log that the day's copy may not hold. These are never pruned.
    private func setAside(_ data: Data, as kind: String) -> Bool {
        let time = Date.now.formatted(.verbatim(
            "\(year: .defaultDigits)-\(month: .twoDigits)-\(day: .twoDigits)_\(hour: .twoDigits(clock: .twentyFourHour, hourCycle: .zeroBased))\(minute: .twoDigits)\(second: .twoDigits)",
            timeZone: .current, calendar: Calendar(identifier: .gregorian)
        ))
        return addToHistory(data, name: "\(kind)_\(time)_\(UUID().uuidString.prefix(4)).csv")
    }

    /// Writes beside the final name and moves into place, so a copy is whole or absent and
    /// never replaces another.
    private func addToHistory(_ data: Data, name: String) -> Bool {
        let target = settings.historyDirectory.appendingPathComponent(name)
        let partial = target.appendingPathExtension("partial")
        guard write(data, to: partial) else { return false }
        do {
            try FileManager.default.moveItem(at: partial, to: target)
            return true
        } catch {
            try? FileManager.default.removeItem(at: partial)
            return false
        }
    }

    // MARK: - File Management

    /// Switches to another primary file and returns its entries. An empty path is the default
    /// location; if nothing is there yet, the current entries are carried over to it.
    /// Returns nil, with nothing changed, when the file cannot be used.
    func switchPrimary(to path: String, carrying entries: [TimeEntry]) -> [TimeEntry]? {
        let url = settings.csvURL(forPath: path)
        let resolved = url.resolvingSymlinksInPath().path
        if resolved == backupURL.resolvingSymlinksInPath().path {
            report("That file was not used: it is the app's own backup.", warning: true)
            return nil
        }
        guard settings.isAllowed(url) else {
            report("That file was not used: it is outside TIMETRACKER_DATA_DIR.", warning: true)
            return nil
        }
        if let file = read(url) {
            guard file.entries != nil, let data = file.data else {
                report("That file was not used: \(file.problem).", warning: true)
                return nil
            }
            // Today's copy may already hold the log being left.
            guard setAside(data, as: "opened_log") else {
                report("The file was not changed: no copy of it could be kept in the history folder.", warning: true)
                return nil
            }
        } else {
            guard !loadFailed, create(url, with: CSVService.encode(entries)) else {
                report("The file was not changed: nothing could be saved in the new location. Try again.", warning: true)
                return nil
            }
        }
        settings.csvFilePath = path
        return loadEntries(preferPrimary: true)
    }

    /// Writes a new file, unless one has appeared there in the meantime.
    private func create(_ url: URL, with data: Data) -> Bool {
        var created = false
        NSFileCoordinator().coordinate(writingItemAt: url, options: .forReplacing, error: nil) { url in
            created = !FileManager.default.fileExists(atPath: url.path) && write(data, to: url)
        }
        return created
    }

    // MARK: - Status

    func report(_ message: String, warning: Bool) {
        statusMessage = message
        hasWarning = warning
    }
}

private extension TimeEntry {
    /// Equal in everything that is stored. Ids are made up on load, so they never match.
    func hasSameContent(as other: TimeEntry) -> Bool {
        dateString == other.dateString
            && startTime == other.startTime
            && endTime == other.endTime
            && duration == other.duration
            && isOffDay == other.isOffDay
            && isOvertimeTaken == other.isOvertimeTaken
            && note == other.note
    }
}
