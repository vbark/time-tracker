import SwiftUI
import TimeTrackerLedger

/// When each weekday usually starts and finishes, across the whole log.
struct TypicalWeekSection: View {
    let ledger: Ledger

    private let metrics = StripMetrics(leading: 34, trailing: 140, spacing: 10)

    var body: some View {
        let profiles = ledger.weekdayProfiles
        let domain = HourDomain.fitting(profiles.map {
            Session(startMinute: $0.earliestStartMinute, endMinute: min($0.latestEndMinute, 24 * 60))
        })

        VStack(alignment: .leading, spacing: 14) {
            SectionTitle(title: "A typical week")

            StripTable(domain: domain, metrics: metrics) {
                ForEach(profiles) { profile in
                    row(for: profile, domain: domain)
                }
            }

            Text("Bars run from the usual start to the usual finish (the median). The thin line reaches the earliest start and the latest finish. Hours are the average worked.")
                .font(.system(size: 11))
                .foregroundStyle(Color.inkSecondary)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    private func row(for profile: WeekdayProfile, domain: HourDomain) -> some View {
        let range = "\(ClockFormat.string(minutes: profile.typicalStartMinute)) – \(ClockFormat.string(minutes: profile.typicalEndMinute))"
        let name = Calendar.current.weekdaySymbols[profile.weekday % 7]
        let description = "\(name)s usually run \(range), over \(profile.dayCount) \(profile.dayCount == 1 ? "day" : "days")"

        return StripRow(
            metrics: metrics,
            strip: DayStrip(
                sessions: [Session(startMinute: profile.typicalStartMinute, endMinute: profile.typicalEndMinute)],
                whisker: profile.earliestStartMinute...max(profile.earliestStartMinute, profile.latestEndMinute),
                domain: domain,
                describe: { _ in description }
            )
        ) {
            Text(Calendar.current.shortWeekdaySymbols[profile.weekday % 7])
                .font(.system(size: 12))
                .foregroundStyle(Color.ink)
        } trailing: {
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                Text(range)
                    .font(.rounded(11))
                    .monospacedDigit()
                    .foregroundStyle(Color.inkSecondary)
                    .lineLimit(1)
                HoursText(hours: profile.averageHours, size: 12, weight: .medium)
                    .frame(width: 48, alignment: .trailing)
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(description)
        .accessibilityValue("\(HoursFormatter.spoken(profile.averageHours)) on average")
    }
}

/// Counts and averages over the whole log.
struct TotalsSection: View {
    let ledger: Ledger

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            SectionTitle(title: "Totals and averages")

            VStack(spacing: 0) {
                DetailRow(label: "Days worked") { count(ledger.total.workedDays) }
                divider
                DetailRow(label: "Days off") { count(ledger.total.offDays) }
                divider
                DetailRow(label: "Average day") {
                    HoursText(hours: ledger.total.averagePerWorkedDay)
                }
                divider
                DetailRow(label: "Average week") {
                    HoursText(hours: ledger.averageWeeklyHours)
                }
                .help("Hours worked across \(ledger.trackedWeekCount) weeks with entries")
                divider
                DetailRow(label: "Average month") {
                    HoursText(hours: ledger.averageMonthlyHours)
                }
                .help("Hours worked across \(ledger.trackedMonthCount) months with entries")
                if let longest = ledger.longestDay {
                    divider
                    DetailRow(label: "Longest day") {
                        HStack(alignment: .firstTextBaseline, spacing: 8) {
                            Text(longest.date.formatted(.dateTime.day().month(.abbreviated).year()))
                                .font(.system(size: 12))
                                .foregroundStyle(Color.inkSecondary)
                            HoursText(hours: longest.workedHours)
                        }
                    }
                }
            }
        }
    }

    private var divider: some View {
        Rectangle()
            .fill(Color.hairline.opacity(0.6))
            .frame(height: 1)
    }

    private func count(_ value: Int) -> some View {
        Text(value.formatted())
            .font(.rounded(13, .semibold))
            .monospacedDigit()
            .foregroundStyle(Color.ink)
    }
}
