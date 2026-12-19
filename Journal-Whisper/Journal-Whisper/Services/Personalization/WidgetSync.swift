//
//  WidgetSync.swift
//  Journal-Whisper
//
//  Builds the widgets' snapshot from the journal and profile, and reloads the
//  widgets only when it actually changed.
//

import Foundation
import WidgetKit

enum WidgetSync {
    static func snapshot(
        entries: some Sequence<JournalEntry>,
        profile: UserProfile,
        now: Date = .now,
        calendar: Calendar = .current
    ) -> WidgetSnapshot {
        let dates = entries.countedForStreaks.filter { $0 <= now }
        let days = Set(dates.map(calendar.startOfDay(for:)))
        let cutoff = calendar.date(byAdding: .day, value: -14, to: calendar.startOfDay(for: now)) ?? now
        let recent = days.filter { $0 >= cutoff }.sorted(by: >)

        // The run of days ending at the most recent entry.
        var streak = 0
        if var day = recent.first {
            let weeks = WeekCalendar(calendar: calendar)
            while days.contains(day) {
                streak += 1
                day = weeks.previousDay(day)
            }
        }

        return WidgetSnapshot(
            name: profile.trimmedName,
            lanternName: profile.displayLanternName,
            goals: profile.goals,
            showsLantern: profile.isOn(.lantern),
            recentDays: recent,
            streakAtLastEntry: streak,
            totalDaysWritten: days.count,
            showsProgress: profile.isOn(.progress),
            nextBadge: Badge.next(in: JourneyStats(entryDates: dates, moodCount: 0, now: now, calendar: calendar))
        )
    }

    static func publish(_ snapshot: WidgetSnapshot) {
        #if DEBUG
        if ProcessInfo.processInfo.arguments.contains("-uiTesting") { return }
        #endif
        if WidgetStore.save(snapshot) {
            WidgetCenter.shared.reloadAllTimelines()
        }
    }
}
