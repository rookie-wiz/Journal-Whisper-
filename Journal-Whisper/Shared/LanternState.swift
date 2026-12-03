//
//  LanternState.swift
//  Journal-Whisper (shared with the widgets)
//
//  The lantern companion, worked out fresh from the days you wrote and never
//  stored, so edits, deletions and time-zone changes can't leave it stale.
//
//  Two separate things:
//  - Stage (size) grows with the total days you've written. It never shrinks.
//  - Brightness and mood follow how recently you wrote. Missing days only dim
//    it, and never below a tiny flame: the lantern never goes out.
//

import Foundation

nonisolated struct LanternState: Equatable, Sendable {

    enum Stage: Int, CaseIterable, Comparable, Sendable {
        case spark, candle, lantern, bright, beacon

        init(daysWritten: Int) {
            self = Self.allCases.last { daysWritten >= $0.daysNeeded } ?? .spark
        }

        /// Total writing days needed to reach this stage.
        var daysNeeded: Int {
            switch self {
            case .spark: 0
            case .candle: 3
            case .lantern: 7
            case .bright: 14
            case .beacon: 30
            }
        }

        /// 0 (smallest) to 1 (fully grown), for drawing.
        var growth: Double { Double(rawValue) / Double(Self.allCases.count - 1) }

        var next: Stage? { Stage(rawValue: rawValue + 1) }

        static func < (a: Stage, b: Stage) -> Bool { a.rawValue < b.rawValue }
    }

    enum Mood: String, Sendable {
        /// Wrote today.
        case glowing
        /// Hasn't written yet today, but did yesterday (or is brand new).
        case waiting
        /// Missed a day or two.
        case sleepy
        /// Missed several days: resting on a tiny flame, never out.
        case resting
    }

    /// The dimmest the lantern ever gets.
    static let minimumBrightness = 0.12

    /// Distinct days with at least one entry, ever.
    let daysWritten: Int
    /// Consecutive days ending today or yesterday.
    let streak: Int
    /// Whole days since the last entry: 0 = today. nil if nothing written yet.
    let daysSinceLastEntry: Int?

    init(daysWritten: Int, streak: Int, daysSinceLastEntry: Int?) {
        self.daysWritten = max(daysWritten, 0)
        self.streak = max(streak, 0)
        self.daysSinceLastEntry = daysSinceLastEntry.map { max($0, 0) }
    }

    /// - Parameter writtenDays: dates of entries that count (any time of day).
    init(writtenDays: some Sequence<Date>, now: Date = .now, calendar: Calendar = .current) {
        let today = calendar.startOfDay(for: now)
        // Future-dated entries (clock changes) don't count yet.
        let days = Set(writtenDays.lazy.filter { $0 <= now }.map(calendar.startOfDay(for:)))
        guard let latest = days.max() else {
            self.init(daysWritten: 0, streak: 0, daysSinceLastEntry: nil)
            return
        }
        let gap = calendar.dateComponents([.day], from: latest, to: today).day ?? 0

        var streak = 0
        if gap <= 1 {
            var day = latest
            while days.contains(day) {
                streak += 1
                guard let previous = calendar.date(byAdding: .day, value: -1, to: day) else { break }
                day = calendar.startOfDay(for: previous)
            }
        }
        self.init(daysWritten: days.count, streak: streak, daysSinceLastEntry: gap)
    }

    var stage: Stage { Stage(daysWritten: daysWritten) }

    var mood: Mood {
        switch daysSinceLastEntry {
        case nil, 1?: .waiting
        case 0?: .glowing
        case 2?, 3?: .sleepy
        default: .resting
        }
    }

    /// 0–1. Brightest when you wrote today, a little brighter for a longer
    /// streak, and slowly dimmer with each missed day, down to a tiny flame.
    var brightness: Double {
        let streakBonus = Double(min(streak, 7)) / 7
        let value: Double = switch daysSinceLastEntry {
        case nil: 0.4
        case 0?: 0.8 + 0.2 * streakBonus
        case 1?: 0.6 + 0.15 * streakBonus
        case 2?: 0.42
        case 3?: 0.3
        case 4?, 5?, 6?: 0.2
        default: Self.minimumBrightness
        }
        return max(value, Self.minimumBrightness)
    }

    /// Writing days left until the next stage, or nil when fully grown.
    var daysUntilNextStage: Int? {
        stage.next.map { $0.daysNeeded - daysWritten }
    }
}

// MARK: - Words
//
// Everything the lantern says lives here, so it's easy to rewrite in your own
// voice. None of it ever includes anything from the journal.

nonisolated extension LanternState.Stage {
    var name: String {
        switch self {
        case .spark: String(localized: "Spark")
        case .candle: String(localized: "Little flame")
        case .lantern: String(localized: "Lantern")
        case .bright: String(localized: "Bright lantern")
        case .beacon: String(localized: "Beacon")
        }
    }
}

nonisolated extension LanternState {
    /// One line about how the lantern is doing right now.
    func message(lanternName: String) -> String {
        if daysWritten == 0 {
            return String(localized: "\(lanternName) is waiting for your first page.")
        }
        switch mood {
        case .glowing:
            return streak > 1
                ? String(localized: "\(lanternName) is glowing: \(streak) days in a row.")
                : String(localized: "\(lanternName) is glowing. You wrote today.")
        case .waiting:
            return streak > 1
                ? String(localized: "Write today to keep your \(streak)-day glow going.")
                : String(localized: "\(lanternName) is ready when you are.")
        case .sleepy:
            return String(localized: "\(lanternName) is a little sleepy. A few lines will wake it up.")
        case .resting:
            return String(localized: "\(lanternName) is resting on a tiny flame. It'll light up when you're back.")
        }
    }

    /// How far it is from growing, or nil when fully grown.
    var growthMessage: String? {
        guard let next = stage.next, let left = daysUntilNextStage else { return nil }
        return left == 1
            ? String(localized: "1 more writing day until it becomes a \(next.name.lowercased()).")
            : String(localized: "\(left) more writing days until it becomes a \(next.name.lowercased()).")
    }
}

/// A moment worth a small lantern reaction: the first entry of the day.
nonisolated enum LanternEvent: Equatable, Sendable {
    /// Lit for today.
    case lit(streak: Int)
    /// Lit after two or more days away.
    case welcomeBack
    /// Lit, and grew into a new stage.
    case grew(LanternState.Stage)

    /// The reaction for going from `old` to `new`, if any. Only the first entry
    /// of a day reacts; more entries the same day, edits and restores don't.
    init?(from old: LanternState, to new: LanternState) {
        guard new.daysSinceLastEntry == 0, old.daysSinceLastEntry != 0 else { return nil }
        if new.stage > old.stage {
            self = .grew(new.stage)
        } else if let gap = old.daysSinceLastEntry, gap >= 2 {
            self = .welcomeBack
        } else {
            self = .lit(streak: new.streak)
        }
    }

    func title(lanternName: String) -> String {
        switch self {
        case .lit(let streak) where streak > 1: String(localized: "\(streak) days in a row")
        case .lit: String(localized: "\(lanternName) is glowing")
        case .welcomeBack: String(localized: "Welcome back!")
        case .grew(let stage): String(localized: "\(lanternName) grew into a \(stage.name.lowercased())")
        }
    }

    func detail(lanternName: String) -> String {
        switch self {
        case .lit(let streak) where streak > 1: String(localized: "\(lanternName) is shining a little brighter.")
        case .lit: String(localized: "Thanks for writing today.")
        case .welcomeBack: String(localized: "\(lanternName) is glowing again.")
        case .grew: String(localized: "All from the days you've written.")
        }
    }
}
