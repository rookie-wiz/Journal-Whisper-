//
//  JournalListView.swift
//  Journal-Whisper
//

import SwiftUI
import SwiftData

struct JournalListView: View {
    @Environment(\.modelContext) private var modelContext
    @Environment(AppLock.self) private var appLock
    @Environment(UserProfile.self) private var profile
    @Environment(AppRouter.self) private var router
    @Query(
        filter: #Predicate<JournalEntry> { $0.deletedAt == nil },
        sort: \JournalEntry.createdAt,
        order: .reverse
    ) private var entries: [JournalEntry]

    /// Everything pushed onto the journal's navigation stack.
    enum Route: Hashable {
        case entry(JournalEntry)
        case recycleBin
        case insights
        case support
        case about
        case personalize
        case settings
    }

    @State private var path: [Route] = []
    @State private var searchText = ""
    @State private var entryPendingDeletion: JournalEntry?
    /// Entry opened via the Edit swipe action; its editor opens with the keyboard up.
    @State private var entryToEdit: PersistentIdentifier?
    /// Entry started from a template or question; discarded if nothing is added.
    @State private var freshEntry: PersistentIdentifier?
    @State private var freshText: String?
    /// The first entry of the day, waiting to be celebrated back on the journal.
    @State private var pendingLanternEvent: LanternEvent?
    /// The reaction showing now.
    @State private var lanternEvent: LanternEvent?
    /// Newly earned badges, celebrated one at a time once the lantern is done.
    @State private var newBadges: [Badge] = []
    /// The lantern, full screen.
    @State private var lanternScreen: LanternPresentation?

    private var filteredEntries: [JournalEntry] {
        let query = searchText.trimmingCharacters(in: .whitespaces)
        guard !query.isEmpty else { return entries }
        return entries.filter {
            $0.title.localizedStandardContains(query) || $0.text.localizedStandardContains(query)
        }
    }

