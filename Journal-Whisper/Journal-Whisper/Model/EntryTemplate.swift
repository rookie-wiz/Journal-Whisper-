//
//  EntryTemplate.swift
//  Journal-Whisper
//
//  Starting points for a new entry. A template only fills in a few headings;
//  if nothing is written under them, the entry is discarded like a blank one.
//

import Foundation

nonisolated enum EntryTemplate: String, CaseIterable, Identifiable, Sendable {
    case gratitude
    case brainDump
    case moodCheckIn
    case morningPages
    case eveningWindDown
    case wins

    var id: String { rawValue }

    var title: String {
        switch self {
        case .gratitude: String(localized: "Three good things")
        case .brainDump: String(localized: "Brain dump")
        case .moodCheckIn: String(localized: "Mood check-in")
        case .morningPages: String(localized: "Morning intentions")
        case .eveningWindDown: String(localized: "Evening wind-down")
        case .wins: String(localized: "Small wins")
        }
    }

    var symbol: String {
        switch self {
        case .gratitude: "heart.text.square"
        case .brainDump: "cloud.rain"
        case .moodCheckIn: "face.smiling"
        case .morningPages: "sunrise"
        case .eveningWindDown: "moon.stars"
        case .wins: "trophy"
        }
    }

    /// The headings the entry starts with.
    var starterText: String {
        switch self {
        case .gratitude:
            String(localized: "Three good things today:\n1. \n2. \n3. \n\nWhy they mattered:\n")
        case .brainDump:
            String(localized: "Everything on my mind right now:\n\n")
        case .moodCheckIn:
            String(localized: "Right now I feel:\n\nWhat might be behind it:\n\nWhat I need:\n")
        case .morningPages:
            String(localized: "Today I'd like to:\n\nOne thing I'm looking forward to:\n\nHow I want to feel tonight:\n")
        case .eveningWindDown:
            String(localized: "The best part of today:\n\nSomething that was hard:\n\nWhat I'm ready to let go of:\n")
        case .wins:
            String(localized: "Small wins from today:\n- \n- \n- \n")
        }
    }

    /// Goals this template suits, for ordering.
    var goals: Set<JournalGoal> {
        switch self {
        case .gratitude: [.gratitude, .memories]
        case .brainDump: [.clearMind]
        case .moodCheckIn: [.understandMoods, .clearMind]
        case .morningPages: [.habit, .growth]
        case .eveningWindDown: [.clearMind, .memories, .habit]
        case .wins: [.growth, .gratitude]
        }
    }

    /// Templates matching the writer's goals first, then the rest; morning or
    /// evening templates move up at their time of day.
    static func ordered(for goals: [JournalGoal], at date: Date = .now, calendar: Calendar = .current) -> [EntryTemplate] {
        let hour = calendar.component(.hour, from: date)
        let timely: EntryTemplate = hour < 12 ? .morningPages : .eveningWindDown
        let chosen = Set(goals)
        return allCases.enumerated().sorted { a, b in
            func score(_ t: EntryTemplate) -> Int {
                t.goals.intersection(chosen).count * 2 + (t == timely ? 1 : 0)
            }
            let (sa, sb) = (score(a.element), score(b.element))
            return sa != sb ? sa > sb : a.offset < b.offset
        }.map(\.element)
    }
}
