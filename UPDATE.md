# Update notes

To install or go back to an earlier version, see the README.

## 2026-12-23 — Safer time log (1.3.0)

### Your time log

- Moving to another time zone while the app runs no longer shifts entries to the day before.
- A damaged file can no longer replace a good one, and rows that cannot be read are never dropped. When a file that differs from the backup is loaded, the app says so and keeps the old backup in the history folder.
- Changes made to the file outside the app are not overwritten. The app asks you to reload instead.
- A copy of the log is kept for each day it changed, for the last 60 of them, in `~/Library/Application Support/TimeTracker/history`.
- Quotes and line breaks in notes survive a save.
- Choosing another file in Settings always uses that file, even when the backup is newer.
- A timer session has its real length when the clocks change or when it ran for more than a day.
- If an edit cannot be saved, the form stays open and says why. Warnings also show in the menu bar.

### Everyday use

- Click "Since 08:33" while the timer runs to move its start back.
- The timer uses about 4% of a CPU core instead of about 23%.
- The window opens at the size it was left at.
- The app moves on to the new day by itself, unless you picked another day.
- The −5m and −10m buttons can now reach back into time off, since work done during time off counts.

### For development

- `build-app.sh` signs the app and no longer clears the icon cache or restarts Finder and the Dock.
- `swift test` covers storage, dates and the timer.

## 2026-11-21 — Statistics redesign and UI refresh (1.2.0)

### Statistics

- The statistics pane is now charts instead of a list. It follows the date selected in the sidebar calendar.
- **Week** — one strip per day with every session on a shared hour axis, plus hours and balance per day.
- **Month** — one column per day against the daily target, with time off stacked in grey.
- **All time** — the running balance since the first entry. Hover or select a date to read the balance on that day.
- **A typical week** — median start and finish per weekday, with the earliest and latest as a thin line.
- Clicking a day in any chart selects it in the calendar.

### Everywhere else

- Timer pane: the timer shows when today's target will be reached. The selected day's sessions are drawn on an hour axis, including the running timer.
- Entries: time pickers instead of typed `HH:MM`, double-click or hover to edit, and the running timer listed until it is logged.
- Calendar: ISO week numbers and a small meter under each logged day.
- Toolbar: a Timer / Statistics switch (`⌘1` / `⌘2`). `⌘N` opens the add-entry form.
- Menu bar popover and Settings restyled to match.
- Colour is still Catppuccin Latte/Mocha, now used only for meaning: mauve for work and selection, green and red for the sign of a balance, grey for time off.

### Fixes

- Hours are rounded to the nearest minute instead of truncated, so a sum like 8h 01m no longer shows as 8h 00m.
- Changing the daily target in Settings recalculates balances straight away.
- The selected calendar day and the Start/Stop button are readable in dark mode.
- The "loaded from backup" warning now only appears when the backup really differs from the primary file.
- If the newer log file cannot be read, the other one is used. If neither can be read, saving is refused instead of replacing the log with a near-empty one.
- Stopping the timer when the session cannot be saved leaves the timer running, so the session is not lost.
- `build-app.sh` builds with Xcode's toolchain when the Command Line Tools are the active developer directory.

### For development

- `TIMETRACKER_DATA_DIR=/some/folder swift run TimeTracker` runs against a scratch copy instead of the real time log.
- `swift run LedgerCheck` checks the balance and statistics calculations.

### Reinstall

```bash
./build-app.sh
cp -R "build/Time Tracker.app" /Applications/
open "/Applications/Time Tracker.app"
```

Your tracked time data is preserved across reinstalls.

## 2026-05-27 — Statistics panel polish

- Statistics mode now takes over the full detail pane (timer, day summary, manual entry, and entries list are hidden).
- Statistics sections are separated with horizontal dividers between Day, Week, Month, and Overall.
- Use the chart toolbar button to switch between timer view and statistics view.

### Reinstall

```bash
./build-app.sh
cp -R "build/Time Tracker.app" /Applications/
open "/Applications/Time Tracker.app"
```

Your tracked time data is preserved across reinstalls.
