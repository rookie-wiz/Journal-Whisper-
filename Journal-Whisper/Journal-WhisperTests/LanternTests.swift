//
//  LanternTests.swift
//  Journal-WhisperTests
//
//  The lantern companion: grows with days written and never shrinks, dims
//  with missed days but never goes out, reacts once a day, and its reminders
//  stay quiet instead of nagging.
//

import Foundation
import Testing
@testable import Journal_Whisper

private var calendar: Calendar {
    var c = Calendar(identifier: .gregorian)
    c.timeZone = TimeZone(identifier: "Asia/Kolkata")!
    return c
}

private func date(_ y: Int, _ m: Int, _ d: Int, _ h: Int = 12) -> Date {
    calendar.date(from: DateComponents(year: y, month: m, day: d, hour: h))!
}

private func state(_ days: Int, streak: Int = 0, gap: Int?) -> LanternState {
    LanternState(daysWritten: days, streak: streak, daysSinceLastEntry: gap)
}

struct LanternStateTests {

    @Test func fromWrittenDays() {
        let now = date(2026, 12, 3, 20)
        // Two entries today, one yesterday, one a week ago.
        let days = [date(2026, 12, 3, 8), date(2026, 12, 3, 9), date(2026, 12, 2), date(2026, 11, 26)]
        let lantern = LanternState(writtenDays: days, now: now, calendar: calendar)
        #expect(lantern == state(3, streak: 2, gap: 0))
        #expect(lantern.mood == .glowing)
    }

    @Test func streakSurvivesUntilTheEndOfToday() {
        let lantern = LanternState(writtenDays: [date(2026, 12, 1), date(2026, 12, 2)],
                                   now: date(2026, 12, 3, 21), calendar: calendar)
        #expect(lantern.streak == 2)
        #expect(lantern.mood == .waiting)
    }

    @Test func futureEntriesDoNotCount() {
        let lantern = LanternState(writtenDays: [date(2026, 12, 5)], now: date(2026, 12, 3), calendar: calendar)
        #expect(lantern == state(0, gap: nil))
    }

    @Test func stagesGrowWithDaysWritten() {
        #expect(LanternState.Stage(daysWritten: 0) == .spark)
        #expect(LanternState.Stage(daysWritten: 2) == .spark)
        #expect(LanternState.Stage(daysWritten: 3) == .candle)
        #expect(LanternState.Stage(daysWritten: 7) == .lantern)
        #expect(LanternState.Stage(daysWritten: 14) == .bright)
        #expect(LanternState.Stage(daysWritten: 30) == .beacon)
        #expect(LanternState.Stage(daysWritten: 400) == .beacon)
        #expect(state(5, gap: 0).daysUntilNextStage == 2)
        #expect(state(30, gap: 0).daysUntilNextStage == nil)
    }

    @Test func missedDaysDimButNeverShrinkOrGoOut() {
        let written = 20
        let brightness = (0...60).map { state(written, gap: $0).brightness }
        // Never brighter after missing another day.
        #expect(zip(brightness, brightness.dropFirst()).allSatisfy { $0 >= $1 })
        #expect(brightness.allSatisfy { $0 >= LanternState.minimumBrightness })
        #expect(state(written, gap: 60).brightness == LanternState.minimumBrightness)
        // Size depends only on days written.
        #expect((0...60).allSatisfy { state(written, gap: $0).stage == .bright })
    }

    @Test func longerStreaksShineBrighter() {
        #expect(state(10, streak: 7, gap: 0).brightness > state(10, streak: 1, gap: 0).brightness)
        #expect(state(10, streak: 7, gap: 0).brightness <= 1)
    }

    @Test func moods() {
        #expect(state(0, gap: nil).mood == .waiting)
        #expect(state(4, gap: 0).mood == .glowing)
        #expect(state(4, gap: 1).mood == .waiting)
        #expect(state(4, gap: 2).mood == .sleepy)
        #expect(state(4, gap: 3).mood == .sleepy)
        #expect(state(4, gap: 4).mood == .resting)
        #expect(state(4, gap: 40).mood == .resting)
    }
}

struct LanternEventTests {

    @Test func firstEntryOfTheDayReacts() {
        #expect(LanternEvent(from: state(4, streak: 4, gap: 1), to: state(5, streak: 5, gap: 0)) == .lit(streak: 5))
        #expect(LanternEvent(from: state(0, gap: nil), to: state(1, streak: 1, gap: 0)) == .lit(streak: 1))
    }

    @Test func moreEntriesTheSameDayDoNot() {
        #expect(LanternEvent(from: state(5, streak: 5, gap: 0), to: state(5, streak: 5, gap: 0)) == nil)
    }

