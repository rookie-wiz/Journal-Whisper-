//
//  RecycleBinView.swift
//  Journal-Whisper
//

import SwiftUI
import SwiftData

/// Lists entries moved to Recently Deleted, grouped by how long they have left.
/// Entries are kept for `JournalEntry.retentionDays` days. Each row has a menu,
/// and Select handles several at once. Restoring is free, but permanently
/// deleting requires Face ID / passcode.
struct RecycleBinView: View {
    @Environment(\.modelContext) private var modelContext
    @Environment(AppLock.self) private var appLock
    @Query(
        filter: #Predicate<JournalEntry> { $0.deletedAt != nil },
        sort: \JournalEntry.deletedAt,
        order: .reverse
    ) private var deletedEntries: [JournalEntry]

    @State private var editMode: EditMode = .inactive
    @State private var selection: Set<PersistentIdentifier> = []
    /// The entry whose row is asking to confirm a permanent delete.
    @State private var entryPendingDeletion: JournalEntry?
    @State private var isConfirmingSelected = false
    @State private var authFailed = false

    private var isSelecting: Bool { editMode.isEditing }

    private var selectedEntries: [JournalEntry] {
        deletedEntries.filter { selection.contains($0.persistentModelID) }
    }

    private var allSelected: Bool { selectedEntries.count == deletedEntries.count }

    /// Entries sharing a countdown, the most time left first.
    private var groups: [(daysLeft: Int, entries: [JournalEntry])] {
        Dictionary(grouping: deletedEntries, by: \.daysUntilPurge)
            .map { (daysLeft: $0.key, entries: $0.value) }
            .sorted { $0.daysLeft > $1.daysLeft }
    }

    var body: some View {
        List(selection: $selection) {
            if !deletedEntries.isEmpty {
                Section {
                } footer: {
                    Text("Entries stay here for \(JournalEntry.retentionDays) days, then they're permanently deleted.")
                        .foregroundStyle(Theme.inkSecondary)
                }
            }
            ForEach(groups, id: \.daysLeft) { group in
                Section {
                    ForEach(group.entries) { entry in
                        row(for: entry)
                            .tag(entry.persistentModelID)
                    }
                } header: {
                    Text(Self.daysLeftText(group.daysLeft))
                        .foregroundStyle(group.daysLeft <= 3 ? Theme.warning : Theme.inkSecondary)
                }
            }
            .listRowBackground(Theme.surface)
        }
        .environment(\.editMode, $editMode)
        .themedList()
        .navigationTitle(isSelecting ? "Select Entries" : "Recently Deleted")
        .navigationBarBackButtonHidden(isSelecting)
        .overlay {
            if deletedEntries.isEmpty {
                ContentUnavailableView(
                    "No Recently Deleted Entries",
                    systemImage: "trash",
                    description: Text("Deleted entries stay here for \(JournalEntry.retentionDays) days.")
                )
            }
        }
        .toolbar { toolbarContent }
        .alert("Authentication Failed", isPresented: $authFailed) {
            Button("OK", role: .cancel) {}
        } message: {
            Text("Nothing was deleted.")
        }
        .onChange(of: deletedEntries.isEmpty) { _, isEmpty in
            if isEmpty { stopSelecting() }
        }
        .task { JournalEntry.purgeExpired(in: modelContext) }
    }

    private func row(for entry: JournalEntry) -> some View {
        HStack {
            DeletedEntryRow(entry: entry)
                // VoiceOver reads an entry as one item, not three small ones.
                .accessibilityElement(children: .combine)
                .accessibilityIdentifier("deletedEntry")
            if !isSelecting {
                Spacer()
                Menu {
                    actions(for: entry)
                } label: {
                    Image(systemName: "ellipsis")
                        .foregroundStyle(Theme.inkSecondary)
                        .frame(width: 44, height: 44)
                        .contentShape(.rect)
                }
                .buttonStyle(.borderless)
                .accessibilityLabel("More")
            }
        }
        .swipeActions(edge: .trailing, allowsFullSwipe: false) {
            // Not a destructive role: the row must stay until it's confirmed.
            Button("Delete", systemImage: "trash") { entryPendingDeletion = entry }
                .tint(.red)
        }
        .swipeActions(edge: .leading, allowsFullSwipe: true) {
            Button("Restore", systemImage: "arrow.uturn.backward") { restore([entry]) }
                .tint(.blue)
        }
        .contextMenu { if !isSelecting { actions(for: entry) } }
        .deleteConfirmation(
            String(localized: "Delete this entry permanently?"),
            message: String(localized: "This can't be undone."),
            isPresented: Binding($entryPendingDeletion, is: entry)
        ) {
            Task { await permanentlyDelete([entry]) }
        }
    }

