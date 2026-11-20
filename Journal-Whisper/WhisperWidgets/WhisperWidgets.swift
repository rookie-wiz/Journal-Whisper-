//
//  WhisperWidgets.swift
//  WhisperWidgets
//
//  Home Screen, Lock Screen and Control Center widgets. They only ever see
//  the shared snapshot (names, goals and which days had an entry), so nothing
//  written in the journal can appear outside the locked app.
//

import AppIntents
import SwiftUI
import WidgetKit

@main
struct WhisperWidgetsBundle: WidgetBundle {
    var body: some Widget {
        LanternWidget()
        PromptWidget()
        StreakAccessoryWidget()
        NewEntryControl()
    }
}

// MARK: - Timeline

struct WhisperEntry: TimelineEntry {
    let date: Date
    let snapshot: WidgetSnapshot

    var status: WidgetSnapshot.Status { snapshot.status(at: date) }
    var prompt: String { DailyPrompt.prompt(for: date, goals: snapshot.goals) }
}

struct WhisperProvider: TimelineProvider {
    func placeholder(in context: Context) -> WhisperEntry {
        WhisperEntry(date: .now, snapshot: .placeholder)
    }

    func getSnapshot(in context: Context, completion: @escaping (WhisperEntry) -> Void) {
        completion(WhisperEntry(date: .now, snapshot: context.isPreview ? .placeholder : WidgetStore.load()))
    }

    /// Now, then each of the next two midnights, when "wrote today", the streak
    /// and the daily question change. The app reloads it after every change.
    func getTimeline(in context: Context, completion: @escaping (Timeline<WhisperEntry>) -> Void) {
        let snapshot = WidgetStore.load()
        let calendar = Calendar.current
        var dates = [Date.now]
        var day = calendar.startOfDay(for: .now)
        for _ in 0..<2 {
            guard let next = calendar.date(byAdding: .day, value: 1, to: day) else { break }
            dates.append(next)
            day = next
        }
        completion(Timeline(entries: dates.map { WhisperEntry(date: $0, snapshot: snapshot) }, policy: .atEnd))
    }
}

// MARK: - Lantern (Home Screen)

struct LanternWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "LanternWidget", provider: WhisperProvider()) { entry in
            LanternWidgetView(entry: entry)
                .containerBackground(Theme.background, for: .widget)
                .widgetURL(DeepLink.newEntry().url)
        }
        .configurationDisplayName("Lantern")
        .description("Your lantern glows with the days you write this week.")
        .supportedFamilies([.systemSmall, .systemMedium])
    }
}

struct LanternWidgetView: View {
    let entry: WhisperEntry
    @Environment(\.widgetFamily) private var family

    private var status: WidgetSnapshot.Status { entry.status }
    private var brightness: Double { 0.1 + 0.9 * Double(min(status.daysThisWeek, 7)) / 7 }

    private var headline: String {
        if status.streak > 1 { return String(localized: "\(status.streak)-day glow") }
        return status.wroteToday ? String(localized: "Glowing today") : String(localized: "Tap to write")
    }

    var body: some View {
        switch family {
        case .systemMedium: medium
        default: small
        }
    }

    private var art: some View {
        Group {
            if entry.snapshot.showsLantern {
                LanternView(brightness: brightness, size: 72)
            } else {
                Image(systemName: "book.closed.fill")
                    .font(.system(size: 38))
                    .foregroundStyle(Theme.accent)
                    .frame(width: 72, height: 72)
            }
        }
    }

    private var small: some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack {
                art
                Spacer(minLength: 0)
            }
            Spacer(minLength: 0)
            Text(headline)
                .font(.system(.headline, design: .rounded, weight: .black))
                .foregroundStyle(Theme.ink)
                .minimumScaleFactor(0.8)
            WeekDots(week: status.week)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(accessibilityText)
    }

    private var medium: some View {
        HStack(spacing: 14) {
            art
            VStack(alignment: .leading, spacing: 6) {
                Text(Greeting.text(for: entry.date, name: entry.snapshot.name))
                    .font(.system(.caption, design: .rounded, weight: .heavy))
                    .foregroundStyle(Theme.inkSecondary)
                Text(entry.prompt)
                    .font(.system(.subheadline, design: .rounded, weight: .bold))
                    .foregroundStyle(Theme.ink)
                    .lineLimit(3)
                    .minimumScaleFactor(0.85)
                Spacer(minLength: 0)
                HStack {
                    WeekDots(week: status.week)
                    Spacer(minLength: 0)
                    Text(headline)
                        .font(.system(.caption, design: .rounded, weight: .heavy))
                        .foregroundStyle(Theme.accent)
                }
            }
        }
        .widgetURL(DeepLink.newEntry(prompt: entry.prompt).url)
        .accessibilityElement(children: .combine)
    }

    private var accessibilityText: String {
        String(localized: "\(entry.snapshot.displayLanternName): \(headline). \(status.daysThisWeek) days written this week.")
    }
}

