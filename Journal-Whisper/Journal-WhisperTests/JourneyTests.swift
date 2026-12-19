//
//  JourneyTests.swift
//  Journal-WhisperTests
//
//  Badges, keepsakes, progress bars and the theme choice.
//

import Foundation
import Testing
@testable import Journal_Whisper

private let calendar: Calendar = {
    var calendar = Calendar(identifier: .gregorian)
    calendar.timeZone = TimeZone(identifier: "Asia/Kolkata")!
    calendar.firstWeekday = 2
    return calendar
}()

/// Noon on a day in December 2026. The 7th and 14th are Mondays.
private func december(_ day: Int) -> Date {
    calendar.date(from: DateComponents(year: 2026, month: 12, day: day, hour: 12))!
}

private func stats(_ days: [Int], moods: Int = 0, now: Int = 31) -> JourneyStats {
    JourneyStats(entryDates: days.map(december), moodCount: moods, now: december(now), calendar: calendar)
}

struct BadgeTests {
    @Test func emptyJournalHasNothing() {
        let empty = stats([])
        #expect(empty == JourneyStats())
        #expect(Badge.earned(in: empty).isEmpty)
        #expect(Keepsake.allCases.allSatisfy { !$0.isFound(in: empty) })
        #expect(Badge.next(in: empty)?.title == Badge.firstPage.title)
    }

    @Test func countsDaysEntriesAndStreaks() {
        let result = stats([1, 1, 2, 3, 5])
        #expect(result.entryCount == 5)
        #expect(result.daysWritten == 4)
        #expect(result.longestStreak == 3)
        #expect(Badge.earned(in: result) == [.firstPage, .threeDays])
    }

    @Test func aBrokenStreakKeepsItsBadge() {
        #expect(Badge.threeDays.isEarned(in: stats([1, 2, 3], now: 30)))
    }

    @Test func fullWeekNeedsFiveDaysInTheSameWeek() {
        #expect(stats([7, 8, 9, 10, 11]).goalWeeks == 1)
        // Five days in a row across a week boundary.
        #expect(stats([11, 12, 13, 14, 15]).goalWeeks == 0)
    }

    @Test func comingBackAfterAWeekCounts() {
        #expect(stats([1, 8]).comebacks == 1)
        #expect(stats([1, 7]).comebacks == 0)
    }

    @Test func futureEntriesDoNotCount() {
        #expect(stats([1, 20], now: 2).daysWritten == 1)
    }

    @Test func nextBadgeFollowsPagesOnly() {
        #expect(Badge.next(in: JourneyStats(entryCount: 4)) ==
                NextBadge(title: Badge.tenPages.title, symbol: Badge.tenPages.symbol, current: 4, target: 10))
        #expect(Badge.next(in: JourneyStats(entryCount: 10))?.target == 50)
        #expect(Badge.next(in: JourneyStats(entryCount: 50)) == nil)
    }

    @Test func keepsakesArriveInOrder() {
        #expect(Keepsake.allCases.map(\.daysNeeded) == Keepsake.allCases.map(\.daysNeeded).sorted())
        #expect(Keepsake.next(in: JourneyStats(daysWritten: 4)) == .shell)
        #expect(Keepsake.next(in: JourneyStats(daysWritten: 100)) == nil)
    }
}

struct ProgressItemTests {
    @Test func barsStayBetweenEmptyAndFull() {
        #expect(ProgressItem.week(daysWritten: 0).fraction == 0)
        let full = ProgressItem.week(daysWritten: 7)
        #expect(full.fraction == 1 && full.isComplete && full.value == "5/5")
    }

    @Test func lanternBarCountsFromTheLastStage() {
        let item = ProgressItem.lantern(LanternState(daysWritten: 9, streak: 0, daysSinceLastEntry: 0))
        #expect(item?.current == 2)
        #expect(item?.target == 7)
        #expect(ProgressItem.lantern(LanternState(daysWritten: 30, streak: 0, daysSinceLastEntry: 0)) == nil)
    }

    @Test func snapshotShowsWhatIsTurnedOn() {
        var snapshot = WidgetSnapshot(recentDays: [calendar.startOfDay(for: december(8))], totalDaysWritten: 1,
                                      nextBadge: NextBadge(title: "Ten pages", symbol: "book", current: 1, target: 10))
        let now = december(8)
        #expect(snapshot.progressItems(at: now, calendar: calendar).map(\.id) == ["week", "lantern", "badge"])
        snapshot.showsProgress = false
        snapshot.showsLantern = false
        #expect(snapshot.progressItems(at: now, calendar: calendar).map(\.id) == ["week"])
        // A new week empties the weekly bar even if the app hasn't run.
        #expect(snapshot.progressItems(at: december(15), calendar: calendar).first?.current == 0)
    }

    @Test func snapshotsFromEarlierVersionsStillLoad() throws {
        let old = Data(#"{"name":"Sam","lanternName":"Lumi","goals":[],"showsLantern":true,"recentDays":[],"streakAtLastEntry":2,"totalDaysWritten":4}"#.utf8)
        let snapshot = try JSONDecoder().decode(WidgetSnapshot.self, from: old)
        #expect(snapshot.name == "Sam" && snapshot.nextBadge == nil && snapshot.showsProgress == nil)
    }
}

@MainActor
struct ThemeStoreTests {
    private func defaults() -> UserDefaults { UserDefaults(suiteName: "theme.\(UUID().uuidString)")! }

    @Test func startsCozyAndRemembersTheChoice() {
        let defaults = defaults()
        let store = ThemeStore(defaults: defaults)
        #expect(store.theme == .cozy)
        store.select(.ocean)
        #expect(ThemeStore(defaults: defaults).theme == .ocean)
    }

    @Test func reloadPicksUpTheAppsChange() {
        let defaults = defaults()
        let widget = ThemeStore(defaults: defaults)
        ThemeStore(defaults: defaults).select(.forest)
        #expect(widget.theme == .cozy)
        widget.reload()
        #expect(widget.theme == .forest)
    }

    @Test func unknownThemeFallsBackToCozy() {
        let defaults = defaults()
        defaults.set("retired", forKey: ThemeStore.key)
        #expect(ThemeStore(defaults: defaults).theme == .cozy)
    }
}
