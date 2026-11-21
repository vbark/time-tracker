import SwiftUI

/// The live timer: elapsed time, what it means for today, and the one button.
struct TimerView: View {
    let vm: TimeTrackerViewModel
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        HStack(alignment: .center, spacing: 16) {
            VStack(alignment: .leading, spacing: 2) {
                Text(vm.timerDisplay)
                    .font(.rounded(44, .medium))
                    .monospacedDigit()
                    .foregroundStyle(vm.timerIsRunning ? Color.ink : Color.inkTertiary)
                    .contentTransition(.numericText())
                    .animation(reduceMotion ? nil : .easeInOut(duration: 0.15), value: vm.timerDisplay)
                    .accessibilityLabel("Timer")
                    .accessibilityValue(vm.timerIsRunning ? vm.timerDisplay : "Stopped")

                TimerStatusLine(vm: vm)
            }

            Spacer(minLength: 8)

            VStack(spacing: 4) {
                Button(action: vm.toggleTimer) {
                    Label(
                        vm.timerIsRunning ? "Stop" : "Start",
                        systemImage: vm.timerIsRunning ? "stop.fill" : "play.fill"
                    )
                    .frame(minWidth: 64)
                }
                .buttonStyle(ProminentButtonStyle(
                    fill: vm.timerIsRunning ? .ink : .accent,
                    label: vm.timerIsRunning ? .appBackground : .onAccent,
                    height: 38
                ))
                .help(vm.timerIsRunning ? "Stop the timer and log the session (⌘T)" : "Start the timer (⌘T)")

                if !vm.timerIsRunning {
                    BackdatedStartButtons(vm: vm)
                }
            }
        }
        .padding(.leading, 20)
        .padding(.trailing, 16)
        .padding(.vertical, 14)
        .card()
    }
}

/// One line under the timer: whether it runs, and what that means for today's target.
struct TimerStatusLine: View {
    let vm: TimeTrackerViewModel

    var body: some View {
        HStack(spacing: 6) {
            Circle()
                .fill(vm.timerIsRunning ? Color.positive : Color.inkTertiary.opacity(0.5))
                .frame(width: 7, height: 7)
                .accessibilityHidden(true)
            Text(headline)
                .foregroundStyle(Color.inkSecondary)
            if let outlook {
                Text(outlook)
                    .foregroundStyle(Color.ink)
            }
        }
        .font(.system(size: 12))
        .monospacedDigit()
        .lineLimit(1)
    }

    private var headline: String {
        guard vm.timerIsRunning, let start = vm.timerStartTime else { return "Not running" }
        return "Since \(DateFormatter.hourMinute.string(from: start))"
    }

    /// What the timer means for today. Nil when there is nothing useful to add.
    private var outlook: String? {
        let today = vm.today
        guard today.owedHours > 0 else { return nil }
        let target = HoursFormatter.target(today.owedHours)

        if vm.timerIsRunning {
            guard vm.liveSession(on: vm.now) != nil else { return nil }
            if today.remainingHours > 0, let reachedAt = today.targetReachedAt {
                return "\(target) reached at \(DateFormatter.hourMinute.string(from: reachedAt))"
            }
            return "\(target) reached, \(HoursFormatter.compact(-today.remainingHours)) over"
        }

        if today.workedHours == 0 { return nil }
        return today.remainingHours > 0
            ? "\(HoursFormatter.compact(today.remainingHours)) left today"
            : "Today's \(target) is done"
    }
}

/// Starts the timer a few minutes in the past, for when work began before pressing Start.
struct BackdatedStartButtons: View {
    let vm: TimeTrackerViewModel

    var body: some View {
        HStack(spacing: 0) {
            ForEach(TimeTrackerViewModel.backdateOptions, id: \.self) { minutes in
                Button("\u{2212}\(minutes)m") {
                    vm.startTimer(minutesAgo: minutes)
                }
                .buttonStyle(QuietButtonStyle(color: .inkSecondary))
                .monospacedDigit()
                .help("Start the timer as if you began \(minutes) minutes ago")
                .accessibilityLabel("Start \(minutes) minutes ago")
            }
        }
    }
}
