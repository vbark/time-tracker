import SwiftUI
import UniformTypeIdentifiers

struct StorageSettingsView: View {
    @Bindable var vm: TimeTrackerViewModel

    @State private var showFileImporter = false
    @State private var dailyTarget = 8.0

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            // The window hides its title bar text, so the view names itself.
            Text("Settings")
                .font(.rounded(20, .semibold))
                .foregroundStyle(Color.ink)
                .padding(.horizontal, 20)
                .accessibilityAddTraits(.isHeader)

            form
        }
        .background(Color.appBackground)
        .frame(width: 520)
        .fixedSize(horizontal: false, vertical: true)
        .onAppear {
            dailyTarget = vm.settings.dailyTargetHours
            vm.launchAtLogin.refresh()
        }
        .onChange(of: dailyTarget) { _, newValue in
            vm.setDailyTarget(newValue)
        }
        .fileImporter(
            isPresented: $showFileImporter,
            allowedContentTypes: [UTType(filenameExtension: "csv") ?? .commaSeparatedText],
            allowsMultipleSelection: false
        ) { result in
            if case .success(let urls) = result, let url = urls.first {
                vm.storage.setPrimaryPath(url.path)
                vm.refreshData()
            }
        }
    }

    private var form: some View {
        Form {
            Section {
                LabeledContent("Daily target") {
                    HStack(spacing: 6) {
                        TextField("Daily target", value: $dailyTarget, format: .number.precision(.fractionLength(0...2)))
                            .labelsHidden()
                            .textFieldStyle(.roundedBorder)
                            .multilineTextAlignment(.trailing)
                            .frame(width: 64)
                        Text("hours")
                            .foregroundStyle(.secondary)
                    }
                }
            } footer: {
                footnote("Every logged day owes this many hours. Time off comes off it. Changing it recalculates all balances.")
            }

            Section {
                Toggle("Open at login", isOn: Binding(
                    get: { vm.launchAtLogin.isEnabled },
                    set: { vm.launchAtLogin.setEnabled($0) }
                ))
                if !["Enabled", "Disabled"].contains(vm.launchAtLogin.statusMessage) {
                    footnote(vm.launchAtLogin.statusMessage)
                }
            }

            Section("Time log") {
                PathRow(title: "File", path: vm.storage.primaryURL.path)
                PathRow(title: "Backup", path: vm.storage.backupURL.path)

                HStack(spacing: 6) {
                    Circle()
                        .fill(vm.storage.hasWarning ? Color.attention : Color.positive)
                        .frame(width: 7, height: 7)
                        .accessibilityHidden(true)
                    Text(vm.storage.statusMessage)
                        .font(.callout)
                        .foregroundStyle(vm.storage.hasWarning ? Color.attentionText : .secondary)
                        .lineLimit(2)
                    Spacer()
                    Button("Choose File…") { showFileImporter = true }
                    Button("Use iCloud Drive") {
                        vm.storage.resetToDefault()
                        vm.refreshData()
                    }
                    .disabled(vm.settings.csvFilePath.isEmpty)
                }
                .controlSize(.small)
            }
        }
        .formStyle(.grouped)
        .scrollContentBackground(.hidden)
    }

    private func footnote(_ text: String) -> some View {
        Text(text)
            .font(.callout)
            .foregroundStyle(.secondary)
            .multilineTextAlignment(.leading)
            .fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: .infinity, alignment: .leading)
    }
}

private struct PathRow: View {
    let title: String
    let path: String

    var body: some View {
        LabeledContent(title) {
            Text(path)
                .font(.callout)
                .foregroundStyle(.secondary)
                .lineLimit(1)
                .truncationMode(.head)
                .textSelection(.enabled)
                .help(path)
        }
    }
}
