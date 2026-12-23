import Foundation
import Testing
@testable import TimeTracker

@MainActor
struct StorageTests {
    @Test func savesToBothAndLoadsBack() throws {
        try withSandbox { box in
            let storage = StorageService(settings: box.settings)
            #expect(storage.loadEntries().isEmpty && !storage.hasWarning)
            #expect(storage.saveEntries([entry("a")]))
            #expect(box.text(box.primary) == box.text(box.backup))
            #expect(StorageService(settings: box.settings).loadEntries().map(\.note) == ["a"])
        }
    }

    // MARK: Damaged files

    @Test(arguments: ["", "garbage", Sandbox.header + "2026-11-02,09:00\n"])
    func damagedNewerPrimaryNeverReplacesTheBackup(damage: String) throws {
        try withSandbox { box in
            try box.put(Sandbox.log("a", "b"), at: box.backup, age: 100)
            try box.put(damage, at: box.primary)
            let storage = StorageService(settings: box.settings)
            let loaded = storage.loadEntries()
            #expect(loaded.map(\.note) == ["a", "b"] && storage.hasWarning)
            #expect(box.text(box.backup) == Sandbox.log("a", "b"))

            #expect(storage.saveEntries(loaded + [entry("c")]))
            #expect(box.kept("replaced_primary") == [damage], "the damaged file is kept")
            #expect(box.kept("time_log_") == [Sandbox.log("a", "b")], "and does not take the day's copy")
        }
    }

    @Test func emptyNewerPrimaryDoesNotWin() throws {
        try withSandbox { box in
            try box.put(Sandbox.log("a"), at: box.backup, age: 100)
            try box.put(Sandbox.header, at: box.primary)
            let storage = StorageService(settings: box.settings)
            #expect(storage.loadEntries().count == 1 && storage.hasWarning)
        }
    }

    @Test func damagedBackupIsKeptAndReplaced() throws {
        try withSandbox { box in
            try box.put(Sandbox.log("a"), at: box.primary, age: 100)
            try box.put("garbage", at: box.backup)
            let storage = StorageService(settings: box.settings)
            #expect(storage.loadEntries().count == 1 && storage.hasWarning)
            #expect(box.kept("replaced_backup") == ["garbage"])
            #expect(box.text(box.backup) == Sandbox.log("a"))
        }
    }

    @Test func nothingIsSavedWhenNoFileCouldBeRead() throws {
        try withSandbox { box in
            try box.put("garbage", at: box.primary)
            let storage = StorageService(settings: box.settings)
            #expect(storage.loadEntries().isEmpty)
            #expect(!storage.saveEntries([entry("a")]))
            #expect(box.text(box.primary) == "garbage" && box.text(box.backup) == "missing")
        }
    }

    // MARK: Differing files

    @Test func differingBackupIsKeptBeforeALoadReplacesIt() throws {
        try withSandbox { box in
            try box.put(Sandbox.log("old"), at: box.backup, age: 100)
            try box.put(Sandbox.log("new"), at: box.primary)
            let storage = StorageService(settings: box.settings)
            #expect(storage.loadEntries().map(\.note) == ["new"] && storage.hasWarning)
            #expect(box.kept("replaced_backup") == [Sandbox.log("old")])
            #expect(box.text(box.backup) == Sandbox.log("new"))
        }
    }

    @Test func differingPrimaryIsKeptBeforeASaveReplacesIt() throws {
        try withSandbox { box in
            try box.put(Sandbox.log("old"), at: box.primary, age: 100)
            try box.put(Sandbox.log("new"), at: box.backup)
            let storage = StorageService(settings: box.settings)
            let loaded = storage.loadEntries()
            #expect(loaded.map(\.note) == ["new"] && box.text(box.primary) == Sandbox.log("old"))
            #expect(storage.saveEntries(loaded))
            #expect(box.kept("replaced_primary") == [Sandbox.log("old")])
        }
    }

    // MARK: Changes from outside

