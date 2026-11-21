import SwiftUI
import TimeTrackerLedger

/// The hours a set of day strips spans, snapped to whole hours.
struct HourDomain: Equatable {
    var startMinute: Int
    var endMinute: Int

    /// 07:00 to 18:00, stretched to whole hours when sessions reach further.
    static func fitting(_ sessions: some Sequence<Session>, including minutes: [Int] = []) -> HourDomain {
        var low = 7 * 60
        var high = 18 * 60
        for session in sessions {
            low = min(low, session.startMinute)
            high = max(high, session.endMinute)
        }
        for minute in minutes {
            low = min(low, minute)
            high = max(high, minute)
        }
        low = max(0, low / 60 * 60)
        high = min(24 * 60, (high + 59) / 60 * 60)
        return HourDomain(startMinute: low, endMinute: max(high, low + 60))
    }

    var length: Int { endMinute - startMinute }

    /// Where a minute falls along the strip, from 0 to 1.
    func position(of minute: Int) -> Double {
        min(1, max(0, Double(minute - startMinute) / Double(length)))
    }

    func contains(_ minute: Int) -> Bool {
        (startMinute...endMinute).contains(minute)
    }

    /// Whole hours to label, thinned until neighbours sit at least `minSpacing` apart.
    func ticks(width: CGFloat, minSpacing: CGFloat = 38) -> [Int] {
        let hours = length / 60
        guard hours > 0, width > 0 else { return [] }
        let perHour = width / CGFloat(hours)
        let step = [1, 2, 3, 4, 6, 12].first { CGFloat($0) * perHour >= minSpacing } ?? 12
        let first = (startMinute / 60 + step - 1) / step * step
        return stride(from: first, through: endMinute / 60, by: step).map { $0 * 60 }
    }
}

/// One day's sessions laid out on an hour axis: the visual form of a timesheet row.
struct DayStrip: View {
    var sessions: [Session] = []
    /// The running timer, drawn lighter because it is not logged yet.
    var live: Session?
    /// Marks the present on today's strip.
    var nowMinute: Int?
    /// A thin line behind the blocks, for showing a range around a typical span.
    var whisker: ClosedRange<Int>?
    let domain: HourDomain
    var barHeight: CGFloat = 12
    var workFill = Color.workFill
    var describe: (Session) -> String = DayStrip.describe

    var body: some View {
        GeometryReader { geometry in
            let width = geometry.size.width
            ZStack(alignment: .leading) {
                RoundedRectangle(cornerRadius: 3, style: .continuous)
                    .fill(Color.track)
                    .frame(height: barHeight)

                if let whisker {
                    let start = domain.position(of: whisker.lowerBound) * width
                    let end = domain.position(of: whisker.upperBound) * width
                    Capsule()
                        .fill(Color.inkTertiary.opacity(0.55))
                        .frame(width: max(2, end - start), height: 2)
                        .offset(x: start)
                }

                ForEach(Array(sessions.enumerated()), id: \.offset) { _, session in
                    block(session, width: width)
                        .foregroundStyle(session.isOff ? Color.offFill : workFill)
                        .help(describe(session))
                }

                if let live {
                    block(live, width: width)
                        .foregroundStyle(workFill.opacity(0.45))
                        .help("Timer running since \(ClockFormat.string(minutes: live.startMinute))")
                }

                if let nowMinute, domain.contains(nowMinute) {
                    Capsule()
                        .fill(Color.ink)
                        .frame(width: 2, height: barHeight + 8)
                        .offset(x: domain.position(of: nowMinute) * width - 1)
                        .help("Now")
                }
            }
            .frame(maxHeight: .infinity)
        }
        .frame(height: barHeight + 8)
    }

    /// A block trimmed by the surface gap, so sessions that touch still read as two.
    private func block(_ session: Session, width: CGFloat) -> some View {
        let start = domain.position(of: session.startMinute) * width
        let end = domain.position(of: session.endMinute) * width
        return RoundedRectangle(cornerRadius: 3, style: .continuous)
            .frame(width: max(2, end - start - 2), height: barHeight)
            .offset(x: start)
    }

    nonisolated static func describe(_ session: Session) -> String {
        let range = "\(ClockFormat.string(minutes: session.startMinute)) – \(ClockFormat.string(minutes: session.endMinute))"
        let length = HoursFormatter.compact(session.durationHours)
        return session.isOff ? "Time off \(range), \(length) credit" : "\(range), \(length)"
    }
}

/// Column widths shared by an hour axis and the strip rows beneath it.
struct StripMetrics {
    var leading: CGFloat = 52
    var trailing: CGFloat = 104
    var spacing: CGFloat = 10
}

/// Hour labels above a stack of strip rows, with hairlines running down through them.
struct StripTable<Rows: View>: View {
    let domain: HourDomain
    var metrics = StripMetrics()
    @ViewBuilder var rows: Rows

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            columns {
                HourAxis(domain: domain)
            }
            VStack(spacing: 0) {
                rows
            }
            .background {
                columns {
                    HourGrid(domain: domain)
                }
            }
        }
    }

    private func columns(@ViewBuilder strip: () -> some View) -> some View {
        HStack(spacing: metrics.spacing) {
            Color.clear.frame(width: metrics.leading, height: 1)
            strip()
            Color.clear.frame(width: metrics.trailing, height: 1)
        }
    }
}

/// One row of a `StripTable`: a label, the strip, and figures at the trailing edge.
struct StripRow<Leading: View, Trailing: View>: View {
    var metrics = StripMetrics()
    var isHighlighted = false
    let strip: DayStrip
    @ViewBuilder var leading: Leading
    @ViewBuilder var trailing: Trailing

    var body: some View {
        HStack(spacing: metrics.spacing) {
            // Fixed columns, so every strip in a table starts and ends at the same x
            // whether or not its row has figures.
            Color.clear
                .frame(width: metrics.leading, height: 1)
                .overlay(alignment: .leading) { leading.fixedSize() }
            strip
            Color.clear
                .frame(width: metrics.trailing, height: 1)
                .overlay(alignment: .trailing) { trailing.fixedSize() }
        }
        .padding(.vertical, 2)
        .background {
            if isHighlighted {
                RoundedRectangle(cornerRadius: 6, style: .continuous)
                    .fill(Color.accent.opacity(0.1))
                    .padding(.horizontal, -6)
            }
        }
        .contentShape(Rectangle())
    }
}

private struct HourAxis: View {
    let domain: HourDomain

    var body: some View {
        GeometryReader { geometry in
            let width = geometry.size.width
            ForEach(domain.ticks(width: width), id: \.self) { minute in
                Text(String(format: "%02d", minute / 60 % 24))
                    .font(.system(size: 10, weight: .medium, design: .rounded))
                    .monospacedDigit()
                    .foregroundStyle(Color.inkTertiary)
                    .fixedSize()
                    .position(x: domain.position(of: minute) * width, y: 7)
            }
        }
        .frame(height: 14)
        .accessibilityHidden(true)
    }
}

private struct HourGrid: View {
    let domain: HourDomain

    var body: some View {
        GeometryReader { geometry in
            let width = geometry.size.width
            ForEach(domain.ticks(width: width), id: \.self) { minute in
                Rectangle()
                    .fill(Color.hairline.opacity(0.6))
                    .frame(width: 1)
                    .offset(x: domain.position(of: minute) * width - 0.5)
            }
        }
        .accessibilityHidden(true)
    }
}
