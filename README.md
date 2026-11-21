# Time Tracker

Native macOS app for tracking work hours, calculating overtime balance, and syncing time data via iCloud Drive.

**SwiftUI** · **macOS 15+** · **Swift 6** · **Menu bar app** · **iCloud sync**

![The timer pane: a running timer, today's sessions on an hour axis, and the day's entries](docs/timer.png)

![The statistics pane: the week as a timesheet, the month day by day, and the running balance](docs/statistics-dark.png)

Screenshots use generated sample data.

## Features

| Area | What it does |
|------|----------------|
| **Timer** | Start/stop with live elapsed time, and the time today's target will be reached. Survives app restarts: the original start time is stored in UserDefaults. |
| **Day view** | The selected day's hours against its target, with every session drawn on an hour axis. The running timer shows as it grows. |
| **Manual entry** | Add entries with start/end time pickers, optional note, and a time-off toggle on the selected calendar date. |
| **Entry list** | Time range, note, and duration. Double-click to edit, hover for edit and delete buttons, or right-click. |
| **Calendar** | Month view with ISO week numbers. Each logged day carries a small meter of how much of its target was worked; time off is grey. |
| **Statistics** | The selected week as a timesheet, the selected month as daily columns, the running balance since the first entry, and a typical week. |
| **Menu bar** | Always-visible icon with popover: timer, quick start/stop, today's progress, and overall balance. |
| **iCloud Drive** | CSV in iCloud Drive with automatic sync. Local backup as fallback. Path configurable in Settings. |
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
| `duration` | `HH:MM` | Calculated duration (`00:00` on off days) |
| `is_off_day` | `true` / `false` | Off days do not affect balance |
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
| **Timer state** | UserDefaults | Running timer survives restarts |
| **Settings** | UserDefaults | Daily target hours, storage path, preferences |

**Dual-storage:** Every save writes to primary and backup. On load, the newer file wins. If the backup is used and it differs from the primary (or the primary is missing), a warning appears in the sidebar and in Settings.

**When a file cannot be read:** the other file is used instead, with a warning. If neither can be read, the app shows an empty log and refuses to save, so the files on disk are not replaced. A timer that cannot be saved keeps running until it can.

**Custom path:** Open Settings (`⌘,`) to point the primary file anywhere (another iCloud folder, Dropbox, or a local path). The backup always stays in Application Support.

## Timer persistence

1. **On start** — Original start time is saved to UserDefaults immediately.
2. **On restart** — App resumes counting from the saved start time; no elapsed time is lost.
3. **On stop** — A time entry is created with the original start and current end time; UserDefaults is cleared.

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
- **CSVService** — Stateless read/write; supports legacy files without a `note` column; handles quoted commas.
- **StorageService** — Dual-file writes, newest-on-load, status and warnings.
- **TimerPersistenceService** — UserDefaults timer state, recovered on launch.
- **Theme** — `Color+Theme.swift` names colours by role (ink, accent, work, time off, positive, negative). Figures are set in SF Rounded through `HoursText`.

## Build and run

### App bundle (recommended)

```bash
./build-app.sh
open "build/Time Tracker.app"
```

### Install to Applications

```bash
cp -R "build/Time Tracker.app" /Applications/
open "/Applications/Time Tracker.app"
```

### Development

```bash
swift build
swift run TimeTracker
```

A development build reads and writes the same time log as the installed app. To work on a copy instead, point it at a scratch folder:

```bash
TIMETRACKER_DATA_DIR=/tmp/timetracker-dev swift run TimeTracker
```

With `TIMETRACKER_DATA_DIR` set, both the primary file and the backup live in that folder and the real log is never touched.

### Checks

```bash
swift run LedgerCheck
swift run WindowFramePolicyCheck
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
│   ├── Utilities/
│   │   ├── DateFormatting.swift
│   │   ├── Color+Theme.swift
│   │   └── AppWindowController.swift
│   └── Windowing/                 TimeTrackerWindowing library
│       └── WindowFramePolicy.swift
├── Tests/
│   ├── LedgerCheck/
│   └── WindowFramePolicyCheck/
└── Resources/
    ├── Assets.xcassets/
    └── Info.plist
```
