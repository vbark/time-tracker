import SwiftUI

/// The editable fields of an entry, shared by the add form and the edit sheet.
struct EntryDraft: Equatable {
    var start: Date
    var end: Date
    var note: String
    var isOffDay: Bool

    init(startTime: String = "09:00", endTime: String = "17:00", note: String = "", isOffDay: Bool = false) {
        let formatter = DateFormatter.formTime
        start = formatter.date(from: startTime) ?? formatter.date(from: "09:00") ?? .now
        end = formatter.date(from: endTime) ?? formatter.date(from: "17:00") ?? .now
        self.note = note
        self.isOffDay = isOffDay
    }

    init(entry: TimeEntry) {
        self.init(startTime: entry.startTime, endTime: entry.endTime, note: entry.note, isOffDay: entry.isOffDay)
    }

    var startTime: String { DateFormatter.formTime.string(from: start) }
    var endTime: String { DateFormatter.formTime.string(from: end) }
}

/// Start, end, note and the time-off switch. Times are picked, so they are always valid.
struct EntryFields: View {
    @Binding var draft: EntryDraft
    @FocusState private var noteIsFocused: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 14) {
                timeField("Start", selection: $draft.start)
                timeField("End", selection: $draft.end)
                Toggle("Time off", isOn: $draft.isOffDay)
                    .toggleStyle(.checkbox)
                    .font(.system(size: 12))
                Spacer(minLength: 0)
            }

            TextField("Note (optional)", text: $draft.note)
                .textFieldStyle(.roundedBorder)
                .focused($noteIsFocused)

            if draft.isOffDay {
                Text("The hours between start and end count as time off and come off the day's target.")
                    .font(.system(size: 11))
                    .foregroundStyle(Color.inkSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .onAppear { noteIsFocused = true }
    }

    private func timeField(_ label: String, selection: Binding<Date>) -> some View {
        HStack(spacing: 6) {
            Text(label)
                .font(.system(size: 12))
                .foregroundStyle(Color.inkSecondary)
            TimePicker(label: label, selection: selection)
        }
    }
}

/// Picks a time of day. The date is one from `DateFormatter.formTime`.
struct TimePicker: View {
    let label: String
    @Binding var selection: Date
    var range: ClosedRange<Date> = .distantPast ... .distantFuture

    var body: some View {
        DatePicker(label, selection: $selection, in: range, displayedComponents: .hourAndMinute)
            .datePickerStyle(.stepperField)
            .labelsHidden()
            // Entries are stored and listed as 24-hour HH:mm, so the picker is too.
            .environment(\.locale, Locale(identifier: "en_GB"))
            .environment(\.timeZone, .gmt)
    }
}

/// The form for logging time by hand on the selected day.
struct ManualEntryView: View {
    @Bindable var vm: TimeTrackerViewModel
    @State private var draft = EntryDraft()

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            EntryFields(draft: $draft)

            HStack {
                Spacer()
                // Escape is handled by the Tracker menu, which closes this form.
                Button("Cancel") { vm.isAddingEntry = false }
                Button("Add entry", action: add)
                    .keyboardShortcut(.defaultAction)
            }
        }
        .padding(14)
        .card(radius: 12)
    }

    private func add() {
        let saved = vm.addManualEntry(
            startTime: draft.startTime,
            endTime: draft.endTime,
            note: draft.note.trimmingCharacters(in: .whitespacesAndNewlines),
            isOffDay: draft.isOffDay
        )
        // Close once it is logged, so a second Return cannot add it twice. If saving
        // failed the form stays as it was; the sidebar says what went wrong.
        if saved {
            vm.isAddingEntry = false
        }
    }
}
