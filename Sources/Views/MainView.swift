import SwiftUI

struct MainView: View {
    @Bindable var vm: TimeTrackerViewModel
    @AppStorage("detailPane") private var pane = DetailPane.timer

    var body: some View {
        NavigationSplitView {
            sidebar
                .navigationSplitViewColumnWidth(min: 252, ideal: 276, max: 312)
        } detail: {
            detail
        }
        .toolbar {
            TrackerToolbar(vm: vm, pane: $pane)
        }
        .background(Color.appBackground)
    }

    // MARK: - Sidebar

    private var sidebar: some View {
        VStack(alignment: .leading, spacing: 22) {
            BalanceHeader(vm: vm)
            CalendarCardView(vm: vm)
            StorageWarning(storage: vm.storage, reload: vm.refreshData)
            Spacer(minLength: 0)
        }
        .padding(.horizontal, 16)
        .padding(.top, 8)
        .padding(.bottom, 16)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .background(Color.appChrome)
    }

    // MARK: - Detail

    private var detail: some View {
        Group {
            switch pane {
            case .timer:
                TimerPane(vm: vm)
            case .statistics:
                StatisticsView(vm: vm) { pane = .timer }
            }
        }
        .frame(minWidth: 520)
        .background(Color.appBackground)
    }
}

/// The timer, the selected day, and its entries. Side by side when there is room.
private struct TimerPane: View {
    @Bindable var vm: TimeTrackerViewModel
    @State private var width: CGFloat = 0

    var body: some View {
        // One layout that changes shape, rather than two branches: the entry form keeps
        // what was typed into it when the window is resized across the breakpoint.
        let layout = width >= 880
            ? AnyLayout(HStackLayout(alignment: .top, spacing: 32))
            : AnyLayout(VStackLayout(alignment: .leading, spacing: 24))

        ScrollView {
            layout {
                VStack(alignment: .leading, spacing: 24) {
                    TimerView(vm: vm)
                    DaySummaryView(vm: vm)
                }
                .frame(maxWidth: .infinity)

                EntriesListView(vm: vm)
                    .frame(maxWidth: .infinity)
            }
            .frame(maxWidth: 1120)
            .padding(.horizontal, 24)
            .padding(.top, 8)
            .padding(.bottom, 24)
            .frame(maxWidth: .infinity)
        }
        .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { width = $0 }
    }
}

/// Says so when the time log could not be read or saved cleanly.
struct StorageWarning: View {
    let storage: StorageService
    var reload: (() -> Void)?

    var body: some View {
        if storage.hasWarning {
            HStack(alignment: .firstTextBaseline, spacing: 6) {
                Image(systemName: "exclamationmark.triangle.fill")
                    .foregroundStyle(Color.attention)
                Text(storage.statusMessage)
                    .foregroundStyle(Color.attentionText)
                    .fixedSize(horizontal: false, vertical: true)
                if let reload {
                    Spacer(minLength: 0)
                    Button("Reload", action: reload)
                        .buttonStyle(QuietButtonStyle())
                }
            }
            .font(.system(size: 11))
        }
    }
}