    @ViewBuilder
    private func actions(for entry: JournalEntry) -> some View {
        Button("Restore", systemImage: "arrow.uturn.backward") { restore([entry]) }
        Button("Delete", systemImage: "trash", role: .destructive) { entryPendingDeletion = entry }
    }

    @ToolbarContentBuilder
    private var toolbarContent: some ToolbarContent {
        if isSelecting {
            ToolbarItem(placement: .topBarLeading) {
                Button(allSelected ? "Deselect All" : "Select All") {
                    selection = allSelected ? [] : Set(deletedEntries.map(\.persistentModelID))
                }
            }
            ToolbarItem(placement: .confirmationAction) {
                Button("Done") { stopSelecting() }
            }
            ToolbarItemGroup(placement: .bottomBar) {
                Button("Restore Selected", systemImage: "arrow.uturn.backward") { restore(selectedEntries) }
                    .disabled(selectedEntries.isEmpty)
                Spacer()
                Button("Delete Selected", systemImage: "trash") { isConfirmingSelected = true }
                    .tint(.red)
                    .disabled(selectedEntries.isEmpty || appLock.isAuthenticating)
                    .deleteConfirmation(
                        selectedEntries.count == 1
                            ? String(localized: "Delete this entry permanently?")
                            : String(localized: "Delete \(selectedEntries.count) entries permanently?"),
                        message: String(localized: "This can't be undone."),
                        isPresented: $isConfirmingSelected
                    ) {
                        let entries = selectedEntries
                        Task { await permanentlyDelete(entries) }
                    }
            }
        } else if !deletedEntries.isEmpty {
            ToolbarItem(placement: .primaryAction) {
                Button("Select") { withAnimation { editMode = .active } }
            }
        }
    }

    private func stopSelecting() {
        withAnimation { editMode = .inactive }
        selection = []
    }

    private func restore(_ entries: [JournalEntry]) {
        withAnimation {
            entries.forEach { $0.deletedAt = nil }
        }
        for entry in entries {
            WeeklySummary.discard(weekContaining: entry.createdAt, in: modelContext)
        }
        stopSelecting()
    }

    private func permanentlyDelete(_ entries: [JournalEntry]) async {
        let reason = entries.count == 1
            ? String(localized: "Permanently delete this entry")
            : String(localized: "Permanently delete \(entries.count) entries")
        guard await appLock.authenticate(reason: reason) else {
            authFailed = true
            return
        }
        for entry in entries {
            WeeklySummary.discard(weekContaining: entry.createdAt, in: modelContext)
        }
        withAnimation {
            entries.forEach(modelContext.delete)
        }
        try? modelContext.save()
        stopSelecting()
    }

    private static func daysLeftText(_ days: Int) -> String {
        switch days {
        case 0: String(localized: "Deletes today")
        case 1: String(localized: "1 day left")
        default: String(localized: "\(days) days left")
        }
    }
}

private struct DeletedEntryRow: View {
    let entry: JournalEntry

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(entry.displayTitle)
                .font(.headline)
                .lineLimit(1)
            if !entry.preview.isEmpty && !entry.title.isEmpty {
                Text(entry.preview)
                    .font(.subheadline)
                    .foregroundStyle(Theme.inkSecondary)
                    .lineLimit(2)
            }
            Text(entry.createdAt, format: .dateTime.weekday(.wide).day().month().year())
                .font(.caption)
                .foregroundStyle(Theme.inkSecondary)
        }
        .padding(.vertical, 2)
    }
}

#Preview {
    let container = try! ModelContainer(
        for: JournalEntry.self,
        configurations: ModelConfiguration(isStoredInMemoryOnly: true)
    )
    let old = JournalEntry(title: "Old thoughts", text: "Something I deleted.")
    old.deletedAt = Calendar.current.date(byAdding: .day, value: -28, to: .now)
    let recent = JournalEntry(text: "Deleted this morning.")
    recent.deletedAt = .now
    container.mainContext.insert(old)
    container.mainContext.insert(recent)
    return NavigationStack {
        RecycleBinView()
    }
    .environment(AppLock())
    .modelContainer(container)
}
