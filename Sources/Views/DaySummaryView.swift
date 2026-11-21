import SwiftUI
import TimeTrackerLedger

/// The selected day at a glance: its date, hours against the target, and the
/// sessions drawn on an hour axis.
struct DaySummaryView: View {
    let vm: TimeTrackerViewModel

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                Text(DayFormat.long(vm.selectedDate))
                    .font(.rounded(20, .semibold))
                    .foregroundStyle(Color.ink)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
                    .accessibilityAddTraits(.isHeader)
                if vm.selectedDateIsToday {
                    Text("Today")
                        .font(.system(size: 11, weight: .medium))
                        .foregroundStyle(Color.accent)
                        .padding(.horizontal, 7)
                        .padding(.vertical, 2)
                        .background(Color.accent.opacity(0.12), in: Capsule())
                }
            }

            HStack(alignment: .firstTextBaseline, spacing: 6) {
                HoursText(hours: workedHours, size: 28, tabular: false)
                TargetText(hours: owedHours)
                Spacer(minLength: 12)
                statusView
            }

            StripTable(domain: domain, metrics: metrics) {
                StripRow(metrics: metrics, strip: strip) {
                    EmptyView()
                } trailing: {
                    EmptyView()
                }
            }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(stripDescription)
        }
    }

    // MARK: - Figures

    private var log: DayLog? { vm.selectedDay }
    private var live: Session? { vm.liveSession(on: vm.selectedDate) }
    private var workedHours: Double { vm.workedHours(on: vm.selectedDate) }
    private var owedHours: Double { log?.expectedHours(dailyTarget: vm.dailyTarget) ?? vm.dailyTarget }

    private enum Status {
        case nothingLogged
        case dayOff
        case left(Double)
        case settled(Double)
    }

    private var status: Status {
        if log == nil, live == nil { return .nothingLogged }
        if let log, log.isOffOnly, live == nil { return .dayOff }

        let remaining = owedHours - workedHours
        let isPast = Calendar.current.startOfDay(for: vm.selectedDate) < Calendar.current.startOfDay(for: vm.now)
        if !isPast, remaining > 1.0 / 120 { return .left(remaining) }

        // A day with time off never counts against the balance.
        let balance = (log?.hasOff ?? false) ? max(0, -remaining) : -remaining
        return .settled(balance)
    }

    @ViewBuilder
    private var statusView: some View {
        switch status {
        case .nothingLogged:
            statusLabel("Nothing logged", color: .inkTertiary)
        case .dayOff:
            statusLabel("Day off", color: .inkSecondary)
        case .left(let hours):
            HStack(alignment: .firstTextBaseline, spacing: 4) {
                HoursText(hours: hours, size: 15)
                statusLabel("left", color: .inkSecondary)
            }
        case .settled(let balance):
            if abs(balance) < 1.0 / 120 {
                statusLabel("On target", color: .inkSecondary)
            } else {
                HoursText(hours: balance, signed: true, size: 15, color: .balanceText(for: balance))
                    .help(balance > 0 ? "Over the day's target" : "Short of the day's target")
            }
        }
    }

    private func statusLabel(_ text: String, color: Color) -> some View {
        Text(text)
            .font(.system(size: 13))
            .foregroundStyle(color)
    }

    // MARK: - Strip

    private var metrics: StripMetrics {
        StripMetrics(leading: 0, trailing: 0, spacing: 0)
    }

    private var nowMinute: Int? {
        vm.selectedDateIsToday ? ClockFormat.minutes(from: vm.now) : nil
    }

    private var domain: HourDomain {
        var sessions = log?.sessions ?? []
        if let live { sessions.append(live) }
        return .fitting(sessions, including: nowMinute.map { [$0] } ?? [])
    }

    private var strip: DayStrip {
        DayStrip(
            sessions: log?.sessions ?? [],
            live: live,
            nowMinute: nowMinute,
            domain: domain,
            barHeight: 18
        )
    }

    private var stripDescription: String {
        let sessions = log?.sessions ?? []
        guard !sessions.isEmpty || live != nil else { return "No sessions" }
        var parts = sessions.map(DayStrip.describe)
        if let live { parts.append("Timer running since \(ClockFormat.string(minutes: live.startMinute))") }
        return parts.joined(separator: ". ")
    }
}
