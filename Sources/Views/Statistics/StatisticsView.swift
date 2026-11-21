import SwiftUI
import TimeTrackerLedger

/// The statistics pane: the selected week as a timesheet, the selected month day by
/// day, and the whole log as a running balance. The sidebar calendar drives all three.
struct StatisticsView: View {
    let vm: TimeTrackerViewModel
    let showTimer: () -> Void

    @State private var width: CGFloat = 0

    var body: some View {
        ScrollView {
            Group {
                if vm.ledger.isEmpty {
                    emptyState
                } else if width >= 900 {
                    wideLayout
                } else {
                    narrowLayout
                }
            }
            .frame(maxWidth: 1180)
            .padding(.horizontal, 24)
            .padding(.top, 8)
            .padding(.bottom, 28)
            .frame(maxWidth: .infinity)
        }
        .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { width = $0 }
    }

    private var narrowLayout: some View {
        VStack(alignment: .leading, spacing: 24) {
            WeekSection(vm: vm)
            rule
            MonthSection(vm: vm)
            rule
            BalanceSection(vm: vm)
            rule
            TypicalWeekSection(ledger: vm.ledger)
            rule
            TotalsSection(ledger: vm.ledger)
        }
    }

    private var wideLayout: some View {
        VStack(alignment: .leading, spacing: 26) {
            HStack(alignment: .top, spacing: 40) {
                WeekSection(vm: vm)
                    .frame(maxWidth: .infinity)
                MonthSection(vm: vm)
                    .frame(maxWidth: .infinity)
            }
            rule
            BalanceSection(vm: vm)
            rule
            HStack(alignment: .top, spacing: 40) {
                TypicalWeekSection(ledger: vm.ledger)
                    .frame(maxWidth: .infinity)
                TotalsSection(ledger: vm.ledger)
                    .frame(maxWidth: .infinity)
            }
        }
    }

    private var rule: some View {
        Rectangle()
            .fill(Color.hairline)
            .frame(height: 1)
    }

    private var emptyState: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Nothing to chart yet")
                .font(.rounded(20, .semibold))
                .foregroundStyle(Color.ink)
            Text("Statistics build up from your entries. Start the timer or log a day by hand, and your week, month and balance appear here.")
                .font(.system(size: 13))
                .foregroundStyle(Color.inkSecondary)
                .fixedSize(horizontal: false, vertical: true)
            Button("Show timer", action: showTimer)
                .buttonStyle(ProminentButtonStyle())
                .padding(.top, 4)
        }
        .frame(maxWidth: 420, alignment: .leading)
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.top, 24)
    }
}

/// A period's name with its hours and balance: the header every section opens with.
struct PeriodHeader: View {
    let title: String
    var detail: String?
    let workedHours: Double
    /// Hours the whole period asks for. Nil shows the plain total.
    var targetHours: Double?
    let balance: Double
    var balanceHelp = ""

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            SectionTitle(title: title, detail: detail)

            HStack(alignment: .firstTextBaseline, spacing: 6) {
                HoursText(
                    hours: workedHours,
                    precision: targetHours == nil ? .hours : .minutes,
                    size: 24,
                    tabular: false
                )
                if let targetHours {
                    TargetText(hours: targetHours)
                } else {
                    Text("worked")
                        .font(.system(size: 13))
                        .foregroundStyle(Color.inkSecondary)
                }

                Spacer(minLength: 12)

                HStack(alignment: .firstTextBaseline, spacing: 5) {
                    Text("Balance")
                        .font(.system(size: 12))
                        .foregroundStyle(Color.inkSecondary)
                    HoursText(hours: balance, signed: true, size: 15, color: .balanceText(for: balance))
                }
                .help(balanceHelp)
                .accessibilityElement(children: .combine)
            }
        }
    }
}

/// A keyed swatch for charts that draw more than one kind of mark.
struct LegendKey: View {
    let color: Color
    let label: String

    var body: some View {
        HStack(spacing: 5) {
            RoundedRectangle(cornerRadius: 2, style: .continuous)
                .fill(color)
                .frame(width: 9, height: 9)
            Text(label)
                .font(.system(size: 11))
                .foregroundStyle(Color.inkSecondary)
        }
        .accessibilityElement(children: .combine)
    }
}