    @Test func refusesToSaveOverAnOutsideChange() throws {
        try withSandbox { box in
            try box.put(Sandbox.log("a"), at: box.primary)
            let storage = StorageService(settings: box.settings)
            let loaded = storage.loadEntries()
            // Same modification date, so only the contents tell.
            let date = try FileManager.default.attributesOfItem(atPath: box.primary.path)[.modificationDate]!
            try box.put(Sandbox.log("a", "outside"), at: box.primary)
            try FileManager.default.setAttributes([.modificationDate: date], ofItemAtPath: box.primary.path)

            #expect(!storage.saveEntries(loaded + [entry("mine")]) && storage.hasWarning)
            #expect(box.text(box.primary) == Sandbox.log("a", "outside"))
            #expect(box.text(box.backup) == Sandbox.log("a"), "the backup is not touched either")

            #expect(storage.saveEntries(storage.loadEntries() + [entry("mine")]))
            #expect(storage.loadEntries().map(\.note) == ["a", "outside", "mine"])
        }
    }

    @Test func anOutsideChangeWithAnOlderDateIsLoaded() throws {
        try withSandbox { box in
            let storage = StorageService(settings: box.settings)
            _ = storage.loadEntries()
            storage.saveEntries([entry("a")])
            try box.put(Sandbox.log("a", "other mac"), at: box.primary, age: 600)
            #expect(storage.loadEntries().map(\.note) == ["a", "other mac"])
            #expect(storage.hasWarning && box.kept("replaced_backup").count == 1, "and says what it replaced")
        }
    }

    @Test func recreatesAMissingPrimary() throws {
        try withSandbox { box in
            try box.put(Sandbox.log("a"), at: box.primary)
            let storage = StorageService(settings: box.settings)
            let loaded = storage.loadEntries()
            try FileManager.default.removeItem(at: box.primary)
            #expect(storage.saveEntries(loaded) && box.text(box.primary) == Sandbox.log("a"))
        }
    }

    // MARK: Failed writes

    @Test func aFailedWriteToASingleFileIsAFailure() throws {
        try withSandbox { box in
            box.settings.csvFilePath = box.backup.path
            let storage = StorageService(settings: box.settings)
            _ = storage.loadEntries()
            box.setWritable(box.folder, false)
            #expect(!storage.saveEntries([entry("a")]) && storage.hasWarning)
        }
    }

    @Test func savesToTheBackupWhenThePrimaryCannotBeWritten() throws {
        try withSandbox { box in
            let locked = box.folder.appendingPathComponent("locked")
            try FileManager.default.createDirectory(at: locked, withIntermediateDirectories: true)
            box.settings.csvFilePath = locked.appendingPathComponent("log.csv").path
            box.setWritable(locked, false)
            let storage = StorageService(settings: box.settings)
            _ = storage.loadEntries()
            #expect(storage.saveEntries([entry("a")]) && storage.hasWarning)
            #expect(try CSVService.parse(Data(contentsOf: box.backup)).count == 1)
            box.setWritable(locked, true)
        }
    }

    @Test func aFileThatCannotBeKeptIsNotReplaced() throws {
        try withSandbox { box in
            try box.put(Sandbox.log("a"), at: box.primary)
            try box.put("garbage", at: box.backup, age: 100)
            // A file where the history folder should be.
            try box.put("", at: box.settings.historyDirectory)
            let storage = StorageService(settings: box.settings)
            #expect(storage.loadEntries().count == 1 && storage.hasWarning)
            #expect(box.text(box.backup) == "garbage")
        }
    }

    // MARK: History

    @Test func keepsTheLogAsItWasBeforeTheFirstChangeOfTheDay() throws {
        try withSandbox { box in
            try box.put(Sandbox.log("a"), at: box.primary)
            let storage = StorageService(settings: box.settings)
            let loaded = storage.loadEntries()
            storage.saveEntries(loaded + [entry("b")])
            storage.saveEntries([])
            #expect(box.kept("time_log_") == [Sandbox.log("a")])
        }
    }

    @Test func deletingTheOnlyEntryLeavesACopyWhenThePrimaryIsMissing() throws {
        try withSandbox { box in
            try box.put(Sandbox.log("only"), at: box.backup)
            let vm = TimeTrackerViewModel(settings: box.settings)
            #expect(vm.deleteEntry(vm.entries[0]))
            #expect(box.kept("time_log_") == [Sandbox.log("only")])
        }
    }

