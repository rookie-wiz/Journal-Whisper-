//
//  TodayCard.swift
//  Journal-Whisper
//
//  The top of the journal: a greeting, the lantern, today's question shaped
//  by the writer's goals, templates, and a memory from the past.
//

import SwiftUI
import Combine

struct TodayCard: View {
    let profile: UserProfile
    let streak: StreakSummary
    let memory: Memory?
    let onWrite: (String?) -> Void
    let onTemplate: (EntryTemplate) -> Void
    let onOpenMemory: (JournalEntry) -> Void

    /// An earlier entry worth looking back on.
    struct Memory {
        let entry: JournalEntry
        let label: String
    }

    @State private var now = Date.now

    private var prompt: String { DailyPrompt.prompt(for: now, goals: profile.goals) }
    private var brightness: Double { 0.1 + 0.9 * Double(min(streak.daysThisWeek, 7)) / 7 }

    private var status: String {
        let lantern = profile.displayLanternName
        if streak.wroteToday {
            return streak.current > 1
                ? String(localized: "\(lantern) is glowing: \(streak.current) days in a row.")
                : String(localized: "\(lantern) is glowing. You wrote today.")
        }
        if streak.current > 0 {
            return String(localized: "Write today to keep your \(streak.current)-day glow going.")
        }
        return String(localized: "\(lantern) is waiting for today's first page.")
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            header
            questionCard
            templates
            if let memory {
                memoryCard(memory)
            }
        }
        .foregroundStyle(Theme.ink)
        .fontDesign(.rounded)
        .textCase(nil)
        .padding(.bottom, 6)
        .onReceive(Timer.publish(every: 60, on: .main, in: .common).autoconnect()) { now = $0 }
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("todayCard")
    }

    private var header: some View {
        HStack(spacing: 12) {
            if profile.isOn(.lantern) {
                LanternView(brightness: brightness, size: 72)
            }
            VStack(alignment: .leading, spacing: 4) {
                Text(Greeting.text(for: now, name: profile.name))
                    .font(.system(.title2, design: .rounded, weight: .black))
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityAddTraits(.isHeader)
                    .accessibilityIdentifier("greeting")
                Text(profile.isOn(.lantern) ? status : now.formatted(.dateTime.weekday(.wide).day().month(.wide)))
                    .font(.system(.subheadline, design: .rounded))
                    .foregroundStyle(Theme.inkSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: 0)
        }
        .accessibilityElement(children: .combine)
    }

    private var questionCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            Label("Today's question", systemImage: "sparkle")
                .font(.system(.caption, design: .rounded, weight: .heavy))
                .foregroundStyle(Theme.accent)
            Text(prompt)
                .font(.system(.headline, design: .rounded, weight: .bold))
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityIdentifier("dailyPrompt")
            Button {
                onWrite(prompt)
            } label: {
                Label("Write about this", systemImage: "pencil")
                    .font(.system(.subheadline, design: .rounded, weight: .heavy))
                    .padding(.horizontal, 14)
                    .padding(.vertical, 8)
                    .background(Theme.buttonFill, in: .capsule)
                    .foregroundStyle(.white)
            }
            .buttonStyle(.plain)
            .accessibilityIdentifier("writeAboutPrompt")
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Theme.accentSoft, in: .rect(cornerRadius: 18))
    }

    private var templates: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Start with…")
                .font(.system(.caption, design: .rounded, weight: .heavy))
                .foregroundStyle(Theme.inkSecondary)
            ScrollView(.horizontal) {
                HStack(spacing: 8) {
                    ForEach(EntryTemplate.ordered(for: profile.goals, at: now)) { template in
                        Button {
                            onTemplate(template)
                        } label: {
                            Label(template.title, systemImage: template.symbol)
                                .font(.system(.footnote, design: .rounded, weight: .bold))
                                .padding(.horizontal, 12)
                                .padding(.vertical, 8)
                                .background(Theme.surface, in: .capsule)
                                .overlay(Capsule().strokeBorder(Theme.border, lineWidth: 2))
                        }
                        .buttonStyle(.plain)
                        .accessibilityIdentifier("template-\(template.rawValue)")
                    }
                }
            }
            .scrollIndicators(.hidden)
        }
    }

    private func memoryCard(_ memory: Memory) -> some View {
        Button {
            onOpenMemory(memory.entry)
        } label: {
            HStack(spacing: 12) {
                Image(systemName: "clock.arrow.circlepath")
                    .font(.title3.weight(.semibold))
                    .foregroundStyle(Theme.accent)
                    .frame(width: 32)
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 2) {
                    Text(memory.label)
                        .font(.system(.caption, design: .rounded, weight: .heavy))
                        .foregroundStyle(Theme.inkSecondary)
                    HStack(spacing: 6) {
                        if let mood = memory.entry.mood { Text(mood.emoji) }
                        Text(memory.entry.displayTitle)
                            .font(.system(.subheadline, design: .rounded, weight: .bold))
                            .lineLimit(1)
                    }
                }
                Spacer(minLength: 0)
                Image(systemName: "chevron.right")
                    .font(.footnote.weight(.bold))
                    .foregroundStyle(Theme.inkSecondary)
                    .accessibilityHidden(true)
            }
            .padding(12)
            .background(Theme.surface, in: .rect(cornerRadius: 16))
            .overlay(RoundedRectangle(cornerRadius: 16).strokeBorder(Theme.border, lineWidth: 2))
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier("memoryCard")
    }
}

extension Sequence where Element == JournalEntry {
    /// One entry to look back on: the same date in an earlier year, else a
    /// month ago, else a week ago. Never today's entries.
    func memory(on date: Date = .now, calendar: Calendar = .current) -> TodayCard.Memory? {
        let candidates = filter { $0.deletedAt == nil && !$0.isBlank }
        let today = calendar.dateComponents([.year, .month, .day], from: date)

        if let entry = candidates
            .filter({
                let c = calendar.dateComponents([.year, .month, .day], from: $0.createdAt)
                return c.month == today.month && c.day == today.day && (c.year ?? 0) < (today.year ?? 0)
            })
            .max(by: { $0.createdAt < $1.createdAt }) {
            let years = (today.year ?? 0) - (calendar.component(.year, from: entry.createdAt))
            let label = years == 1
                ? String(localized: "On this day, a year ago")
                : String(localized: "On this day, \(years) years ago")
            return TodayCard.Memory(entry: entry, label: label)
        }

        for (component, label) in [
            (Calendar.Component.month, String(localized: "One month ago")),
            (.weekOfYear, String(localized: "One week ago")),
        ] {
            guard let past = calendar.date(byAdding: component, value: -1, to: date) else { continue }
            if let entry = candidates.first(where: { calendar.isDate($0.createdAt, inSameDayAs: past) }) {
                return TodayCard.Memory(entry: entry, label: label)
            }
        }
        return nil
    }
}
