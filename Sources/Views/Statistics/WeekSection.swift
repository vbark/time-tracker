import SwiftUI
import TimeTrackerLedger

/// The selected week as a timesheet: one strip per day, Monday to Sunday.
struct WeekSection: View {
    let vm: TimeTrackerViewModel

    var body: some View {
        let week = vm.week
        let domain = domain(for: week)

        VStack(alignment: .leading, spacing: 14) {
            PeriodHeader(
                title: "Week \(vm.ledger.calendar.component(.weekOfYear, from: week.interval.start))",
                detail: DayFormat.range(week.interval),
                workedHours: week.summary.workedHours,
                targetHours: max(week.fullTargetHours(dailyTarget: vm.dailyTarget), week.summary.expectedHours),
                balance: week.summary.balance,
                balanceHelp: "Against \(HoursFormatter.compact(week.summary.expectedHours)) owed for the days logged so far"
            )

            StripTable(domain: domain) {
                ForEach(week.dates, id: \.self) { date in
                    WeekRow(vm: vm, date: date, domain: domain)
                }
            }
        }
    }

    /// One hour axis for the whole week, so the days line up.
    private func domain(for week: Period) -> HourDomain {
        var sessions = vm.ledger.days(in: week.interval).flatMap(\.sessions)
        var marks: [Int] = []
        if let timerDay = vm.timerDay, week.interval.contains(timerDay), let live = vm.liveSession {
            sessions.append(live)
        }
        if week.interval.contains(vm.now) {
            marks.append(ClockFormat.minutes(from: vm.now))
        }
        return .fitting(sessions, including: marks)
    }
}

private struct WeekRow: View {
    let vm: TimeTrackerViewModel
    let date: Date
    let domain: HourDomain

    var body: some View {
        let log = vm.ledger.day(on: date)
        let live = vm.liveSession(on: date)
        let isToday = vm.isToday(date)
        let isSelected = vm.ledger.calendar.isDate(date, inSameDayAs: vm.selectedDate)

        Button {
            vm.selectedDate = date
        } label: {
            StripRow(
                isHighlighted: isSelected,
                strip: DayStrip(
                    sessions: log?.sessions ?? [],
                    live: live,
                    nowMinute: isToday ? ClockFormat.minutes(from: vm.now) : nil,
                    domain: domain
                )
            ) {
                Text(DayFormat.short(date))
                    .font(.system(size: 12, weight: isSelected ? .semibold : .regular))
                    .monospacedDigit()
                    .foregroundStyle(log == nil && live == nil ? Color.inkTertiary : Color.ink)
                    .lineLimit(1)
            } trailing: {
                figures(log: log, isLive: live != nil, isToday: isToday)
            }
        }
        .buttonStyle(.plain)
        .accessibilityLabel(DayFormat.long(date))
        .accessibilityValue(spoken(log: log, isLive: live != nil))
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }

    @ViewBuilder
    private func figures(log: DayLog?, isLive: Bool, isToday: Bool) -> some View {
        if let log, log.isOffOnly, !isLive {
            Text("Day off")
                .font(.system(size: 12))
                .foregroundStyle(Color.inkSecondary)
        } else if log != nil || isLive {
            let balance = log?.balance(dailyTarget: vm.dailyTarget) ?? 0
            // Today's shortfall is not a result yet, so it is not shown as one.
            let isSettled = !isLive && (!isToday || balance >= 0)

            HStack(alignment: .firstTextBaseline, spacing: 6) {
                HoursText(hours: vm.workedHours(on: date), size: 12, weight: .medium)
                Group {
                    if isSettled {
                        HoursText(hours: balance, signed: true, size: 11, color: .balanceText(for: balance))
                    } else {
                        Color.clear.frame(height: 1)
                    }
                }
                .frame(width: 48, alignment: .trailing)
            }
        }
    }

    private func spoken(log: DayLog?, isLive: Bool) -> String {
        guard log != nil || isLive else { return "Nothing logged" }
        if let log, log.isOffOnly, !isLive { return "Day off" }
        let worked = HoursFormatter.spoken(vm.workedHours(on: date))
        return isLive ? "\(worked) so far, timer running" : "\(worked) worked"
    }
}