    @Test func prunesOnlyOldDailyCopies() throws {
        try withSandbox { box in
            try FileManager.default.createDirectory(at: box.settings.historyDirectory, withIntermediateDirectories: true)
            for n in 0..<65 {
                let day = Date(timeIntervalSince1970: 1_600_000_000 + Double(n) * 86_400)
                let name = "time_log_\(DateFormatter.isoDate.string(from: day)).csv"
                try box.put("old", at: box.settings.historyDirectory.appendingPathComponent(name))
            }
            let mine = box.settings.historyDirectory.appendingPathComponent("time_log_0000_manual")
            try FileManager.default.createDirectory(at: mine, withIntermediateDirectories: true)
            try box.put("mine", at: box.settings.historyDirectory.appendingPathComponent("time_log_2020-01-01 copy.csv"))
            try box.put("mine", at: box.settings.historyDirectory.appendingPathComponent("replaced_primary_x.csv"))
            try box.put(Sandbox.log("a"), at: box.primary)
            let storage = StorageService(settings: box.settings)
            storage.saveEntries(storage.loadEntries())
            #expect(box.kept("time_log_").filter { $0 == "old" }.count == 59)
            #expect(box.kept("time_log_").contains(Sandbox.log("a")))
            #expect(FileManager.default.fileExists(atPath: mine.path) && box.kept("time_log_2020-01-01 copy") == ["mine"])
            #expect(box.kept("replaced_primary") == ["mine"])
        }
    }

    // MARK: Switching file

    @Test func aChosenOlderFileWinsAndTheOldBackupIsKept() throws {
        try withSandbox { box in
            try box.put(Sandbox.log("work"), at: box.primary)
            let other = box.folder.appendingPathComponent("other.csv")
            try box.put(Sandbox.log("other"), at: other, age: 10_000)
            let storage = StorageService(settings: box.settings)
            let loaded = storage.loadEntries()
            #expect(storage.switchPrimary(to: other.path, carrying: loaded)?.map(\.note) == ["other"])
            #expect(box.text(box.primary) == Sandbox.log("work"))
            #expect(box.kept("replaced_backup") == [Sandbox.log("work")])
            #expect(StorageService(settings: box.settings).loadEntries().map(\.note) == ["other"])
        }
    }

    @Test func aLogOpenedAfterTodaysCopyWasTakenIsKeptToo() throws {
        try withSandbox { box in
            try box.put(Sandbox.log("a"), at: box.primary)
            let other = box.folder.appendingPathComponent("other.csv")
            try box.put(Sandbox.log("only"), at: other)
            let vm = TimeTrackerViewModel(settings: box.settings)
            vm.addEntry(entry("b"))
            vm.useTimeLog(atPath: other.path)
            #expect(vm.deleteEntry(vm.entries[0]) && vm.entries.isEmpty)
            #expect(box.kept("opened_log") == [Sandbox.log("only")])
        }
    }

    @Test func aLinkDoesNotLeadOutOfTheSandbox() throws {
        try withSandbox { box in
            try withSandbox { outside in
                try outside.put(Sandbox.log("outside"), at: outside.primary)
                let link = box.folder.appendingPathComponent("link")
                try FileManager.default.createSymbolicLink(at: link, withDestinationURL: outside.folder)
                box.settings.csvFilePath = link.appendingPathComponent("time_log.csv").path
                let storage = StorageService(settings: box.settings)
                _ = storage.loadEntries()
                storage.saveEntries([entry("a")])
                #expect(outside.text(outside.primary) == Sandbox.log("outside"))
            }
        }
    }

    @Test func savingOverAChangedBackupSaysSo() throws {
        try withSandbox { box in
            try box.put(Sandbox.log("a"), at: box.primary)
            let storage = StorageService(settings: box.settings)
            let loaded = storage.loadEntries()
            try box.put(Sandbox.log("changed"), at: box.backup)
            #expect(storage.saveEntries(loaded) && storage.hasWarning)
            #expect(box.kept("replaced_backup") == [Sandbox.log("changed")])
            #expect(storage.saveEntries(loaded) && !storage.hasWarning)
        }
    }