    @Test func restoringAnOldEntryDoesNot() {
        #expect(LanternEvent(from: state(4, gap: 2), to: state(5, gap: 2)) == nil)
    }

    @Test func welcomesYouBack() {
        #expect(LanternEvent(from: state(4, gap: 5), to: state(5, streak: 1, gap: 0)) == .welcomeBack)
    }

    @Test func growingTakesPriority() {
        #expect(LanternEvent(from: state(6, gap: 9), to: state(7, streak: 1, gap: 0)) == .grew(.lantern))
    }
}

struct LanternReminderTests {

    private func plan(_ lantern: LanternState, now: Date = date(2026, 12, 3, 9)) -> [ReminderScheduler.Reminder] {
        ReminderScheduler.plan(lantern: lantern, lanternName: "Lumi", name: "Sam",
                               hour: 20, minute: 30, now: now, calendar: calendar)
    }

    private func dayOffsets(_ reminders: [ReminderScheduler.Reminder], from now: Date = date(2026, 12, 3, 9)) -> [Int] {
        reminders.map { calendar.dateComponents([.day], from: calendar.startOfDay(for: now), to: calendar.startOfDay(for: $0.date)).day! }
    }

    @Test func nothingOnADayAlreadyWritten() {
        let reminders = plan(state(10, streak: 3, gap: 0))
        // Tomorrow is a day after the last entry (1), then 2, 3, quiet 4–6, last nudge at 7.
        #expect(dayOffsets(reminders) == [1, 2, 3, 7])
        #expect(reminders.first?.title == "Lumi is waiting for you")
        #expect(reminders.first?.body.contains("3-day") == true)
    }

    @Test func goesQuietAfterAFewMissedDays() {
        // Last wrote 3 days ago: today (3) and day 7 only, nothing after.
        #expect(dayOffsets(plan(state(10, gap: 3))) == [0, 4])
        // Away for weeks: silence until the app is opened again.
        #expect(plan(state(10, gap: 20)).isEmpty)
    }

    @Test func skipsTodayOnceTheTimeHasPassed() {
        let evening = date(2026, 12, 3, 21)
        #expect(dayOffsets(plan(state(0, gap: nil), now: evening), from: evening) == [1, 2, 6])
    }

    @Test func remindersAtTheChosenTime() {
        for reminder in plan(state(3, gap: 1)) {
            let parts = calendar.dateComponents([.hour, .minute], from: reminder.date)
            #expect(parts.hour == 20 && parts.minute == 30)
        }
    }

    @Test func lanternInTheReminderIsHowItWillLookThatDay() {
        let reminders = plan(state(10, streak: 4, gap: 0))
        #expect(reminders.map(\.lantern.mood) == [.waiting, .sleepy, .sleepy, .resting])
        #expect(reminders.allSatisfy { $0.lantern.stage == .lantern })
        #expect(reminders.dropFirst().allSatisfy { $0.lantern.streak == 0 })
    }
}

struct LanternWidgetSnapshotTests {

    @Test func snapshotFrom1_0StillDecodes() throws {
        // Saved by 1.0, before the lantern knew its total days.
        let old = WidgetSnapshot(name: "Sam", lanternName: "Lumi", recentDays: [date(2026, 12, 2), date(2026, 12, 1)],
                                 streakAtLastEntry: 2)
        var json = try JSONSerialization.jsonObject(with: JSONEncoder().encode(old)) as! [String: Any]
        json.removeValue(forKey: "totalDaysWritten")
        let decoded = try JSONDecoder().decode(WidgetSnapshot.self, from: JSONSerialization.data(withJSONObject: json))
        #expect(decoded.name == "Sam")
        // Falls back to the recent days it does know about.
        let lantern = decoded.lantern(at: date(2026, 12, 3), calendar: calendar)
        #expect(lantern == LanternState(daysWritten: 2, streak: 2, daysSinceLastEntry: 1))
    }

    @Test func widgetLanternDimsWhileTheAppIsClosed() {
        let snapshot = WidgetSnapshot(recentDays: [date(2026, 12, 1)], streakAtLastEntry: 1, totalDaysWritten: 9)
        #expect(snapshot.lantern(at: date(2026, 12, 1), calendar: calendar).mood == .glowing)
        #expect(snapshot.lantern(at: date(2026, 12, 4), calendar: calendar).mood == .sleepy)
        // Older than the two weeks the widget is told about: resting, never out.
        let away = WidgetSnapshot(recentDays: [], totalDaysWritten: 9).lantern(at: date(2026, 12, 30), calendar: calendar)
        #expect(away.mood == .resting && away.stage == .lantern)
        #expect(away.brightness == LanternState.minimumBrightness)
    }
}
