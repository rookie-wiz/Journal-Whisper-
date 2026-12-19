//
//  Badges.swift
//  Journal-Whisper
//
//  Badges and keepsakes: small rewards for writing, worked out fresh from the
//  journal and never stored. A broken streak or a break never takes one away.
//  Nothing here depends on which mood you feel, only on showing up.
//

import Foundation

/// The facts badges and keepsakes are judged on.
nonisolated struct JourneyStats: Equatable, Sendable {
    var entryCount = 0
    var daysWritten = 0
    var longestStreak = 0
    var moodCount = 0
    /// Weeks that reached the weekly goal.
    var goalWeeks = 0
    /// Times writing picked up again after a week or more away.
    var comebacks = 0

    init(entryCount: Int = 0, daysWritten: Int = 0, longestStreak: Int = 0, moodCount: Int = 0,
         goalWeeks: Int = 0, comebacks: Int = 0) {
        self.entryCount = entryCount
        self.daysWritten = daysWritten
        self.longestStreak = longestStreak
        self.moodCount = moodCount
        self.goalWeeks = goalWeeks
        self.comebacks = comebacks
    }

    init(entryDates: [Date], moodCount: Int, now: Date = .now, calendar: Calendar = .current) {
        let weeks = WeekCalendar(calendar: calendar)
        let dates = entryDates.filter { $0 <= now }
        let days = Set(dates.map(weeks.day(of:))).sorted()
        let perWeek = Dictionary(grouping: days) { weeks.week(containing: $0).start }
        self.init(
            entryCount: dates.count,
            daysWritten: days.count,
            longestStreak: StreakCalculator(calendar: calendar).summary(entryDates: dates, now: now).longest,
            moodCount: moodCount,
            goalWeeks: perWeek.values.filter { $0.count >= WeeklyGoal.days }.count,
            comebacks: zip(days, days.dropFirst()).filter {
                (calendar.dateComponents([.day], from: $0, to: $1).day ?? 0) >= 7
            }.count
        )
    }
}

nonisolated enum Badge: String, CaseIterable, Identifiable, Sendable {
    case firstPage, threeDays, namedAFeeling
    case tenPages, goalWeek, sevenDays
    case welcomeBack, fiftyPages, thirtyDays

    var id: String { rawValue }

    var title: String {
        switch self {
        case .firstPage: String(localized: "First page")
        case .threeDays: String(localized: "Three-day glow")
        case .namedAFeeling: String(localized: "Named a feeling")
        case .tenPages: String(localized: "Ten pages")
        case .goalWeek: String(localized: "Full week")
        case .sevenDays: String(localized: "Seven-day glow")
        case .welcomeBack: String(localized: "Welcome back")
        case .fiftyPages: String(localized: "Fifty pages")
        case .thirtyDays: String(localized: "Thirty-day glow")
        }
    }

    /// How it's earned.
    var detail: String {
        switch self {
        case .firstPage: String(localized: "Write your first entry.")
        case .threeDays: String(localized: "Write three days in a row.")
        case .namedAFeeling: String(localized: "Add a mood to an entry.")
        case .tenPages: String(localized: "Write ten entries.")
        case .goalWeek: String(localized: "Write on \(WeeklyGoal.days) days in one week.")
        case .sevenDays: String(localized: "Write seven days in a row.")
        case .welcomeBack: String(localized: "Come back to your journal after a week or more away.")
        case .fiftyPages: String(localized: "Write fifty entries.")
        case .thirtyDays: String(localized: "Write thirty days in a row.")
        }
    }

    var symbol: String {
        switch self {
        case .firstPage: "pencil.line"
        case .threeDays: "flame"
        case .namedAFeeling: "face.smiling"
        case .tenPages: "book"
        case .goalWeek: "calendar"
        case .sevenDays: "sun.max"
        case .welcomeBack: "hand.wave"
        case .fiftyPages: "books.vertical"
        case .thirtyDays: "moon.stars"
        }
    }

    var target: Int {
        switch self {
        case .firstPage, .namedAFeeling, .goalWeek, .welcomeBack: 1
        case .threeDays: 3
        case .sevenDays: 7
        case .tenPages: 10
        case .thirtyDays: 30
        case .fiftyPages: 50
        }
    }

    func current(in stats: JourneyStats) -> Int {
        switch self {
        case .firstPage, .tenPages, .fiftyPages: stats.entryCount
        case .threeDays, .sevenDays, .thirtyDays: stats.longestStreak
        case .namedAFeeling: stats.moodCount
        case .goalWeek: stats.goalWeeks
        case .welcomeBack: stats.comebacks
        }
    }

    func isEarned(in stats: JourneyStats) -> Bool { current(in: stats) >= target }

    static func earned(in stats: JourneyStats) -> Set<Badge> {
        Set(allCases.filter { $0.isEarned(in: stats) })
    }

    /// The next badge for the progress bar. Only page counts, which never go
    /// backwards: a streak bar would empty after a missed day, being away isn't
    /// a goal, and moods stay out of widgets.
    static func next(in stats: JourneyStats) -> NextBadge? {
        [Badge.firstPage, .tenPages, .fiftyPages].first { !$0.isEarned(in: stats) }.map {
            NextBadge(title: $0.title, symbol: $0.symbol, current: $0.current(in: stats), target: $0.target)
        }
    }
}

/// Little things the lantern finds along the way, one by one, as writing days add up.
nonisolated enum Keepsake: String, CaseIterable, Identifiable, Sendable {
    case feather, acorn, shell, clover, key, compass, moon, star

    var id: String { rawValue }

    var name: String {
        switch self {
        case .feather: String(localized: "Feather")
        case .acorn: String(localized: "Acorn")
        case .shell: String(localized: "Shell")
        case .clover: String(localized: "Clover")
        case .key: String(localized: "Old key")
        case .compass: String(localized: "Compass")
        case .moon: String(localized: "Moon")
        case .star: String(localized: "Star")
        }
    }

    var emoji: String {
        switch self {
        case .feather: "🪶"
        case .acorn: "🌰"
        case .shell: "🐚"
        case .clover: "🍀"
        case .key: "🗝️"
        case .compass: "🧭"
        case .moon: "🌙"
        case .star: "⭐️"
        }
    }

    /// Total writing days needed to find it.
    var daysNeeded: Int {
        switch self {
        case .feather: 1
        case .acorn: 4
        case .shell: 10
        case .clover: 18
        case .key: 28
        case .compass: 40
        case .moon: 60
        case .star: 100
        }
    }

    func isFound(in stats: JourneyStats) -> Bool { stats.daysWritten >= daysNeeded }

    static func next(in stats: JourneyStats) -> Keepsake? { allCases.first { !$0.isFound(in: stats) } }
}

extension Sequence where Element == JournalEntry {
    /// Progress from the entries that count: in the journal and not blank.
    var journeyStats: JourneyStats {
        let counted = filter { $0.deletedAt == nil && !$0.isBlank }
        return JourneyStats(entryDates: counted.map(\.createdAt), moodCount: counted.filter { $0.mood != nil }.count)
    }
}
