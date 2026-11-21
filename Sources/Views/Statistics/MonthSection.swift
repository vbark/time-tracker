import Charts
import SwiftUI
import TimeTrackerLedger

/// The selected month, one column per day against the daily target.
struct MonthSection: View {
    let vm: TimeTrackerViewModel

    @State private var hoveredDate: Date?

    private static let chartHeight: CGFloat = 170

    var body: some View {
        let month = vm.month
        let logs = Array(vm.ledger.days(in: month.interval))
        let hasTimeOff = logs.contains { $0.offCreditHours > 0 }
        let days = month.summary.workedDays

        VStack(alignment: .leading, spacing: 14) {
            PeriodHeader(
                title: DateFormatter.monthYear.string(from: month.interval.start),
                detail: "\(days) \(days == 1 ? "day" : "days") worked",
                workedHours: month.summary.workedHours,
                targetHours: max(month.fullTargetHours(dailyTarget: vm.dailyTarget), month.summary.expectedHours),
                balance: month.summary.balance,
                balanceHelp: "Against \(HoursFormatter.compact(month.summary.expectedHours)) owed for the days logged so far"
            )

            chart(month: month, logs: logs)
                .frame(height: Self.chartHeight)

            HStack(alignment: .firstTextBaseline, spacing: 12) {
                readout(for: focusDate(in: month))
                Spacer(minLength: 8)
                if hasTimeOff {
                    LegendKey(color: .workFill, label: "Worked")
                    LegendKey(color: .offFill, label: "Time off")
                }
            }
            .frame(height: 18)
        }
    }

    // MARK: - Chart

    private func chart(month: Period, logs: [DayLog]) -> some View {
        let calendar = vm.ledger.calendar
        let target = vm.dailyTarget
        let tallest = logs.map { $0.workedHours + $0.offCreditHours }.max() ?? 0
        let top = max(4, (max(tallest, target) / 4).rounded(.up) * 4)
        // Two points of surface between stacked segments, in chart units.
        let gap = top * 2 / (Self.chartHeight - 24)
        let focus = focusDate(in: month)
        let mondays = month.dates.filter { Ledger.weekday(of: $0, in: calendar) == 1 }

        return Chart {
            ForEach(weekends(in: month, calendar: calendar), id: \.start) { weekend in
                RectangleMark(
                    xStart: .value("Start", weekend.start),
                    xEnd: .value("End", weekend.end)
                )
                .foregroundStyle(Color.ink.opacity(0.04))
            }

            if let focus, let next = calendar.date(byAdding: .day, value: 1, to: focus) {
                RectangleMark(
                    xStart: .value("Start", focus),
                    xEnd: .value("End", next)
                )
                .foregroundStyle(Color.accent.opacity(hoveredDate == nil ? 0.12 : 0.2))
            }

            ForEach(logs) { day in
                if day.workedHours > 0 {
                    BarMark(
                        x: .value("Day", day.date, unit: .day),
                        yStart: .value("Hours", 0),
                        yEnd: .value("Hours", day.workedHours),
                        width: .ratio(0.62)
                    )
                    .foregroundStyle(Color.workFill)
                    .clipShape(UnevenRoundedRectangle(topLeadingRadius: 3, topTrailingRadius: 3))
                }
                if day.offCreditHours > 0 {
                    let base = day.workedHours > 0 ? day.workedHours + gap : 0
                    BarMark(
                        x: .value("Day", day.date, unit: .day),
                        yStart: .value("Hours", base),
                        yEnd: .value("Hours", base + day.offCreditHours),
                        width: .ratio(0.62)
                    )
                    .foregroundStyle(Color.offFill)
                    .clipShape(UnevenRoundedRectangle(topLeadingRadius: 3, topTrailingRadius: 3))
                }
            }

            RuleMark(y: .value("Target", target))
                .foregroundStyle(Color.inkSecondary)
                .lineStyle(StrokeStyle(lineWidth: 1))
                .annotation(position: .top, alignment: .trailing, spacing: 2) {
                    Text("\(HoursFormatter.target(target)) target")
                        .font(.rounded(10, .medium))
                        .foregroundStyle(Color.inkSecondary)
                }
        }
        .chartXScale(domain: month.interval.start...month.interval.end)
        .chartYScale(domain: 0...top)
        .chartXAxis {
            // A rule where each week begins, and its date under Monday's column.
            AxisMarks(values: mondays) { _ in
                AxisGridLine(stroke: StrokeStyle(lineWidth: 1))
                    .foregroundStyle(Color.hairline)
            }
            AxisMarks(values: mondays.map { $0.addingTimeInterval(12 * 3600) }) { value in
                AxisValueLabel(anchor: .top) {
                    if let date = value.as(Date.self) {
                        Text(date.formatted(.dateTime.day()))
                            .font(.rounded(10, .medium))
                            .foregroundStyle(Color.inkTertiary)
                    }
                }
            }
        }
        .chartYAxis {
            AxisMarks(position: .leading, values: Array(stride(from: 0, through: top, by: 4))) { value in
                AxisGridLine(stroke: StrokeStyle(lineWidth: 1))
                    .foregroundStyle(Color.hairline)
                AxisValueLabel {
                    if let hours = value.as(Double.self) {
                        Text("\(Int(hours))h")
                            .font(.rounded(10, .medium))
                            .foregroundStyle(Color.inkTertiary)
                    }
                }
            }
        }
        .chartLegend(.hidden)
        .chartOverlay { proxy in
            GeometryReader { geometry in
                Rectangle()
                    .fill(.clear)
                    .contentShape(Rectangle())
                    .onContinuousHover { phase in
                        switch phase {
                        case .active(let location):
                            hoveredDate = date(at: location, proxy: proxy, geometry: geometry, in: month)
                        case .ended:
                            hoveredDate = nil
                        }
                    }
                    .onTapGesture { location in
                        if let date = date(at: location, proxy: proxy, geometry: geometry, in: month) {
                            vm.selectedDate = date
                        }
                    }
            }
        }
        .accessibilityLabel("Hours worked each day")
    }

