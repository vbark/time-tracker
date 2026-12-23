# Time Tracker

Native macOS app for tracking work hours, calculating overtime balance, and syncing time data via iCloud Drive.

**SwiftUI** · **macOS 15+** · **Swift 6** · **Menu bar app** · **iCloud sync**

![The timer pane: a running timer, today's sessions on an hour axis, and the day's entries](docs/timer.png)

![The statistics pane: the week as a timesheet, the month day by day, and the running balance](docs/statistics-dark.png)

Screenshots use generated sample data.

## Features

| Area | What it does |
|------|----------------|
| **Timer** | Start/stop with live elapsed time, and the time today's target will be reached. Forgot to start? Start it 5 or 10 minutes ago, or click "Since 08:33" while it runs to pick an earlier start. Survives app restarts: the original start time is stored in UserDefaults. |
| **Day view** | The selected day's hours against its target, with every session drawn on an hour axis. The running timer shows as it grows. |
| **Manual entry** | Add entries with start/end time pickers, optional note, and a time-off toggle on the selected calendar date. |
| **Entry list** | Time range, note, and duration. Double-click to edit, hover for edit and delete buttons, or right-click. |
| **Calendar** | Month view with ISO week numbers. Each logged day carries a small meter of how much of its target was worked; time off is grey. |
| **Statistics** | The selected week as a timesheet, the selected month as daily columns, the running balance since the first entry, and a typical week. |
| **Menu bar** | Always-visible icon with popover: timer, quick start/stop, today's progress, and overall balance. |
| **iCloud Drive** | CSV in iCloud Drive with automatic sync. Local backup as fallback, and a dated copy for each day the log changed. Path configurable in Settings. |
| **Appearance** | Catppuccin Latte in light mode and Mocha in dark mode, following the system setting. |

## Keyboard shortcuts

| Shortcut | Action |
|----------|--------|
| `⌘T` | Toggle timer (start/stop) |
| `⌘N` | Open the add-entry form |
| `⌘1` / `⌘2` | Show the timer / statistics |
| `⌘R` | Reload data from file |
| `⌘,` | Open Settings (daily target, storage path) |
| `Escape` | Close the add-entry form, or jump to today's date |
| Double-click entry | Edit entry |
| Right-click entry | Context menu (Edit / Delete) |

Toolbar: the **Timer / Statistics** control in the middle switches the detail pane.

## CSV format

Backward-compatible with the original Python time-tracker. Drop in an existing `time_log.csv` and the app reads it as-is.

| Column | Format | Description |
|--------|--------|-------------|
| `date` | `YYYY-MM-DD` | Entry date |
| `start_time` | `HH:MM` | Work start (24h) |
| `end_time` | `HH:MM` | Work end (24h) |
| `duration` | `HH:MM` | Length of the entry. For a timer session it is the time that passed, which can be more than 24 hours. `00:00` in older files means end minus start. |
| `is_off_day` | `true` / `false` | Time off. Its hours come off the day's target, and the day never counts as negative |
| `is_overtime_taken` | `true` / `false` | Reserved for future use |
| `note` | Free text | Optional note |

Example:

```csv
date,start_time,end_time,duration,is_off_day,is_overtime_taken,note
2026-05-14,08:15,12:30,04:15,false,false,Morning session
2026-05-14,13:00,17:00,04:00,false,false,Afternoon session
2026-05-15,09:00,17:00,00:00,true,false,Public holiday
```

## Storage

| Location | Path | Purpose |
|----------|------|---------|
| **Primary (iCloud)** | `~/Library/Mobile Documents/com~apple~CloudDocs/TimeTracker/time_log.csv` | Syncs via iCloud Drive |
| **Backup (local)** | `~/Library/Application Support/TimeTracker/time_log_backup.csv` | Offline fallback and crash recovery |
| **History (local)** | `~/Library/Application Support/TimeTracker/history/` | Dated copies of the log, see below |
| **Timer state** | UserDefaults | Running timer survives restarts |
| **Settings** | UserDefaults | Daily target hours, storage path, preferences |

**Dual-storage:** Every save writes to primary and backup. On load, the newer file wins, but a file without entries never wins over one that has some. The exception is a primary file that was changed outside the app while it was running: on reload it wins whatever its date, because iCloud Drive can deliver a file with an older date. If the backup is used and it differs from the primary (or the primary is missing), a warning appears in the sidebar and in Settings.

**When a file cannot be read:** the other file is used instead, with a warning. If neither can be read, the app shows an empty log and refuses to save, so the files on disk are not replaced. A timer that cannot be saved keeps running until it can.

