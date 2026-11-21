import SwiftUI
import TimeTrackerLedger

/// The overall balance, always in view at the top of the sidebar.
struct BalanceHeader: View {
    let vm: TimeTrackerViewModel

    var body: some View {
        let thisWeek = vm.ledger.week(containing: vm.now).summary.balance

        VStack(alignment: .leading, spacing: 1) {
            Text("Balance")
                .font(.system(size: 12, weight: .medium))
                .foregroundStyle(Color.inkSecondary)
            HoursText(
                hours: vm.totalBalance,
                signed: true,
                size: 32,
                color: .balanceText(for: vm.totalBalance),
                tabular: false
            )
            HStack(alignment: .firstTextBaseline, spacing: 4) {
                HoursText(hours: thisWeek, signed: true, size: 12, color: .balanceText(for: thisWeek))
                Text("this week")
                    .font(.system(size: 12))
                    .foregroundStyle(Color.inkSecondary)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Balance")
        .accessibilityValue(
            "\(HoursFormatter.spoken(vm.totalBalance, signed: true)), \(HoursFormatter.spoken(thisWeek, signed: true)) this week"
        )
    }
}

/// A month of days. Each logged day carries a small meter of how much of its target
/// was worked, so the shape of the month shows before any day is opened.
struct CalendarCardView: View {
    @Bindable var vm: TimeTrackerViewModel

    private static let weekdayLabels = ["Mo", "Tu", "We", "Th", "Fr", "Sa", "Su"]
    private static let weekColumnWidth: CGFloat = 22

    var body: some View {
        let weeks = Self.weeks(around: vm.selectedDate, calendar: vm.ledger.calendar)
        let selectedDay = vm.ledger.calendar.startOfDay(for: vm.selectedDate)

        VStack(spacing: 8) {
            monthNavigation

            Grid(horizontalSpacing: 0, verticalSpacing: 2) {
                GridRow {
                    Color.clear
                        .frame(width: Self.weekColumnWidth, height: 1)
                    ForEach(Self.weekdayLabels, id: \.self) { label in
                        Text(label)
                            .font(.system(size: 10, weight: .medium))
                            .foregroundStyle(Color.inkTertiary)
                            .frame(maxWidth: .infinity)
                    }
                }
                .padding(.bottom, 2)

                ForEach(weeks) { week in
                    GridRow {
                        Text("\(week.number)")
                            .font(.rounded(10, week.contains(selectedDay) ? .semibold : .regular))
                            .monospacedDigit()
                            .foregroundStyle(week.contains(selectedDay) ? Color.inkSecondary : Color.inkTertiary)
                            .frame(width: Self.weekColumnWidth, alignment: .leading)
                            .accessibilityLabel("Week \(week.number)")

                        ForEach(Array(week.days.enumerated()), id: \.offset) { _, date in
                            if let date {
                                CalendarDayCell(vm: vm, date: date, isSelected: date == selectedDay)
                            } else {
                                Color.clear.frame(height: CalendarDayCell.height)
                            }
                        }
                    }
                }
            }
        }
    }

    private var monthNavigation: some View {
        HStack(spacing: 2) {
            Text(DateFormatter.monthYear.string(from: vm.selectedDate))
                .font(.rounded(15, .semibold))
                .foregroundStyle(Color.ink)

            Spacer()

            navigationButton("chevron.left", label: "Previous month", action: vm.previousMonth)
            navigationButton("chevron.right", label: "Next month", action: vm.nextMonth)
        }
    }

    private func navigationButton(_ systemImage: String, label: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: systemImage)
                .font(.system(size: 11, weight: .semibold))
                .foregroundStyle(Color.inkSecondary)
                .frame(width: 26, height: 26)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .help(label)
        .accessibilityLabel(label)
    }

    // MARK: - Layout

    private struct Week: Identifiable {
        let number: Int
        /// Monday to Sunday; nil for days outside the month.
        let days: [Date?]

        var id: Int { number }

        func contains(_ date: Date) -> Bool {
            days.contains(date)
        }
    }

    private static func weeks(around date: Date, calendar: Calendar) -> [Week] {
        guard let month = calendar.dateInterval(of: .month, for: date) else { return [] }

        var slots = [Date?](repeating: nil, count: Ledger.weekday(of: month.start, in: calendar) - 1)
        var cursor = month.start
        while cursor < month.end {
            slots.append(cursor)
            guard let next = calendar.date(byAdding: .day, value: 1, to: cursor) else { break }
            cursor = next
        }
        while !slots.count.isMultiple(of: 7) {
            slots.append(nil)
        }

        return stride(from: 0, to: slots.count, by: 7).compactMap { offset in
            let days = Array(slots[offset..<offset + 7])
            guard let first = days.compactMap({ $0 }).first else { return nil }
            return Week(number: calendar.component(.weekOfYear, from: first), days: days)
        }
    }
}

private struct CalendarDayCell: View {
    static let height: CGFloat = 34

    let vm: TimeTrackerViewModel
    let date: Date
    let isSelected: Bool

    var body: some View {
        let isToday = vm.isToday(date)
        let log = vm.ledger.day(on: date)

        Button {
            vm.selectedDate = date
        } label: {
            VStack(spacing: 3) {
                Text("\(Calendar.current.component(.day, from: date))")
                    .font(.rounded(12, isSelected || isToday ? .semibold : .regular))
                    .monospacedDigit()
                    .foregroundStyle(isSelected ? Color.onAccent : (isToday ? Color.accent : Color.ink))
                meter(for: log)
            }
            .frame(maxWidth: .infinity)
            .frame(height: Self.height)
            .background {
                if isSelected {
                    RoundedRectangle(cornerRadius: 8, style: .continuous)
                        .fill(Color.accent)
                } else if isToday {
                    RoundedRectangle(cornerRadius: 8, style: .continuous)
                        .strokeBorder(Color.accent.opacity(0.6), lineWidth: 1.5)
                }
            }
            .padding(.horizontal, 1)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .help(summary(for: log))
        .accessibilityLabel(DayFormat.long(date))
        .accessibilityValue(summary(for: log))
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }

    /// How much of the day's target was worked. Time off is grey: covered, not worked.
    @ViewBuilder
    private func meter(for log: DayLog?) -> some View {
        let live = vm.liveSession(on: date) != nil
        let width: CGFloat = 14

        if let log, log.isOffOnly, !live {
            Capsule()
                .fill(isSelected ? Color.onAccent.opacity(0.55) : Color.offFill)
                .frame(width: width, height: 3)
        } else if log != nil || live {
            let owed = log?.expectedHours(dailyTarget: vm.dailyTarget) ?? vm.dailyTarget
            let progress = owed > 0 ? min(1, vm.workedHours(on: date) / owed) : 1
            ZStack(alignment: .leading) {
                Capsule()
                    .fill((isSelected ? Color.onAccent : Color.workFill).opacity(0.25))
                Capsule()
                    .fill(isSelected ? Color.onAccent : Color.workFill)
                    .frame(width: max(3, width * progress))
            }
            .frame(width: width, height: 3)
        } else {
            Color.clear.frame(width: width, height: 3)
        }
    }

    private func summary(for log: DayLog?) -> String {
        guard let log else { return "Nothing logged" }
        if log.isOffOnly { return "Day off" }
        let worked = HoursFormatter.compact(log.workedHours)
        let balance = log.balance(dailyTarget: vm.dailyTarget)
        guard abs(balance) >= 1.0 / 120 else { return "\(worked), on target" }
        return "\(worked), \(HoursFormatter.compact(abs(balance))) \(balance > 0 ? "over" : "short")"
    }
}
