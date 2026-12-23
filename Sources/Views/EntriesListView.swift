import SwiftUI

/// The selected day's entries, with the form for adding one by hand.
struct EntriesListView: View {
    @Bindable var vm: TimeTrackerViewModel

    @State private var editingEntry: TimeEntry?
    @State private var entryToDelete: TimeEntry?

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .firstTextBaseline) {
                SectionTitle(title: "Entries")
                Spacer()
                Button {
                    withAnimation(.easeInOut(duration: 0.18)) {
                        vm.isAddingEntry.toggle()
                    }
                } label: {
                    Label(vm.isAddingEntry ? "Close" : "Add entry", systemImage: vm.isAddingEntry ? "xmark" : "plus")
                }
                .buttonStyle(QuietButtonStyle())
                .help(vm.isAddingEntry ? "Close the form" : "Log time by hand on this day (⌘N)")
            }

            if vm.isAddingEntry {
                ManualEntryView(vm: vm)
                    .transition(.opacity)
            }

            list
        }
        .sheet(item: $editingEntry) { entry in
            EditEntrySheet(vm: vm, entry: entry)
        }
        .alert("Delete this entry?", isPresented: Binding(
            get: { entryToDelete != nil },
            set: { if !$0 { entryToDelete = nil } }
        )) {
            Button("Cancel", role: .cancel) { entryToDelete = nil }
            Button("Delete", role: .destructive) {
                if let entry = entryToDelete {
                    vm.deleteEntry(entry)
                    entryToDelete = nil
                }
            }
        } message: {
            Text("It is removed from the time log. This can't be undone.")
        }
    }

    @ViewBuilder
    private var list: some View {
        let live = vm.liveSession(on: vm.selectedDate)

        if vm.selectedDayEntries.isEmpty, live == nil {
            VStack(alignment: .leading, spacing: 3) {
                Text("Nothing logged on this day")
                    .font(.system(size: 13, weight: .medium))
                    .foregroundStyle(Color.ink)
                Text("Start the timer, or add an entry for time you already worked.")
                    .font(.system(size: 12))
                    .foregroundStyle(Color.inkSecondary)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, 16)
            .padding(.vertical, 14)
            .card(radius: 12)
        } else {
            VStack(spacing: 0) {
                ForEach(vm.selectedDayEntries) { entry in
                    EntryRow(
                        entry: entry,
                        onEdit: { editingEntry = entry },
                        onDelete: { entryToDelete = entry }
                    )
                    if entry.id != vm.selectedDayEntries.last?.id || live != nil {
                        Divider()
                            .overlay(Color.hairline)
                            .padding(.leading, 30)
                    }
                }
                if let live {
                    LiveEntryRow(startMinute: live.startMinute, hours: vm.timerElapsed / 3600)
                }
            }
            .padding(.vertical, 4)
            .card(radius: 12)
        }
    }
}

// MARK: - Rows

private struct EntryRow: View {
    let entry: TimeEntry
    let onEdit: () -> Void
    let onDelete: () -> Void

    @State private var isHovered = false

    var body: some View {
        HStack(spacing: 12) {
            RoundedRectangle(cornerRadius: 2, style: .continuous)
                .fill(entry.isOffDay ? Color.offFill : Color.workFill)
                .frame(width: 4, height: 26)

            Text("\(entry.startTime) – \(entry.endTime)")
                .font(.rounded(13, .medium))
                .monospacedDigit()
                .foregroundStyle(Color.ink)
                .fixedSize()

            Text(caption)
                .font(.system(size: 12))
                .foregroundStyle(Color.inkSecondary)
                .lineLimit(1)
                .truncationMode(.tail)

            Spacer(minLength: 8)

            if isHovered {
                HStack(spacing: 2) {
                    iconButton("pencil", label: "Edit entry", action: onEdit)
                    iconButton("trash", label: "Delete entry", action: onDelete)
                }
                .transition(.opacity)
            }

            HoursText(hours: entry.effectiveDurationHours, color: entry.isOffDay ? .inkSecondary : .ink)
                .frame(minWidth: 52, alignment: .trailing)
        }
        .padding(.horizontal, 14)
        .frame(height: 40)
        .background(isHovered ? Color.track : .clear)
        .contentShape(Rectangle())
        .onHover { hovering in
            withAnimation(.easeOut(duration: 0.12)) { isHovered = hovering }
        }
        .onTapGesture(count: 2, perform: onEdit)
        .contextMenu {
            Button("Edit…", action: onEdit)
            Divider()
            Button("Delete", role: .destructive, action: onDelete)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(accessibilityLabel)
        .accessibilityAction(named: "Edit", onEdit)
        .accessibilityAction(named: "Delete", onDelete)
    }

    private var caption: String {
        if entry.isOffDay {
            return entry.note.isEmpty ? "Time off" : "Time off, \(entry.note)"
        }
        return entry.note
    }

    private var accessibilityLabel: String {
        let kind = entry.isOffDay ? "Time off" : "Work"
        let length = HoursFormatter.spoken(entry.effectiveDurationHours)
        let note = entry.note.isEmpty ? "" : ", \(entry.note)"
        return "\(kind), \(entry.startTime) to \(entry.endTime), \(length)\(note)"
    }

    private func iconButton(_ systemImage: String, label: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: systemImage)
                .font(.system(size: 11, weight: .medium))
                .foregroundStyle(Color.inkSecondary)
                .frame(width: 24, height: 24)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .help(label)
        .accessibilityLabel(label)
    }
}

