import SwiftUI

@main
struct TimeTrackerApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate
    @State private var vm = TimeTrackerViewModel()
    @AppStorage("detailPane") private var pane = DetailPane.timer

    var body: some Scene {
        Window("Time Tracker", id: AppWindowID.main) {
            MainView(vm: vm)
                .background(WindowConfigurator())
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
                .background(WindowConfigurator())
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

/// Applies window chrome. It never sets the window's size: doing that from a SwiftUI update
/// resizes in a loop, and undoes the size the window was left at.
private struct WindowConfigurator: NSViewRepresentable {
    func makeNSView(context: Context) -> WindowConfigNSView { WindowConfigNSView() }

    func updateNSView(_ nsView: WindowConfigNSView, context: Context) {
        nsView.applyChromeIfPossible()
    }
}

private final class WindowConfigNSView: NSView {
    override func viewDidMoveToWindow() {
        super.viewDidMoveToWindow()
        applyChromeIfPossible()
    }

    func applyChromeIfPossible() {
        guard let window else { return }
        AppWindowController.configureWindowChrome(window)
    }
}
