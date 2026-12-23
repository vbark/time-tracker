import SwiftUI

/// The live timer: elapsed time, what it means for today, and the one button.
struct TimerView: View {
    let vm: TimeTrackerViewModel

    var body: some View {
        HStack(alignment: .center, spacing: 16) {
            VStack(alignment: .leading, spacing: 2) {
                Text(vm.timerDisplay)
                    .font(.rounded(44, .medium))
                    .monospacedDigit()
                    .foregroundStyle(vm.timerIsRunning ? Color.ink : Color.inkTertiary)
                    .accessibilityLabel("Timer")
                    .accessibilityValue(vm.timerIsRunning ? vm.timerDisplay : "Stopped")

                TimerStatusLine(vm: vm, canMoveStart: true)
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
    /// Lets the start time be clicked to move it back.
    var canMoveStart = false

    var body: some View {
        HStack(spacing: 6) {
            Circle()
                .fill(vm.timerIsRunning ? Color.positive : Color.inkTertiary.opacity(0.5))
                .frame(width: 7, height: 7)
                .accessibilityHidden(true)
            if canMoveStart, let range = vm.earlierTimerStarts {
                MoveStartButton(vm: vm, title: headline, range: range)
            } else {
                Text(headline)
                    .foregroundStyle(Color.inkSecondary)
            }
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

/// The running timer's start, which opens a small form for moving it back.
private struct MoveStartButton: View {
    let vm: TimeTrackerViewModel
    let title: String
    let range: ClosedRange<Int>

    @State private var isOpen = false

    var body: some View {
        Button {
            isOpen = true
        } label: {
            HStack(spacing: 3) {
                Text(title)
                Image(systemName: "pencil")
                    .font(.system(size: 10, weight: .medium))
            }
            .foregroundStyle(Color.inkSecondary)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .help("Began earlier? Move the start back")
        .accessibilityLabel("\(title). Move the start back")
        .popover(isPresented: $isOpen, arrowEdge: .bottom) {
            MoveStartForm(range: range) { minute in
                vm.moveTimerStart(toMinute: minute)
                isOpen = false
            }
        }
    }
}

private struct MoveStartForm: View {
    let range: ClosedRange<Int>
    let move: (Int) -> Void

    @State private var picked: Date

    init(range: ClosedRange<Int>, move: @escaping (Int) -> Void) {
        self.range = range
        self.move = move
        _picked = State(initialValue: Self.date(range.upperBound))
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 8) {
                Text("Started at")
                    .font(.system(size: 12))
                TimePicker(label: "Started at", selection: $picked, range: Self.date(range.lowerBound)...Self.date(range.upperBound))
                Button("Move start") {
                    if let minute = ClockFormat.minutes(from: DateFormatter.formTime.string(from: picked)) {
                        move(minute)
                    }
                }
                .keyboardShortcut(.defaultAction)
                .disabled(picked >= Self.date(range.upperBound))
            }
            if range.lowerBound > 0 {
                Text("Not before \(ClockFormat.string(minutes: range.lowerBound)), when the previous entry ends.")
                    .font(.system(size: 11))
                    .foregroundStyle(Color.inkSecondary)
            }
        }
        .padding(14)
    }

    private static func date(_ minute: Int) -> Date {
        DateFormatter.formTime.date(from: ClockFormat.string(minutes: minute)) ?? .now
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
