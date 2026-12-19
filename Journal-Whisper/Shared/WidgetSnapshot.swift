//
//  WidgetSnapshot.swift
//  Journal-Whisper (shared with the widgets)
//
//  The little the widgets are allowed to know: names, goals, and which days
//  had an entry, and progress towards the next badge. Never any titles, text
//  or moods, so nothing you wrote
//  appears on the Home Screen or Lock Screen. The app writes it to the shared
//  App Group whenever the journal or your preferences change.
//

import Foundation

nonisolated struct WidgetSnapshot: Codable, Equatable, Sendable {
    var name: String = ""
    var lanternName: String = ""
    var goals: [JournalGoal] = []
    var showsLantern: Bool = true
    /// Start of each day with an entry, most recent first, for the last two weeks.
    var recentDays: [Date] = []
    /// The streak as of the most recent entry day.
    var streakAtLastEntry: Int = 0
    /// Distinct days with an entry, ever: how big the lantern has grown.
    /// Optional so snapshots saved by 1.0, which don't have it, still decode.
    var totalDaysWritten: Int?
    /// Whether to show badges and progress bars. Optional for the same reason; nil means yes.
    var showsProgress: Bool?
    /// The badge closest to being earned.
    var nextBadge: NextBadge?

    static let placeholder = WidgetSnapshot(lanternName: "Lumi", streakAtLastEntry: 0)

    struct Status: Equatable, Sendable {
        var wroteToday: Bool
        var streak: Int
        var daysThisWeek: Int
        /// Which days of the current week (in order) had an entry.
        var week: [Bool]
    }

    /// What the widgets show at `now`, which may be days after the app last ran.
    func status(at now: Date, calendar: Calendar = .current) -> Status {
        let today = calendar.startOfDay(for: now)
        let days = Set(recentDays.map(calendar.startOfDay(for:)))
        let wroteToday = days.contains(today)
        let latest = days.filter { $0 <= today }.max()
        let streak: Int
        if let latest, let gap = calendar.dateComponents([.day], from: latest, to: today).day, gap <= 1 {
            streak = streakAtLastEntry
        } else {
            streak = 0
        }

        var week: [Bool] = []
        if let interval = calendar.dateInterval(of: .weekOfYear, for: now) {
            var day = interval.start
            while day < interval.end {
                week.append(days.contains(day))
                guard let next = calendar.date(byAdding: .day, value: 1, to: day) else { break }
                day = calendar.startOfDay(for: next)
            }
        }
        return Status(wroteToday: wroteToday, streak: streak, daysThisWeek: week.filter { $0 }.count, week: week)
    }

    /// The lantern at `now`, which may be days after the app last ran.
    func lantern(at now: Date, calendar: Calendar = .current) -> LanternState {
        let daysWritten = totalDaysWritten ?? recentDays.count
        let today = calendar.startOfDay(for: now)
        let latest = recentDays.map(calendar.startOfDay(for:)).filter { $0 <= today }.max()
        let gap: Int?
        if let latest {
            gap = calendar.dateComponents([.day], from: latest, to: today).day
        } else {
            // Wrote before, but not in the last two weeks.
            gap = daysWritten > 0 ? 14 : nil
        }
        return LanternState(
            daysWritten: daysWritten,
            streak: status(at: now, calendar: calendar).streak,
            daysSinceLastEntry: gap
        )
    }

    /// The progress bars at `now`, in the same order as Insights.
    func progressItems(at now: Date, calendar: Calendar = .current) -> [ProgressItem] {
        var items = [ProgressItem.week(daysWritten: status(at: now, calendar: calendar).daysThisWeek)]
        if showsLantern, let item = ProgressItem.lantern(lantern(at: now, calendar: calendar)) { items.append(item) }
        if showsProgress != false, let nextBadge { items.append(.badge(nextBadge)) }
        return items
    }

    var displayLanternName: String {
        let trimmed = lanternName.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.isEmpty ? String(localized: "Your lantern") : trimmed
    }
}

/// Reads and writes the snapshot in the App Group both targets share.
nonisolated enum WidgetStore {
    static let appGroup = "group.com.shubh.Journal-Whisper"
    static let key = "widgetSnapshot"
    static let widgetKinds = ["LanternWidget", "PromptWidget", "StreakAccessoryWidget", "ProgressWidget"]

    static var defaults: UserDefaults { UserDefaults(suiteName: appGroup) ?? .standard }

    static func load(from defaults: UserDefaults = WidgetStore.defaults) -> WidgetSnapshot {
        guard let data = defaults.data(forKey: key),
              let snapshot = try? JSONDecoder().decode(WidgetSnapshot.self, from: data)
        else { return WidgetSnapshot() }
        return snapshot
    }

    /// Returns true if the stored snapshot changed.
    @discardableResult
    static func save(_ snapshot: WidgetSnapshot, to defaults: UserDefaults = WidgetStore.defaults) -> Bool {
        guard load(from: defaults) != snapshot, let data = try? JSONEncoder().encode(snapshot) else { return false }
        defaults.set(data, forKey: key)
        return true
    }
}
