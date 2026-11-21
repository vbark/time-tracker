# Update notes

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