A file counts as unreadable when any row could not be written back unchanged, for example a row cut short or a date that is not a date. No row is ever skipped.

**When the log changed outside the app:** the app compares the file with what it last read before every save. If another program or another Mac changed it, nothing is saved and a warning with a **Reload** button appears. The entry form stays open and the timer keeps running; reload, then try again. One limit: a program that writes to the file without macOS file coordination, in the very moment the app saves, can still be missed.

**History:** before the first change of each day, the log is copied to `history/time_log_YYYY-MM-DD.csv`. The last 60 are kept. A file or backup that is damaged or holds a different log is copied to `history/replaced_…csv` before it is replaced; those are never removed, and the app says so when it happens. A file chosen in Settings is copied to `history/opened_log_…csv` first. A file that was cut off exactly between two rows looks like one where entries were deleted on purpose, so compare with the history if that warning is unexpected. To restore one, quit the app and copy it over **both** the primary file and the backup, so that neither wins over the other.

**Custom path:** Open Settings (`⌘,`) to point the primary file anywhere (another iCloud folder, Dropbox, or a local path). The chosen file is used as it is, whatever its date, and a file that is not a time log, or is the app's own backup, is refused. The backup always stays in Application Support.

## Timer persistence

1. **On start** — Original start time is saved to UserDefaults immediately.
2. **On restart** — App resumes counting from the saved start time; no elapsed time is lost.
3. **On stop** — A time entry is created with the original start and current end time; UserDefaults is cleared. If the entry cannot be saved, the timer keeps running.

## Statistics

Balance logic matches the Python app:

- **Daily balance** = hours worked − daily target (default 8h)
- **Time off** reduces what a day owes, and a day with time off never goes negative
- **Week** uses ISO weeks (Monday → Sunday)
- **Balance** is measured against the days logged so far; the "of 40h" figure beside the hours is the whole period's target

The statistics pane follows the date selected in the sidebar calendar:

| Section | What it shows |
|---------|---------------|
| Week | One strip per day, Monday to Sunday, with every session on a shared hour axis. Hours and balance per day at the right. Click a day to select it. |
| Month | One column per day against the daily target line, time off stacked in grey. Hover for a day's figures, click to select it. |
| All time | The running balance since the first entry: banked hours above zero, owed hours below. Hover or select a date to read the balance on that day. |
| A typical week | Per weekday, the median start and finish, the earliest start and latest finish, and the average hours. |
| Totals and averages | Days worked, days off, average day/week/month, longest day. |

The running timer appears in the day strips while it runs. Period sums count logged entries only.

## Architecture

```
TimeTrackerApp (@main)
├── Window → MainView (NavigationSplitView)
│   ├── Sidebar: BalanceHeader + CalendarCardView
│   └── Detail (toolbar: Timer/Statistics switch, Today, Reload, Export)
│       ├── Timer pane: TimerView, DaySummaryView, EntriesListView (+ ManualEntryView)
│       └── StatisticsView: WeekSection, MonthSection, BalanceSection,
│           TypicalWeekSection, TotalsSection
├── MenuBarExtra (.window) → MenuBarView
└── Settings → StorageSettingsView
```

**Patterns**

- **`@Observable` ViewModel** — Single source of truth on `@MainActor`. It maps entries to a `Ledger` whenever they change; views read days, weeks, months and totals out of it.
- **`TimeTrackerLedger`** — A small library target with no UI: per-day balance rules, period sums, the running balance, and weekday profiles. Covered by `LedgerCheck`.
- **CSVService** — Stateless read/write; supports legacy files without a `note` column; refuses what it could not write back.
- **StorageService** — Dual-file writes, newest-on-load, outside changes, history, status and warnings.
- **TimerPersistenceService** — UserDefaults timer state, recovered on launch.
- **Theme** — `Color+Theme.swift` names colours by role (ink, accent, work, time off, positive, negative). Figures are set in SF Rounded through `HoursText`.

## Build and run

### App bundle (recommended)

```bash
./build-app.sh
open "build/Time Tracker.app"
```

### Install to Applications

Stop the timer first. The first lines keep the app and the log as they are now, so you can go back.

```bash
osascript -e 'quit app "Time Tracker"'
KEEP="$HOME/Library/Application Support/TimeTracker/rollback-$(date +%F-%H%M)"
LOG="$(defaults read com.victor.timetracker csvFilePath 2>/dev/null)"   # empty unless you chose a file in Settings
LOG="${LOG:-$HOME/Library/Mobile Documents/com~apple~CloudDocs/TimeTracker/time_log.csv}"
mkdir -p "$KEEP"
cp -p "$LOG" "$KEEP/time_log.csv"
cp -p "$HOME/Library/Application Support/TimeTracker/time_log_backup.csv" "$KEEP/"
mv "/Applications/Time Tracker.app" "$KEEP/"

cp -R "build/Time Tracker.app" /Applications/
open "/Applications/Time Tracker.app"
```