/// One dot per day of this week, filled for days with an entry.
struct WeekDots: View {
    let week: [Bool]

    var body: some View {
        HStack(spacing: 4) {
            ForEach(Array(week.enumerated()), id: \.offset) { _, written in
                Circle()
                    .fill(written ? Theme.glow : Theme.border)
                    .overlay(Circle().strokeBorder(written ? Theme.outline : .clear, lineWidth: 1.5))
                    .frame(width: 9, height: 9)
            }
        }
        .accessibilityHidden(true)
    }
}

// MARK: - Today's question (Home Screen and Lock Screen)

struct PromptWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "PromptWidget", provider: WhisperProvider()) { entry in
            PromptWidgetView(entry: entry)
                .containerBackground(for: .widget) { Theme.accentSoft }
                .widgetURL(DeepLink.newEntry(prompt: entry.prompt).url)
        }
        .configurationDisplayName("Today's Question")
        .description("A new question each day, shaped by what you're journaling for.")
        .supportedFamilies([.systemSmall, .systemMedium, .accessoryRectangular])
    }
}

struct PromptWidgetView: View {
    let entry: WhisperEntry
    @Environment(\.widgetFamily) private var family

    var body: some View {
        if family == .accessoryRectangular {
            VStack(alignment: .leading, spacing: 2) {
                Label("Today's question", systemImage: "sparkle")
                    .font(.caption2.weight(.bold))
                    .widgetAccentable()
                Text(entry.prompt)
                    .font(.caption)
                    .lineLimit(3)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        } else {
            VStack(alignment: .leading, spacing: 8) {
                Label("Today's question", systemImage: "sparkle")
                    .font(.system(.caption, design: .rounded, weight: .heavy))
                    .foregroundStyle(Theme.accent)
                Text(entry.prompt)
                    .font(.system(family == .systemSmall ? .subheadline : .title3, design: .rounded, weight: .bold))
                    .foregroundStyle(Theme.ink)
                    .minimumScaleFactor(0.8)
                Spacer(minLength: 0)
                Label("Write", systemImage: "pencil")
                    .font(.system(.caption, design: .rounded, weight: .heavy))
                    .padding(.horizontal, 10)
                    .padding(.vertical, 5)
                    .background(Theme.buttonFill, in: .capsule)
                    .foregroundStyle(.white)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }
}

// MARK: - Streak (Lock Screen)

struct StreakAccessoryWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "StreakAccessoryWidget", provider: WhisperProvider()) { entry in
            StreakAccessoryView(entry: entry)
                .containerBackground(for: .widget) { Color.clear }
                .widgetURL(DeepLink.newEntry().url)
        }
        .configurationDisplayName("Writing Days")
        .description("How many days you've written this week.")
        .supportedFamilies([.accessoryCircular, .accessoryInline])
    }
}

struct StreakAccessoryView: View {
    let entry: WhisperEntry
    @Environment(\.widgetFamily) private var family

    var body: some View {
        let status = entry.status
        if family == .accessoryInline {
            Label(status.streak > 0 ? String(localized: "\(status.streak)-day glow") : String(localized: "Time to write"),
                  systemImage: "flame")
        } else {
            Gauge(value: Double(status.daysThisWeek), in: 0...7) {
                Image(systemName: "flame.fill")
            } currentValueLabel: {
                Text("\(status.daysThisWeek)")
            }
            .gaugeStyle(.accessoryCircular)
            .widgetAccentable()
            .accessibilityLabel(String(localized: "\(status.daysThisWeek) of 7 days written this week"))
        }
    }
}

// MARK: - Control Center

struct NewEntryControl: ControlWidget {
    var body: some ControlWidgetConfiguration {
        StaticControlConfiguration(kind: "NewEntryControl") {
            ControlWidgetButton(action: OpenNewEntryIntent()) {
                Label("New Entry", systemImage: "square.and.pencil")
            }
        }
        .displayName("New Journal Entry")
        .description("Opens Journal Whisper to a fresh page after you unlock.")
    }
}

struct OpenNewEntryIntent: AppIntent {
    static let title: LocalizedStringResource = "New Journal Entry"
    static let description = IntentDescription("Opens Journal Whisper to a fresh page.")

    func perform() async throws -> some IntentResult & OpensIntent {
        .result(opensIntent: OpenURLIntent(DeepLink.newEntry().url))
    }
}

// MARK: - Previews

#Preview("Lantern", as: .systemMedium) {
    LanternWidget()
} timeline: {
    WhisperEntry(date: .now, snapshot: WidgetSnapshot(name: "Sam", lanternName: "Lumi", goals: [.gratitude],
                                                      recentDays: [Calendar.current.startOfDay(for: .now)], streakAtLastEntry: 3))
}

#Preview("Question", as: .systemSmall) {
    PromptWidget()
} timeline: {
    WhisperEntry(date: .now, snapshot: .placeholder)
}