    private func date(at location: CGPoint, proxy: ChartProxy, geometry: GeometryProxy, in month: Period) -> Date? {
        guard let plotFrame = proxy.plotFrame else { return nil }
        let x = location.x - geometry[plotFrame].origin.x
        guard let date: Date = proxy.value(atX: x) else { return nil }
        let day = vm.ledger.calendar.startOfDay(for: date)
        return month.dates.contains(day) ? day : nil
    }

    private func weekends(in month: Period, calendar: Calendar) -> [DateInterval] {
        month.dates
            .filter { Ledger.weekday(of: $0, in: calendar) >= 6 }
            .compactMap { calendar.dateInterval(of: .day, for: $0) }
    }

    // MARK: - Readout

    /// The hovered day, or the selected one when it falls in this month.
    private func focusDate(in month: Period) -> Date? {
        if let hoveredDate { return hoveredDate }
        let selected = vm.ledger.calendar.startOfDay(for: vm.selectedDate)
        return month.dates.contains(selected) ? selected : nil
    }

    @ViewBuilder
    private func readout(for date: Date?) -> some View {
        if let date {
            let log = vm.ledger.day(on: date)
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                Text(DayFormat.medium(date))
                    .font(.system(size: 12, weight: .medium))
                    .foregroundStyle(Color.ink)
                if let log, log.isOffOnly {
                    readoutNote("Day off")
                } else if let log {
                    let balance = log.balance(dailyTarget: vm.dailyTarget)
                    HoursText(hours: log.workedHours, size: 12)
                    HoursText(hours: balance, signed: true, size: 12, color: .balanceText(for: balance))
                    if log.offCreditHours > 0 {
                        readoutNote("\(HoursFormatter.compact(log.offCreditHours)) time off")
                    }
                } else {
                    readoutNote("Nothing logged")
                }
            }
            .lineLimit(1)
            .accessibilityElement(children: .combine)
        }
    }

    private func readoutNote(_ text: String) -> some View {
        Text(text)
            .font(.system(size: 12))
            .foregroundStyle(Color.inkSecondary)
    }
}