    var body: some View {
        NavigationStack(path: $path) {
            List {
                Section {
                ForEach(filteredEntries) { entry in
                    NavigationLink(value: Route.entry(entry)) {
                        EntryRow(entry: entry)
                    }
                    .accessibilityIdentifier("entryRow")
                    .listRowBackground(Theme.surface)
                    .swipeActions(edge: .leading, allowsFullSwipe: true) {
                        Button("Edit", systemImage: "pencil") {
                            edit(entry)
                        }
                        .tint(.blue)
                    }
                    .swipeActions(edge: .trailing, allowsFullSwipe: false) {
                        Button("Delete", systemImage: "trash", role: .destructive) {
                            entryPendingDeletion = entry
                        }
                    }
                }
                } header: {
                    if searchText.isEmpty {
                        TodayCard(
                            profile: profile,
                            lantern: lanternState,
                            memory: entries.memory(),
                            onWrite: { prompt in addEntry(starting: prompt.map { "\($0)\n" }) },
                            onTemplate: { addEntry(starting: $0.starterText) },
                            onOpenMemory: { path.append(.entry($0)) },
                            onOpenLantern: { lanternScreen = LanternPresentation() }
                        )
                    }
                } footer: {
                    if entries.isEmpty {
                        ContentUnavailableView {
                            Label("No Entries Yet", systemImage: "book")
                        } description: {
                            Text("Tap the pencil, today's question or a template to write your first entry.")
                        }
                    }
                }
            }
            .scrollContentBackground(.hidden)
            .background(Theme.background.ignoresSafeArea())
            .fontDesign(.rounded)
            .navigationTitle("Journal")
            // One typed destination for the whole stack. Mixing this with
            // navigationDestination(isPresented:) made the bin re-render in a loop.
            .navigationDestination(for: Route.self) { route in
                switch route {
                case .entry(let entry):
                    EntryEditorView(
                        entry: entry,
                        startEditing: entry.persistentModelID == entryToEdit,
                        discardIfUnchangedFrom: entry.persistentModelID == freshEntry ? freshText : nil
                    )
                case .recycleBin:
                    RecycleBinView()
                case .insights:
                    InsightsView()
                case .support:
                    CrisisResourcesView()
                case .about:
                    AboutView()
                case .personalize:
                    PersonalizeView(profile: profile)
                case .settings:
                    SettingsView(profile: profile)
                }
            }
            .confirmationDialog(
                "Delete this entry?",
                isPresented: Binding(
                    get: { entryPendingDeletion != nil },
                    set: { if !$0 { entryPendingDeletion = nil } }
                ),
                titleVisibility: .visible,
                presenting: entryPendingDeletion
            ) { entry in
                Button("Move to Recently Deleted", role: .destructive) {
                    moveToRecycleBin(entry)
                }
                Button("Cancel", role: .cancel) {}
            } message: { _ in
                Text("You can restore it from Recently Deleted for \(JournalEntry.retentionDays) days.")
            }
            .task { JournalEntry.purgeExpired(in: modelContext) }
            .onChange(of: path) { _, newPath in
                // Back on the list: a normal tap shouldn't auto-open the keyboard.
                if newPath.isEmpty {
                    entryToEdit = nil
                    freshEntry = nil
                    freshText = nil
                }
            }
            .onChange(of: router.pending, initial: true) { handlePendingLink() }
            .searchable(text: $searchText, prompt: "Search entries")
            .overlay {
                if !entries.isEmpty && filteredEntries.isEmpty {
                    ContentUnavailableView.search(text: searchText)
                }
            }
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button("Lock", systemImage: "lock") {
                        appLock.lock()
                    }
                }
                ToolbarItem(placement: .primaryAction) {
                    Button("Insights", systemImage: "chart.bar.xaxis") {
                        path.append(.insights)
                    }
                }
                ToolbarItem(placement: .primaryAction) {
                    Button("New Entry", systemImage: "square.and.pencil") { addEntry() }
                }
                ToolbarItem(placement: .primaryAction) {
                    Button("Settings", systemImage: "gearshape") { path.append(.settings) }
                }
            }
        }
        // Widgets get streak days and names only, never anything written.
        // Reminders are planned from the same days, so they're re-planned too.
        .task(id: widgetSnapshot) {
            WidgetSync.publish(widgetSnapshot)
            ReminderScheduler.apply(profile, snapshot: widgetSnapshot)
        }
        // The lantern reacts to the first entry of the day, once you're back
        // on the journal (not while you're still writing).
        .onChange(of: lanternState) { old, new in
            guard profile.isOn(.lantern), let event = LanternEvent(from: old, to: new) else { return }
            pendingLanternEvent = event
            if path.isEmpty { showPendingLanternEvent() }
        }
        .onChange(of: earnedBadges) { old, new in
            let added = new.subtracting(old)
            newBadges.removeAll { !new.contains($0) }
            // No confetti right after someone writes about being in danger.
            guard profile.isOn(.progress), let latest = countedEntries.first,
                  SafetyGate.assess(latest.text) == .clear else { return }
            newBadges += Badge.allCases.filter(added.contains)
        }
        .onChange(of: path.isEmpty) { _, isEmpty in
            if isEmpty { showPendingLanternEvent() }
        }
        .overlay(alignment: .bottom) {
            if let event = lanternEvent {
                LanternToast(event: event, lantern: lanternState, lanternName: profile.displayLanternName)
                    .padding(.bottom, 96)   // above the search field
                    .transition(.move(edge: .bottom).combined(with: .opacity))
                    .allowsHitTesting(false)   // never blocks a tap
                    .task(id: event) {
                        try? await Task.sleep(for: .seconds(3))
                        withAnimation { lanternEvent = nil }
                    }
            } else if let badge = badgeToShow {
                BadgeToast(badge: badge)
                    .padding(.bottom, 96)
                    .transition(.move(edge: .bottom).combined(with: .opacity))
                    .allowsHitTesting(false)
                    .task(id: badge) {
                        AccessibilityNotification.Announcement(String(localized: "New badge: \(badge.title)")).post()
                        try? await Task.sleep(for: .seconds(2.5))
                        guard !Task.isCancelled else { return }
                        withAnimation { newBadges.removeAll { $0 == badge } }
                    }
            }
        }
        .fullScreenCover(item: $lanternScreen) { presentation in
            LanternScreen(lantern: lanternState, lanternName: profile.displayLanternName,
                          presentation: presentation)
        }
        .animation(.spring(duration: 0.45, bounce: 0.2), value: lanternEvent)
        .animation(.spring(duration: 0.45, bounce: 0.2), value: badgeToShow)
        .sensoryFeedback(.impact(flexibility: .soft, intensity: 0.7), trigger: lanternEvent) { _, new in new != nil }
    }

    private var lanternState: LanternState {
        LanternState(writtenDays: countedEntries.countedForStreaks)
    }

    private var earnedBadges: Set<Badge> {
        Badge.earned(in: countedEntries.journeyStats)
    }

    /// Waits until you're back on the journal and the lantern has had its moment.
    private var badgeToShow: Badge? {
        guard path.isEmpty, pendingLanternEvent == nil, lanternScreen == nil else { return nil }
        return newBadges.first
    }

    private func showPendingLanternEvent() {
        guard pendingLanternEvent != nil else { return }
        Task {
            // Let the navigation pop finish first.
            try? await Task.sleep(for: .milliseconds(450))
            guard let event = pendingLanternEvent else { return }
            pendingLanternEvent = nil
            // Growing into a new stage gets the whole screen.
            if case .grew(let stage) = event {
                let previous = LanternState.Stage(rawValue: stage.rawValue - 1) ?? .spark
                lanternScreen = LanternPresentation(growsFrom: previous, celebrating: true)
                return
            }
            lanternEvent = event
            AccessibilityNotification.Announcement(event.title(lanternName: profile.displayLanternName)).post()
        }
    }

    private var widgetSnapshot: WidgetSnapshot {
        WidgetSync.snapshot(entries: countedEntries, profile: profile)
    }

    /// Entries that count for the lantern, streaks and widgets: leaves out one just
    /// started from a template or question until something is written in it.
    private var countedEntries: [JournalEntry] {
        guard let freshEntry, let freshText else { return entries }
        let starter = freshText.trimmingCharacters(in: .whitespacesAndNewlines)
        return entries.filter { entry in
            !(entry.persistentModelID == freshEntry
              && entry.title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
              && entry.text.trimmingCharacters(in: .whitespacesAndNewlines) == starter)
        }
    }

    /// A new entry, optionally starting with a question or template headings.
    private func addEntry(starting text: String? = nil) {
        let entry = JournalEntry(text: text ?? "")
        modelContext.insert(entry)
        if let text {
            freshEntry = entry.persistentModelID
            freshText = text
            entryToEdit = entry.persistentModelID
        }
        path.append(.entry(entry))
    }

    /// Acts on a link from a widget or control. This view only exists once unlocked.
    private func handlePendingLink() {
        guard let link = router.take() else { return }
        searchText = ""
        path = []
        switch link {
        case .newEntry(let prompt):
            addEntry(starting: prompt.map { "\($0)\n" })
        case .template(let id):
            addEntry(starting: EntryTemplate(rawValue: id)?.starterText)
        case .insights:
            path.append(.insights)
        }
    }

    /// Opens the entry in the editor with the cursor ready in the text.
    private func edit(_ entry: JournalEntry) {
        entryToEdit = entry.persistentModelID
        path.append(.entry(entry))
    }

    /// Soft-deletes the entry; it's purged after `JournalEntry.retentionDays` days.
    private func moveToRecycleBin(_ entry: JournalEntry) {
        withAnimation {
            entry.deletedAt = .now
        }
        // The week's summary may describe this entry.
        WeeklySummary.discard(weekContaining: entry.createdAt, in: modelContext)
    }
}

private struct EntryRow: View {
    let entry: JournalEntry

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack(spacing: 6) {
                if let mood = entry.mood {
                    Text(mood.emoji)
                        .accessibilityLabel(String(localized: "Mood: \(mood.label)"))
                }
                Text(entry.displayTitle)
                    .font(.headline)
                    .lineLimit(1)
            }
            Text(entry.createdAt, format: .dateTime.weekday(.wide).day().month().year())
                .font(.caption)
                .foregroundStyle(.secondary)
            if !entry.preview.isEmpty && !entry.title.isEmpty {
                Text(entry.preview)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .lineLimit(2)
            }
        }
        .padding(.vertical, 2)
    }
}

#Preview {
    let container = try! ModelContainer(
        for: JournalEntry.self,
        configurations: ModelConfiguration(isStoredInMemoryOnly: true)
    )
    container.mainContext.insert(JournalEntry(title: "A calm morning", text: "Walked to the lake and watched the fog lift."))
    container.mainContext.insert(JournalEntry(text: "Exams next week.\nFeeling a bit nervous but prepared."))
    return JournalListView()
        .environment(AppLock())
        .environment(UserProfile())
        .environment(AppRouter())
        .modelContainer(container)
}