/// The running timer, shown in the list before it becomes an entry.
private struct LiveEntryRow: View {
    let startMinute: Int
    let hours: Double

    var body: some View {
        HStack(spacing: 12) {
            RoundedRectangle(cornerRadius: 2, style: .continuous)
                .fill(Color.workFill.opacity(0.45))
                .frame(width: 4, height: 26)

            Text("\(ClockFormat.string(minutes: startMinute)) – now")
                .font(.rounded(13, .medium))
                .monospacedDigit()
                .foregroundStyle(Color.ink)
                .fixedSize()

            Text("Timer running")
                .font(.system(size: 12))
                .foregroundStyle(Color.inkSecondary)

            Spacer(minLength: 8)

            HoursText(hours: hours, color: .inkSecondary)
                .frame(minWidth: 52, alignment: .trailing)
        }
        .padding(.horizontal, 14)
        .frame(height: 40)
        .accessibilityElement(children: .combine)
    }
}

// MARK: - Edit Entry Sheet

private struct EditEntrySheet: View {
    @Bindable var vm: TimeTrackerViewModel
    let entry: TimeEntry

    @State private var draft: EntryDraft
    @State private var isConfirmingDelete = false
    @State private var saveFailed = false
    @Environment(\.dismiss) private var dismiss

    init(vm: TimeTrackerViewModel, entry: TimeEntry) {
        self.vm = vm
        self.entry = entry
        _draft = State(initialValue: EntryDraft(entry: entry))
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            VStack(alignment: .leading, spacing: 2) {
                Text("Edit entry")
                    .font(.rounded(15, .semibold))
                    .foregroundStyle(Color.ink)
                Text(DayFormat.long(entry.date))
                    .font(.system(size: 12))
                    .foregroundStyle(Color.inkSecondary)
            }

            EntryFields(draft: $draft)

            if saveFailed {
                StorageWarning(storage: vm.storage)
            }

            HStack {
                Button("Delete…", role: .destructive) { isConfirmingDelete = true }
                Spacer()
                Button("Cancel", role: .cancel) { dismiss() }
                    .keyboardShortcut(.cancelAction)
                Button("Save changes", action: save)
                    .keyboardShortcut(.defaultAction)
            }
        }
        .padding(20)
        .frame(width: 400)
        .background(Color.appBackground)
        .alert("Delete this entry?", isPresented: $isConfirmingDelete) {
            Button("Cancel", role: .cancel) {}
            Button("Delete", role: .destructive) {
                if vm.deleteEntry(entry) { dismiss() } else { saveFailed = true }
            }
        } message: {
            Text("It is removed from the time log. This can't be undone.")
        }
    }

    private func save() {
        // Only what was changed is written back. A time the picker could not parse
        // shows a default, and must not replace the stored value unless it was edited.
        let original = EntryDraft(entry: entry)
        var updated = entry
        if draft.start != original.start { updated.startTime = draft.startTime }
        if draft.end != original.end { updated.endTime = draft.endTime }
        updated.note = draft.note.trimmingCharacters(in: .whitespacesAndNewlines)
        updated.isOffDay = draft.isOffDay

        // A timer session can be longer than its clock times say, so its length is only
        // worked out again when a time was changed.
        if updated.startTime != entry.startTime || updated.endTime != entry.endTime {
            updated.duration = TimeEntry.calculateDuration(
                start: updated.startTime,
                end: updated.endTime,
                isOffDay: updated.isOffDay
            )
        }
        if vm.updateEntry(updated) { dismiss() } else { saveFailed = true }
    }
}
