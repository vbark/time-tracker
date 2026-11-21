import Charts
import SwiftUI
import TimeTrackerLedger

/// The whole log as a running balance: hours banked above zero, hours owed below.
struct BalanceSection: View {
    let vm: TimeTrackerViewModel

    @State private var hoveredDate: Date?

    var body: some View {
        let ledger = vm.ledger
        let history = ledger.balanceHistory

        VStack(alignment: .leading, spacing: 14) {
            PeriodHeader(
                title: "All time",
                detail: history.first.map { "since \($0.date.formatted(.dateTime.day().month(.wide).year()))" },
                workedHours: ledger.total.workedHours,
                balance: ledger.total.balance,
                balanceHelp: "Every logged day, against the daily target"
            )

            if let first = history.first, let last = history.last {
                let focus = focusDate(first: first.date, last: last.date)

                chart(history: history, focus: focus)
                    .frame(height: 190)

                readout(for: focus)
                    .frame(height: 18)
            }
        }
    }

    // MARK: - Chart

    private func chart(history: [BalancePoint], focus: Date) -> some View {
        let values = history.map(\.balance)
        let low = min(0, values.min() ?? 0)
        let high = max(0, values.max() ?? 0)
        let padding = max(1, (high - low) * 0.1)
        let focusBalance = vm.ledger.balance(asOf: focus)

        return Chart {
            ForEach(history) { point in
                AreaMark(
                    x: .value("Date", point.date),
                    yStart: .value("Zero", 0),
                    yEnd: .value("Above zero", max(0, point.balance)),
                    series: .value("Side", "Banked")
                )
                .foregroundStyle(Color.positive.opacity(0.16))

                AreaMark(
                    x: .value("Date", point.date),
                    yStart: .value("Zero", 0),
                    yEnd: .value("Below zero", min(0, point.balance)),
                    series: .value("Side", "Owed")
                )
                .foregroundStyle(Color.negative.opacity(0.16))
            }

            RuleMark(y: .value("Zero", 0))
                .foregroundStyle(Color.inkSecondary)
                .lineStyle(StrokeStyle(lineWidth: 1))

            ForEach(history) { point in
                LineMark(
                    x: .value("Date", point.date),
                    y: .value("Balance", point.balance)
                )
                .foregroundStyle(Color.ink)
                .lineStyle(StrokeStyle(lineWidth: 2, lineCap: .round, lineJoin: .round))
            }

            RuleMark(x: .value("Date", focus))
                .foregroundStyle(Color.accent.opacity(hoveredDate == nil ? 0.5 : 0.9))
                .lineStyle(StrokeStyle(lineWidth: 1))

            // A ring in the surface colour keeps the marker clear of the line.
            PointMark(x: .value("Date", focus), y: .value("Balance", focusBalance))
                .symbolSize(150)
                .foregroundStyle(Color.appBackground)
            PointMark(x: .value("Date", focus), y: .value("Balance", focusBalance))
                .symbolSize(64)
                .foregroundStyle(Color.accent)
        }
        .chartXScale(range: .plotDimension(endPadding: 8))
        .chartYScale(domain: (low - padding)...(high + padding))
        .chartXAxis {
            AxisMarks(values: .automatic(desiredCount: 6)) { value in
                AxisGridLine(stroke: StrokeStyle(lineWidth: 1))
                    .foregroundStyle(Color.hairline)
                AxisValueLabel {
                    if let date = value.as(Date.self) {
                        Text(Self.monthLabel(date, isFirst: value.index == 0))
                            .font(.rounded(10, .medium))
                            .foregroundStyle(Color.inkTertiary)
                    }
                }
            }
        }
        .chartYAxis {
            AxisMarks(position: .leading, values: .automatic(desiredCount: 5)) { value in
                AxisGridLine(stroke: StrokeStyle(lineWidth: 1))
                    .foregroundStyle(Color.hairline)
                AxisValueLabel {
                    if let hours = value.as(Double.self) {
                        Text(Self.axisLabel(hours))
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
                            hoveredDate = date(at: location, proxy: proxy, geometry: geometry)
                        case .ended:
                            hoveredDate = nil
                        }
                    }
                    .onTapGesture { location in
                        if let date = date(at: location, proxy: proxy, geometry: geometry) {
                            vm.selectedDate = date
                        }
                    }
            }
        }
        .accessibilityLabel("Running balance over time")
    }

    /// "Mar", with the year on the first label and on each January.
    private static func monthLabel(_ date: Date, isFirst: Bool) -> String {
        let isJanuary = Calendar.current.component(.month, from: date) == 1
        return isFirst || isJanuary
            ? date.formatted(.dateTime.month(.abbreviated).year())
            : date.formatted(.dateTime.month(.abbreviated))
    }

    private static func axisLabel(_ hours: Double) -> String {
        let rounded = Int(hours.rounded())
        if rounded == 0 { return "0" }
        return "\(rounded > 0 ? "+" : "−")\(abs(rounded))h"
    }

    private func date(at location: CGPoint, proxy: ChartProxy, geometry: GeometryProxy) -> Date? {
        guard let plotFrame = proxy.plotFrame else { return nil }
        let x = location.x - geometry[plotFrame].origin.x
        guard let date: Date = proxy.value(atX: x) else { return nil }
        return vm.ledger.calendar.startOfDay(for: date)
    }

    // MARK: - Readout

    /// The hovered date, or the selected one, kept inside the logged range.
    private func focusDate(first: Date, last: Date) -> Date {
        let date = hoveredDate ?? vm.ledger.calendar.startOfDay(for: vm.selectedDate)
        return min(max(date, first), last)
    }

    private func readout(for date: Date) -> some View {
        let balance = vm.ledger.balance(asOf: date)
        let log = vm.ledger.day(on: date)

        return HStack(alignment: .firstTextBaseline, spacing: 8) {
            Text(DayFormat.medium(date))
                .font(.system(size: 12, weight: .medium))
                .foregroundStyle(Color.ink)
            HoursText(hours: balance, signed: true, size: 12, color: .balanceText(for: balance))
            if let log, !log.isOffOnly {
                let change = log.balance(dailyTarget: vm.dailyTarget)
                HStack(alignment: .firstTextBaseline, spacing: 4) {
                    HoursText(hours: change, signed: true, size: 12, weight: .regular, color: .inkSecondary)
                    Text("that day")
                        .font(.system(size: 12))
                        .foregroundStyle(Color.inkSecondary)
                }
            }
            Spacer(minLength: 0)
        }
        .lineLimit(1)
        .accessibilityElement(children: .combine)
    }
}
