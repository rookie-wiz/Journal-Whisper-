//
//  JournalGoal.swift
//  Journal-Whisper (shared with the widgets)
//
//  What the writer told us they want from journaling, chosen during
//  onboarding. Goals shape the daily question, the order of templates and a
//  few words here and there. They never change what the app does with data.
//

import Foundation

nonisolated enum JournalGoal: String, CaseIterable, Codable, Identifiable, Sendable {
    case clearMind
    case understandMoods
    case gratitude
    case habit
    case memories
    case growth

    var id: String { rawValue }

    var title: String {
        switch self {
        case .clearMind: String(localized: "Clear my head")
        case .understandMoods: String(localized: "Understand my moods")
        case .gratitude: String(localized: "Notice the good")
        case .habit: String(localized: "Build a writing habit")
        case .memories: String(localized: "Remember my days")
        case .growth: String(localized: "Grow and reflect")
        }
    }

    var symbol: String {
        switch self {
        case .clearMind: "wind"
        case .understandMoods: "face.smiling"
        case .gratitude: "heart"
        case .habit: "flame"
        case .memories: "photo.on.rectangle"
        case .growth: "leaf"
        }
    }

    /// Open, non-judgmental questions under 20 words that give no advice,
    /// following the same rules as the offline prompt bank.
    var prompts: [String] {
        switch self {
        case .clearMind: [
            "What's taking up the most space in your mind right now?",
            "If you could set one thought down for tonight, which would it be?",
            "What's one thing you keep coming back to today?",
            "What would you like to let go of before you sleep?",
        ]
        case .understandMoods: [
            "How are you feeling right now, in a few honest words?",
            "When did your mood shift today, and what was happening?",
            "What feeling showed up most this week?",
            "Where do you notice today's mood in your body?",
        ]
        case .gratitude: [
            "What's one small thing that went right today?",
            "Who made your day a little better, and how?",
            "What are you quietly grateful for right now?",
            "What's something ordinary you'd miss if it were gone?",
        ]
        case .habit: [
            "What's one sentence that sums up today?",
            "What happened today that you'd like to remember?",
            "What's on your mind in this exact moment?",
            "If today had a title, what would it be?",
        ]
        case .memories: [
            "What did today look, sound or smell like?",
            "What would you like to remember about today a year from now?",
            "Who did you spend time with today, and what did you talk about?",
            "What made you smile or laugh today?",
        ]
        case .growth: [
            "What did you learn about yourself this week?",
            "What's something you handled better than you would have before?",
            "What's one thing you'd like to try differently tomorrow?",
            "What are you curious about right now?",
        ]
        }
    }

    /// Prompts for anyone who hasn't chosen a goal.
    static let generalPrompts: [String] = [
        "What was the best part of your day, even if it was small?",
        "What's something you noticed today that you'd usually overlook?",
        "What's one thing you're looking forward to?",
        "If today had a title, what would it be?",
        "Who did you think about today, and why?",
    ]
}

/// One question a day, the same in the app and the widgets, shaped by goals.
nonisolated enum DailyPrompt {
    static func prompt(for date: Date, goals: [JournalGoal], calendar: Calendar = .current) -> String {
        let pool = pool(for: goals)
        let day = calendar.ordinality(of: .day, in: .era, for: date) ?? 0
        return pool[day % pool.count]
    }

    /// Goal prompts interleaved (first of each goal, then second of each…) so
    /// consecutive days rotate between goals rather than exhausting one.
    static func pool(for goals: [JournalGoal]) -> [String] {
        let chosen = JournalGoal.allCases.filter(goals.contains)
        guard !chosen.isEmpty else { return JournalGoal.generalPrompts }
        let longest = chosen.map(\.prompts.count).max() ?? 0
        var pool: [String] = []
        for index in 0..<longest {
            for goal in chosen where index < goal.prompts.count {
                let prompt = goal.prompts[index]
                if !pool.contains(prompt) { pool.append(prompt) }
            }
        }
        return pool
    }
}

/// A warm hello that follows the time of day.
nonisolated enum Greeting {
    static func text(for date: Date, name: String, calendar: Calendar = .current) -> String {
        let hour = calendar.component(.hour, from: date)
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        let base: String = switch hour {
        case 5..<12: String(localized: "Good morning")
        case 12..<17: String(localized: "Good afternoon")
        case 17..<22: String(localized: "Good evening")
        default: String(localized: "Hello, night owl")
        }
        guard !trimmed.isEmpty else { return base }
        return hour >= 22 || hour < 5 ? String(localized: "Hello, \(trimmed)") : "\(base), \(trimmed)"
    }
}
