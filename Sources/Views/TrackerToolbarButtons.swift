import SwiftUI
import UniformTypeIdentifiers

struct TrackerToolbar: ToolbarContent {
    let vm: TimeTrackerViewModel
    @Binding var pane: DetailPane

    var body: some ToolbarContent {
        ToolbarItem(placement: .principal) {
            Picker("View", selection: $pane) {
                ForEach(DetailPane.allCases) { pane in
                    Text(pane.title).tag(pane)
                }
            }
            .pickerStyle(.segmented)
            .labelsHidden()
            .help("Switch between the timer and statistics (⌘1, ⌘2)")
        }

        ToolbarItemGroup(placement: .primaryAction) {
            Button {
                vm.goToToday()
            } label: {
                Label("Today", systemImage: "calendar")
            }
            .help("Go to today (Esc)")

            Button {
                vm.refreshData()
            } label: {
                Label("Reload", systemImage: "arrow.clockwise")
            }
            .help("Reload the time log from disk (⌘R)")

            ExportToolbarButton(vm: vm)
        }
    }
}

private struct ExportToolbarButton: View {
    let vm: TimeTrackerViewModel
    @State private var showExporter = false
    @State private var exportContent = ""

    var body: some View {
        Button {
            exportContent = vm.exportData()
            showExporter = true
        } label: {
            Label("Export", systemImage: "square.and.arrow.up")
        }
        .help("Export every entry as a text file")
        .fileExporter(
            isPresented: $showExporter,
            document: TextExportDocument(content: exportContent),
            contentType: .plainText,
            defaultFilename: "time_export_\(DateFormatter.isoDate.string(from: .now)).txt"
        ) { _ in }
    }
}

struct TextExportDocument: FileDocument {
    static var readableContentTypes: [UTType] { [.plainText] }
    let content: String

    init(content: String) { self.content = content }
    init(configuration: ReadConfiguration) throws {
        content = String(data: configuration.file.regularFileContents ?? Data(), encoding: .utf8) ?? ""
    }

    func fileWrapper(configuration: WriteConfiguration) throws -> FileWrapper {
        FileWrapper(regularFileWithContents: Data(content.utf8))
    }
}
