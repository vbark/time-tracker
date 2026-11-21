import SwiftUI

@main
struct TimeTrackerApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate
    @State private var vm = TimeTrackerViewModel()
    @AppStorage("detailPane") private var pane = DetailPane.timer

    var body: some Scene {
        Window("Time Tracker", id: AppWindowID.main) {
            MainView(vm: vm)
                .timeTrackerWindowStyle(applyDefaultSize: true)
                .tint(Color.accent)
        }
        .defaultSize(
            width: AppWindowController.defaultSize.width,
            height: AppWindowController.defaultSize.height
        )
        .windowResizability(.contentMinSize)
        .windowToolbarStyle(.unified(showsTitle: false))
        .commands {
            appCommands
        }

        MenuBarExtra {
            MenuBarView(vm: vm)
                .tint(Color.accent)
        } label: {
            if vm.timerIsRunning {
                Label(vm.timerDisplay, systemImage: "clock.fill")
            } else {
                Label("Time Tracker", systemImage: "clock")
            }
        }
        .menuBarExtraStyle(.window)

        Settings {
            StorageSettingsView(vm: vm)
                .timeTrackerWindowStyle(applyDefaultSize: false)
                .tint(Color.accent)
        }
    }

    @CommandsBuilder
    private var appCommands: some Commands {
        CommandGroup(replacing: .newItem) {
            Button("Add Entry…") {
                pane = .timer
                vm.isAddingEntry = true
                AppWindowController.openMainWindow()
            }
            .keyboardShortcut("n", modifiers: .command)
        }

        CommandMenu("Tracker") {
            Button(vm.timerIsRunning ? "Stop Timer" : "Start Timer") {
                vm.toggleTimer()
            }
            .keyboardShortcut("t", modifiers: .command)

            ForEach(TimeTrackerViewModel.backdateOptions, id: \.self) { minutes in
                Button("Start Timer \(minutes) Minutes Ago") {
                    vm.startTimer(minutesAgo: minutes)
                }
                .disabled(vm.timerIsRunning)
            }

            Divider()

            Button("Show Timer") {
                pane = .timer
            }
            .keyboardShortcut("1", modifiers: .command)

            Button("Show Statistics") {
                pane = .statistics
            }
            .keyboardShortcut("2", modifiers: .command)

            Divider()

            // Escape closes the add-entry form when it is open, and otherwise jumps to today.
            Button(vm.isAddingEntry ? "Close Entry Form" : "Go to Today") {
                if vm.isAddingEntry {
                    vm.isAddingEntry = false
                } else {
                    vm.goToToday()
                }
            }
            .keyboardShortcut(.escape, modifiers: [])

            Button("Refresh Data") {
                vm.refreshData()
            }
            .keyboardShortcut("r", modifiers: .command)
        }
    }
}

private extension View {
    func timeTrackerWindowStyle(applyDefaultSize: Bool) -> some View {
        background(WindowConfigurator(applyDefaultSize: applyDefaultSize))
    }
}

/// Applies window chrome without driving a SwiftUI layout loop.
/// Default size is applied once in `viewDidMoveToWindow`, never from a
/// repeating `updateNSView` → `setContentSize` cycle.
private struct WindowConfigurator: NSViewRepresentable {
    var applyDefaultSize: Bool

    func makeNSView(context: Context) -> WindowConfigNSView {
        let view = WindowConfigNSView()
        view.applyDefaultSize = applyDefaultSize
        return view
    }

    func updateNSView(_ nsView: WindowConfigNSView, context: Context) {
        nsView.applyDefaultSize = applyDefaultSize
        nsView.applyChromeIfPossible()
    }
}

private final class WindowConfigNSView: NSView {
    var applyDefaultSize = false
    private var didApplyDefaultSize = false

    override func viewDidMoveToWindow() {
        super.viewDidMoveToWindow()
        applyChromeIfPossible()
        applyDefaultSizeIfNeeded()
    }

    func applyChromeIfPossible() {
        guard let window else { return }
        AppWindowController.configureWindowChrome(window)
        applyDefaultSizeIfNeeded()
    }

    private func applyDefaultSizeIfNeeded() {
        guard applyDefaultSize, !didApplyDefaultSize, let window else { return }
        AppWindowController.applyDefaultFrameIfNeeded(to: window)
        didApplyDefaultSize = true
    }
}