### Go back to an earlier version

1. Stop the timer and quit the app.
2. Copy the current log and backup somewhere safe, as above. They hold everything logged since the update.
3. Going back to 1.2.0 or older? Those versions damage notes that contain quotes, line breaks or outer spaces. This lists such fields and changes nothing:

   ```bash
   LOG="$(defaults read com.victor.timetracker csvFilePath 2>/dev/null)"
   LOG="${LOG:-$HOME/Library/Mobile Documents/com~apple~CloudDocs/TimeTracker/time_log.csv}"
   python3 - "$LOG" "$HOME/Library/Application Support/TimeTracker/time_log_backup.csv" <<'PY'
   import csv, sys
   for path in sys.argv[1:]:
       with open(path, newline="", encoding="utf-8-sig") as file:
           for row in csv.reader(file):
               for field in row:
                   if '"' in field or "\n" in field or "\r" in field or field != field.strip():
                       print(path, row)
   print("check done")
   PY
   ```

   If it prints any rows, edit those notes in the current version, quit it and run the check again. Go on only when nothing but `check done` is printed.
4. Move the current app out of `/Applications` and the kept one back in, then open it.

The log itself does not need to be restored; its format is the same. If it is wrong, restore the primary and the backup together.

### Development

```bash
swift build
swift run TimeTracker
```

A development build reads and writes the same time log as the installed app. To work on a copy instead, point it at a scratch folder:

```bash
TIMETRACKER_DATA_DIR=/tmp/timetracker-dev swift run TimeTracker
```

With `TIMETRACKER_DATA_DIR` set, the primary file, the backup and the history live in that folder, files outside it cannot be chosen in Settings, and each folder has its own daily target and running timer, apart from the real ones. Use a plain folder: links placed inside it are followed, so do not link to the real log.

### Checks

```bash
swift test               # storage, CSV, dates and the timer
swift run LedgerCheck    # balance and statistics
```

### Requirements

- macOS 15.0+
- Xcode 16+ (Swift 6.0+)

SwiftUI's macros ship with Xcode, so the Command Line Tools alone cannot build the app on recent SDKs. If `xcode-select -p` points at the Command Line Tools, `build-app.sh` switches to `/Applications/Xcode.app` by itself. For plain `swift build` and `swift run`, prefix the command:

```bash
DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer swift build
```

Tracked time data is preserved across reinstalls.

## Project structure

```
├── Package.swift
├── build-app.sh
├── README.md
├── docs/                          Screenshots
├── Sources/
│   ├── App/
│   │   ├── TimeTrackerApp.swift
│   │   └── AppDelegate.swift
│   ├── Ledger/                    TimeTrackerLedger library
│   │   ├── DayLog.swift
│   │   └── Ledger.swift
│   ├── Models/
│   │   ├── TimeEntry.swift
│   │   └── AppSettings.swift
│   ├── ViewModels/
│   │   └── TimeTrackerViewModel.swift
│   ├── Views/
│   │   ├── MainView.swift
│   │   ├── TimerView.swift
│   │   ├── DaySummaryView.swift
│   │   ├── EntriesListView.swift
│   │   ├── ManualEntryView.swift
│   │   ├── CalendarCardView.swift
│   │   ├── MenuBarView.swift
│   │   ├── StorageSettingsView.swift
│   │   ├── TrackerToolbarButtons.swift
│   │   ├── MainWindowOpenHandler.swift
│   │   ├── Statistics/
│   │   │   ├── StatisticsView.swift
│   │   │   ├── WeekSection.swift
│   │   │   ├── MonthSection.swift
│   │   │   ├── BalanceSection.swift
│   │   │   └── PatternsSection.swift
│   │   └── Components/
│   │       ├── DayStrip.swift
│   │       ├── HoursText.swift
│   │       └── Surfaces.swift
│   ├── Services/
│   │   ├── CSVService.swift
│   │   ├── StorageService.swift
│   │   ├── TimerPersistenceService.swift
│   │   └── LaunchAtLoginService.swift
│   └── Utilities/
│       ├── DateFormatting.swift
│       ├── Color+Theme.swift
│       └── AppWindowController.swift
├── Tests/
│   ├── LedgerCheck/
│   └── TimeTrackerTests/
└── Resources/
    └── Assets.xcassets/
```
