//
//  EntryEditorView.swift
//  Journal-Whisper
//

import SwiftUI
import SwiftData

/// A distraction-free editor. Changes save automatically through SwiftData.
struct EntryEditorView: View {
    @Environment(\.modelContext) private var modelContext
    @Environment(\.reflectionEngine) private var reflectionEngine
    @Bindable var entry: JournalEntry
    /// When true, the editor opens with the keyboard up (used by the Edit swipe action).
    var startEditing = false
    /// For entries started from a template or question: if the text is still
    /// exactly this when the editor closes, the entry is discarded.
    var discardIfUnchangedFrom: String? = nil
    @Environment(UserProfile.self) private var profile

    @FocusState private var focusedField: Field?
    private enum Field { case title, text }
    @State private var isPickingMood = false
    /// Created on appear, once the environment's engine is available.
    @State private var reflection: ReflectionCoordinator?
    /// `updatedAt` when the editor opened, to tell whether the text changed.
    @State private var updatedAtOnOpen: Date?

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 12) {
                Text(entry.createdAt, format: .dateTime.weekday(.wide).day().month(.wide).hour().minute())
                    .font(.subheadline)
                    .foregroundStyle(Theme.inkSecondary)

                HStack {
                    MoodChip(mood: entry.mood, source: entry.moodSource) {
                        focusedField = nil
                        isPickingMood = true
                    }
                    Spacer()
                    if let reflection, reflection.promptState != .support, profile.isOn(.reflectionPrompts) {
                        Button("Reflect", systemImage: "lightbulb") {
                            reflection.requestPrompts(for: entry)
                        }
                        .font(.subheadline.weight(.medium))
                        .buttonStyle(.borderless)
                        .disabled(reflection.promptState == .loading)
                        .accessibilityHint("Suggests questions to help you reflect")
                        .accessibilityIdentifier("reflectButton")
                    }
                }

                if let reflection {
                    ReflectionPromptCard(
                        state: reflection.promptState,
                        availability: ReflectionAvailability.current,
                        onUse: { prompt in
                            reflection.use(prompt, in: entry)
                            focusedField = .text
                        },
                        onRefresh: { reflection.requestPrompts(for: entry) },
                        onDismiss: { reflection.dismissPrompts() }
                    )
                    .animation(.default, value: reflection.promptState)
                }

                TextField("Title", text: $entry.title, axis: .vertical)
                    .font(.title.bold())
                    .focused($focusedField, equals: .title)
                    .submitLabel(.next)
                    .onSubmit { focusedField = .text }

                TextField("What's on your mind?", text: $entry.text, axis: .vertical)
                    .font(.body)
                    .lineSpacing(4)
                    .focused($focusedField, equals: .text)
                    .accessibilityIdentifier("entryText")
                    .frame(maxWidth: .infinity, minHeight: 300, alignment: .topLeading)

                if entry.wordCount > 0 {
                    Text(entry.wordCount == 1 ? String(localized: "1 word") : String(localized: "\(entry.wordCount) words"))
                        .font(.caption)
                        .foregroundStyle(Theme.inkSecondary)
                        .frame(maxWidth: .infinity, alignment: .trailing)
                        .contentTransition(.numericText())
                        .accessibilityIdentifier("wordCount")
                }
            }
            .padding()
        }
        .scrollDismissesKeyboard(.interactively)
        .background(Theme.background.ignoresSafeArea())
        .fontDesign(.rounded)
        .sheet(isPresented: $isPickingMood) {
            MoodPickerSheet(entry: entry)
                .hiddenInAppSwitcher()
        }
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            if focusedField != nil {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { focusedField = nil }
                }
            }
        }
        .onAppear {
            if entry.isBlank || startEditing { focusedField = .text }
            if reflection == nil {
                reflection = ReflectionCoordinator(engine: reflectionEngine)
                reflection?.suggestsMoods = profile.isOn(.moodSuggestions)
            }
            reflection?.entryDidAppear(entry)
            if updatedAtOnOpen == nil { updatedAtOnOpen = entry.updatedAt }
        }
        .onChange(of: entry.title) { textDidChange() }
        .onChange(of: entry.text) { textDidChange() }
        .onDisappear {
            // Don't leave empty entries behind.
            let untouched = discardIfUnchangedFrom.map {
                entry.title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
                    && entry.text.trimmingCharacters(in: .whitespacesAndNewlines) == $0.trimmingCharacters(in: .whitespacesAndNewlines)
            } ?? false
            if entry.isBlank || untouched {
                modelContext.delete(entry)
            } else {
                reflection?.entryWillClose(entry)
                // Edited: the week's saved summary may describe text that's gone.
                if let updatedAtOnOpen, entry.updatedAt > updatedAtOnOpen {
                    WeeklySummary.discard(weekContaining: entry.createdAt, in: modelContext)
                }
            }
        }
    }

    private func textDidChange() {
        entry.updatedAt = .now
        reflection?.entryDidChange(entry)
    }
}

#Preview {
    let container = try! ModelContainer(
        for: JournalEntry.self,
        configurations: ModelConfiguration(isStoredInMemoryOnly: true)
    )
    let entry = JournalEntry(title: "Sunday", text: "Slow day. Read a lot.")
    container.mainContext.insert(entry)
    return NavigationStack {
        EntryEditorView(entry: entry)
    }
    .environment(\.reflectionEngine, ReflectionEngineFactory.makeOffline())
    .environment(UserProfile())
    .modelContainer(container)
}
