import SwiftUI

struct MenuBarView: View {
    @Bindable var vm: TimeTrackerViewModel
    @Environment(\.openWindow) private var openWindow

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            header
                .padding(.horizontal, 16)
                .padding(.top, 14)
                .padding(.bottom, 12)

            timer
                .padding(.horizontal, 16)
                .padding(.bottom, 14)

            if vm.storage.hasWarning {
                StorageWarning(storage: vm.storage, reload: vm.refreshData)
                    .padding(.horizontal, 16)
                    .padding(.bottom, 12)
            }

            Divider()
                .overlay(Color.hairline)

            today
                .padding(.horizontal, 16)
                .padding(.vertical, 12)

            Divider()
                .overlay(Color.hairline)

            footer
                .padding(.horizontal, 8)
                .padding(.vertical, 6)
        }
        .frame(width: 272)
        .fixedSize(horizontal: false, vertical: true)
        .background(Color.appBackground)
        .background(MainWindowOpenHandler(openWindow: openWindow))
    }

    private var header: some View {
        HStack(alignment: .firstTextBaseline) {
            Text("Balance")
                .font(.system(size: 12, weight: .medium))
                .foregroundStyle(Color.inkSecondary)
            Spacer()
            HoursText(
                hours: vm.totalBalance,
                signed: true,
                size: 13,
                color: .balanceText(for: vm.totalBalance)
            )
        }
        .accessibilityElement(children: .combine)
    }

    private var timer: some View {
        VStack(alignment: .leading, spacing: 10) {
            VStack(alignment: .leading, spacing: 2) {
                Text(vm.timerDisplay)
                    .font(.rounded(30, .medium))
                    .monospacedDigit()
                    .foregroundStyle(vm.timerIsRunning ? Color.ink : Color.inkTertiary)
                    .accessibilityLabel("Timer")
                    .accessibilityValue(vm.timerIsRunning ? vm.timerDisplay : "Stopped")
                TimerStatusLine(vm: vm)
            }

            HStack(spacing: 4) {
                Button(action: vm.toggleTimer) {
                    Label(
                        vm.timerIsRunning ? "Stop" : "Start",
                        systemImage: vm.timerIsRunning ? "stop.fill" : "play.fill"
                    )
                    .frame(maxWidth: .infinity)
                }
                .buttonStyle(ProminentButtonStyle(
                    fill: vm.timerIsRunning ? .ink : .accent,
                    label: vm.timerIsRunning ? .appBackground : .onAccent,
                    height: 32
                ))

                if !vm.timerIsRunning {
                    BackdatedStartButtons(vm: vm)
                }
            }
        }
    }

    private var today: some View {
        let status = vm.today

        return VStack(alignment: .leading, spacing: 7) {
            HStack(alignment: .firstTextBaseline, spacing: 5) {
                Text("Today")
                    .font(.system(size: 12, weight: .medium))
                    .foregroundStyle(Color.inkSecondary)
                Spacer()
                HoursText(hours: status.workedHours, size: 13)
                TargetText(hours: status.owedHours, size: 12)
            }

            GeometryReader { geometry in
                ZStack(alignment: .leading) {
                    Capsule()
                        .fill(Color.track)
                    Capsule()
                        .fill(status.progress >= 1 ? Color.positive : Color.workFill)
                        .frame(width: max(status.workedHours > 0 ? 5 : 0, geometry.size.width * status.progress))
                }
            }
            .frame(height: 5)
            .accessibilityHidden(true)
        }
        .accessibilityElement(children: .combine)
    }

    private var footer: some View {
        HStack {
            Button("Open Time Tracker") {
                AppWindowController.openMainWindow()
            }
            .buttonStyle(QuietButtonStyle())

            Spacer()

            Button("Quit") {
                NSApplication.shared.terminate(nil)
            }
            .buttonStyle(QuietButtonStyle(color: .inkSecondary))
        }
    }
}
