import Foundation

/// Coordinates reading/writing between iCloud Drive primary file and local backup.
/// Mirrors the Python app's dual-storage pattern: always write to both, load from newest.
@Observable
@MainActor
final class StorageService {
    private(set) var statusMessage = "Initializing..."
    private(set) var hasWarning = false
    /// True after a load in which the files exist but none could be read.
    private var loadFailed = false

    private let settings: AppSettings

    init(settings: AppSettings) {
        self.settings = settings
    }

    // MARK: - Paths

    var primaryURL: URL { settings.resolvedCSVURL }
    var backupURL: URL { AppSettings.localBackupURL }

    // MARK: - Loading

    /// Load entries from the best available source (newest of primary/backup).
    /// If that file cannot be read, the other one is tried before giving up.
    func loadEntries() -> [TimeEntry] {
        ensureDirectories()

        let candidates: [(url: URL, mod: Date)] = [primaryURL, backupURL].compactMap { url in
            guard FileManager.default.fileExists(atPath: url.path) else { return nil }
            let attrs = try? FileManager.default.attributesOfItem(atPath: url.path)
            let mod = attrs?[.modificationDate] as? Date ?? .distantPast
            return (url, mod)
        }

        // Pick most recently modified file
        guard let best = candidates.max(by: { $0.mod < $1.mod }) else {
            statusMessage = "No data file found. Add an entry to get started."
            hasWarning = false
            loadFailed = false
            return []
        }

        var readError: Error?
        for url in [best.url] + candidates.map(\.url).filter({ $0 != best.url }) {
            let entries: [TimeEntry]
            do {
                entries = try CSVService.readEntries(from: url)
            } catch {
                readError = readError ?? error
                continue
            }

            loadFailed = false
            hasWarning = false
            if primaryURL == backupURL {
                statusMessage = "Using local storage."
            } else if url == primaryURL {
                if readError == nil {
                    // Sync to the other file
                    try? CSVService.writeEntries(entries, to: backupURL)
                    statusMessage = "Loaded from primary. Backup synced."
                } else {
                    statusMessage = "The backup could not be read. Loaded from primary."
                    hasWarning = true
                }
            } else if readError != nil {
                statusMessage = "The primary file could not be read. Loaded from backup."
                hasWarning = true
            } else if primaryHolds(entries) {
                // Every save writes the primary first and the backup right after, so the
                // backup is usually the newer file by a moment. That is only worth a
                // warning when the two actually differ.
                statusMessage = "Synced to primary and backup."
            } else {
                statusMessage = "Loaded from backup (primary unavailable or older)."
                hasWarning = true
            }
            return entries
        }

        statusMessage = "Failed to read data: \(readError?.localizedDescription ?? "unknown error")"
        hasWarning = true
        loadFailed = true
        return []
    }

    /// Persist entries to both primary and backup locations.
    /// Returns true if at least one write succeeded.
    @discardableResult
    func saveEntries(_ entries: [TimeEntry]) -> Bool {
        // After a failed read the app holds none of the log. Saving now would replace
        // every entry on disk with the one being added, so it is refused.
        guard !loadFailed else {
            statusMessage = "Not saved: the time log could not be read. Check the file, then reload."
            hasWarning = true
            return false
        }

        var primaryOK = true
        var backupOK = true

        do {
            try CSVService.writeEntries(entries, to: primaryURL)
        } catch {
            primaryOK = false
        }

        if primaryURL != backupURL {
            do {
                try CSVService.writeEntries(entries, to: backupURL)
            } catch {
                backupOK = false
            }
        }

        if !primaryOK && !backupOK {
            statusMessage = "Failed to save to both locations."
            hasWarning = true
            return false
        }
        if !primaryOK {
            statusMessage = "Primary unavailable. Saved to backup only."
            hasWarning = true
            return true
        }
        if !backupOK {
            statusMessage = "Saved to primary. Backup sync failed."
            hasWarning = true
            return true
        }

        if primaryURL == backupURL {
            statusMessage = "Using local storage."
        } else {
            statusMessage = "Synced to primary and backup."
        }
        hasWarning = false
        return true
    }

    // MARK: - File Management

    /// Update primary file path and reload.
    func setPrimaryPath(_ path: String) {
        settings.csvFilePath = path
    }

    /// Reset to default iCloud Drive path.
    func resetToDefault() {
        settings.csvFilePath = ""
    }

    // MARK: - Private

    /// Whether the primary file parses to the same entries, whatever its line endings
    /// or quoting. False when it is missing or unreadable.
    private func primaryHolds(_ entries: [TimeEntry]) -> Bool {
        guard let primary = try? CSVService.readEntries(from: primaryURL),
              primary.count == entries.count else { return false }
        return zip(primary, entries).allSatisfy { $0.hasSameContent(as: $1) }
    }

    private func ensureDirectories() {
        let fm = FileManager.default
        for url in [primaryURL, backupURL] {
            let dir = url.deletingLastPathComponent()
            try? fm.createDirectory(at: dir, withIntermediateDirectories: true)
        }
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