    /// Stopped after the new path was stored and before its backup was written, on the first
    /// run after an upgrade.
    @Test func anInterruptedSwitchDoesNotBringBackTheOldLog() throws {
        try withSandbox { box in
            try box.put(Sandbox.log("work"), at: box.primary)
            try box.put(Sandbox.log("work"), at: box.backup)
            _ = StorageService(settings: box.settings).loadEntries()
            let other = box.folder.appendingPathComponent("other.csv")
            try box.put(Sandbox.log("other"), at: other, age: 10_000)
            box.settings.csvFilePath = other.path
            #expect(StorageService(settings: box.settings).loadEntries().map(\.note) == ["other"])
        }
    }

    @Test func theBackupAndFilesOutsideTheSandboxAreNotSwitchedTo() throws {
        try withSandbox { box in
            try box.put(Sandbox.log("work"), at: box.primary)
            let outside = FileManager.default.temporaryDirectory.appendingPathComponent("tt-\(UUID().uuidString).csv")
            try box.put(Sandbox.log("outside"), at: outside)
            defer { try? FileManager.default.removeItem(at: outside) }
            let storage = StorageService(settings: box.settings)
            let loaded = storage.loadEntries()
            #expect(storage.switchPrimary(to: box.backup.path, carrying: loaded) == nil)
            #expect(storage.switchPrimary(to: outside.path, carrying: loaded) == nil)
            #expect(box.settings.csvFilePath.isEmpty)
        }
    }

    @Test func eachSandboxHasItsOwnPreferences() {
        let a = AppSettings.sandboxSuite(for: URL(fileURLWithPath: "/tmp/a"))
        #expect(a != AppSettings.sandboxSuite(for: URL(fileURLWithPath: "/tmp/b")))
        #expect(a == AppSettings.sandboxSuite(for: URL(fileURLWithPath: "/tmp/a", isDirectory: true)))
    }

    @Test func aBadFileIsNotSwitchedTo() throws {
        try withSandbox { box in
            try box.put(Sandbox.log("work"), at: box.primary)
            let other = box.folder.appendingPathComponent("other.csv")
            try box.put("name,phone\nx,y\n", at: other)
            let storage = StorageService(settings: box.settings)
            #expect(storage.switchPrimary(to: other.path, carrying: storage.loadEntries()) == nil)
            #expect(box.settings.csvFilePath.isEmpty && storage.hasWarning)
        }
    }

    @Test func resettingToAMissingDefaultCarriesTheLogOver() throws {
        try withSandbox { box in
            let custom = box.folder.appendingPathComponent("custom.csv")
            try box.put(Sandbox.log("a"), at: custom)
            box.settings.csvFilePath = custom.path
            let storage = StorageService(settings: box.settings)
            let loaded = storage.loadEntries()
            #expect(storage.switchPrimary(to: "", carrying: loaded)?.count == 1)
            #expect(box.text(box.primary) == Sandbox.log("a") && !storage.hasWarning)
        }
    }

    // MARK: View model

    @Test func aTimerThatCannotBeSavedKeepsRunning() throws {
        try withSandbox { box in
            try box.put(Sandbox.log("a"), at: box.primary)
            let vm = TimeTrackerViewModel(settings: box.settings)
            vm.startTimer()
            try box.put(Sandbox.log("a", "outside"), at: box.primary)
            vm.stopTimer()
            #expect(vm.timerIsRunning && vm.entries.count == 1)
            #expect(TimerPersistenceService(defaults: box.settings.defaults).restore() != nil)
            vm.refreshData()
            vm.stopTimer()
            #expect(!vm.timerIsRunning && vm.entries.map(\.note) == ["a", "outside", "Timer session"])
            #expect(TimerPersistenceService(defaults: box.settings.defaults).restore() == nil)
        }
    }

    @Test func anEntryFromBeforeAReloadIsRefusedNotGuessed() throws {
        try withSandbox { box in
            try box.put(Sandbox.log("a"), at: box.primary)
            let vm = TimeTrackerViewModel(settings: box.settings)
            let stale = vm.entries[0]
            vm.refreshData()
            #expect(!vm.updateEntry(stale) && !vm.deleteEntry(stale) && vm.storage.hasWarning)
            #expect(vm.deleteEntry(vm.entries[0]) && vm.entries.isEmpty)
        }
    }
}
