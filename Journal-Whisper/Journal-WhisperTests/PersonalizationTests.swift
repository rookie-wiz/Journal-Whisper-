//
//  PersonalizationTests.swift
//  Journal-WhisperTests
//
//  The profile, daily questions, templates, memories, deep links and the
//  widget snapshot (which must never carry anything written).
//

import Foundation
import Testing
@testable import Journal_Whisper

private func freshDefaults() -> UserDefaults {
    UserDefaults(suiteName: "test.\(UUID().uuidString)")!
}

private var calendar: Calendar {
    var c = Calendar(identifier: .gregorian)
    c.timeZone = TimeZone(identifier: "Asia/Kolkata")!
    c.firstWeekday = 2
    return c
}

private func date(_ y: Int, _ m: Int, _ d: Int, _ h: Int = 12) -> Date {
    calendar.date(from: DateComponents(year: y, month: m, day: d, hour: h))!
}

struct UserProfileTests {
    @Test @MainActor func defaultsHaveEveryHelperOn() {
        let profile = UserProfile(defaults: freshDefaults())
        #expect(HelperFeature.allCases.allSatisfy(profile.isOn))
        #expect(profile.displayLanternName == UserProfile.defaultLanternName)
        #expect(!profile.reminderEnabled)
    }

    @Test @MainActor func choicesPersist() {
        let defaults = freshDefaults()
        let profile = UserProfile(defaults: defaults)
        profile.name = "  Sam "
        profile.lanternName = "Ember"
        profile.toggle(.gratitude)
        profile.toggle(.clearMind)
        profile.toggle(.gratitude)
        profile.set(.moodSuggestions, on: false)
        profile.choose(.morning)

        let reloaded = UserProfile(defaults: defaults)
        #expect(reloaded.trimmedName == "Sam")
        #expect(reloaded.lanternName == "Ember")
        #expect(reloaded.goals == [.clearMind])
        #expect(!reloaded.isOn(.moodSuggestions))
        #expect(reloaded.isOn(.lantern))
        #expect(reloaded.writingTime == .morning)
        #expect(reloaded.reminderHour == 8 && reloaded.reminderMinute == 0)
    }

    @Test @MainActor func blankLanternNameFallsBack() {
        let profile = UserProfile(defaults: freshDefaults())
        profile.lanternName = "   "
        #expect(profile.displayLanternName == UserProfile.defaultLanternName)
    }

    @Test func reminderNeverMentionsTheJournal() {
        let message = ReminderScheduler.message(lanternName: "Lumi", name: "Sam")
        #expect(message.title.contains("Lumi"))
        #expect(message.body.contains("Sam"))
    }
}

struct DailyPromptTests {
    @Test func sameDaySamePrompt() {
        let morning = date(2026, 11, 20, 7), night = date(2026, 11, 20, 23)
        #expect(DailyPrompt.prompt(for: morning, goals: [.gratitude], calendar: calendar)
                == DailyPrompt.prompt(for: night, goals: [.gratitude], calendar: calendar))
    }

    @Test func promptsComeFromChosenGoals() {
        for offset in 0..<10 {
            let day = calendar.date(byAdding: .day, value: offset, to: date(2026, 11, 1))!
            let prompt = DailyPrompt.prompt(for: day, goals: [.clearMind], calendar: calendar)
            #expect(JournalGoal.clearMind.prompts.contains(prompt))
        }
    }

    @Test func noGoalsUsesGeneralPrompts() {
        #expect(DailyPrompt.pool(for: []) == JournalGoal.generalPrompts)
    }

    @Test func poolRotatesBetweenGoals() {
        let pool = DailyPrompt.pool(for: [.growth, .gratitude])
        #expect(pool[0] == JournalGoal.gratitude.prompts[0])
        #expect(pool[1] == JournalGoal.growth.prompts[0])
        #expect(Set(pool).count == pool.count)
    }

    /// Same rules as the offline prompt bank: short open questions.
    @Test func promptsAreShortQuestions() {
        let all = JournalGoal.allCases.flatMap(\.prompts) + JournalGoal.generalPrompts
        for prompt in all {
            #expect(prompt.hasSuffix("?"), "\(prompt)")
            #expect(prompt.split(separator: " ").count < 20, "\(prompt)")
        }
    }

    @Test func greetingFollowsTheClock() {
        #expect(Greeting.text(for: date(2026, 11, 20, 8), name: "Sam", calendar: calendar) == "Good morning, Sam")
        #expect(Greeting.text(for: date(2026, 11, 20, 19), name: "", calendar: calendar) == "Good evening")
        #expect(Greeting.text(for: date(2026, 11, 20, 23), name: "Sam", calendar: calendar) == "Hello, Sam")
    }
}

struct TemplateTests {
    @Test func goalsMoveTemplatesUp() {
        let ordered = EntryTemplate.ordered(for: [.clearMind], at: date(2026, 11, 20, 20), calendar: calendar)
        #expect(ordered.first == .eveningWindDown || ordered.first == .brainDump || ordered.first == .moodCheckIn)
        #expect(Set(ordered) == Set(EntryTemplate.allCases))
    }

    @Test func morningFavoursIntentions() {
        let ordered = EntryTemplate.ordered(for: [], at: date(2026, 11, 20, 7), calendar: calendar)
        #expect(ordered.first == .morningPages)
    }
}

struct DeepLinkTests {
    @Test func roundTrips() {
        for link in [DeepLink.newEntry(), .newEntry(prompt: "What went right today?"), .template("gratitude"), .insights] {
            #expect(DeepLink(url: link.url) == link)
        }
    }

    @Test func rejectsOtherSchemes() {
        #expect(DeepLink(url: URL(string: "https://example.com/new")!) == nil)
        #expect(DeepLink(url: URL(string: "journalwhisper://unknown")!) == nil)
    }

    @Test func capsPromptLength() {
        let long = String(repeating: "a", count: 500)
        guard case .newEntry(let prompt) = DeepLink(url: DeepLink.newEntry(prompt: long).url) else {
            Issue.record("not a new entry"); return
        }
        #expect(prompt?.count == 200)
    }
}

struct WidgetSnapshotTests {
    private func snapshot(days: [Date], streak: Int) -> WidgetSnapshot {
        WidgetSnapshot(name: "Sam", lanternName: "Lumi", recentDays: days.map(calendar.startOfDay(for:)), streakAtLastEntry: streak)
    }

    @Test func streakSurvivesUntilEndOfNextDay() {
        let s = snapshot(days: [date(2026, 11, 18), date(2026, 11, 19)], streak: 2)
        #expect(s.status(at: date(2026, 11, 19), calendar: calendar).wroteToday)
        #expect(s.status(at: date(2026, 11, 20), calendar: calendar).streak == 2)
        #expect(!s.status(at: date(2026, 11, 20), calendar: calendar).wroteToday)
        #expect(s.status(at: date(2026, 11, 21), calendar: calendar).streak == 0)
    }

    @Test func countsOnlyThisWeek() {
        // Monday 16 Nov 2026 starts the week (firstWeekday = 2).
        let s = snapshot(days: [date(2026, 11, 15), date(2026, 11, 16), date(2026, 11, 18)], streak: 1)
        let status = s.status(at: date(2026, 11, 19), calendar: calendar)
        #expect(status.daysThisWeek == 2)
        #expect(status.week == [true, false, true, false, false, false, false])
    }

    @Test func storeOnlyReportsChanges() {
        let defaults = freshDefaults()
        let s = snapshot(days: [date(2026, 11, 19)], streak: 1)
        #expect(WidgetStore.save(s, to: defaults))
        #expect(!WidgetStore.save(s, to: defaults))
        #expect(WidgetStore.load(from: defaults) == s)
    }

    @Test @MainActor func snapshotCarriesNothingWritten() throws {
        let profile = UserProfile(defaults: freshDefaults())
        profile.name = "Sam"
        let now = Date.now
        let secret = JournalEntry(createdAt: now.addingTimeInterval(-60), title: "Secret title", text: "Very private words")
        secret.setUserMood(.sad)
        let yesterday = JournalEntry(createdAt: Calendar.current.date(byAdding: .day, value: -1, to: now)!, text: "More")
        let snapshot = WidgetSync.snapshot(entries: [secret, yesterday], profile: profile, now: now)

        #expect(snapshot.streakAtLastEntry == 2)
        let json = String(decoding: try JSONEncoder().encode(snapshot), as: UTF8.self)
        for private_ in ["Secret", "private", "More", "sad"] {
            #expect(!json.contains(private_), "\(private_)")
        }
    }
}

struct MemoryTests {
    @Test @MainActor func prefersSameDayInAnEarlierYear() {
        let today = Date.now
        let cal = Calendar.current
        let lastYear = JournalEntry(createdAt: cal.date(byAdding: .year, value: -1, to: today)!, title: "A year back")
        let lastWeek = JournalEntry(createdAt: cal.date(byAdding: .weekOfYear, value: -1, to: today)!, title: "Last week")
        let todays = JournalEntry(createdAt: today, title: "Today")
        #expect([todays, lastWeek, lastYear].memory(on: today)?.entry.title == "A year back")
        #expect([todays, lastWeek].memory(on: today)?.entry.title == "Last week")
        #expect([todays].memory(on: today) == nil)
    }

    @Test @MainActor func skipsDeletedAndBlank() {
        let cal = Calendar.current
        let weekAgo = cal.date(byAdding: .weekOfYear, value: -1, to: .now)!
        let deleted = JournalEntry(createdAt: weekAgo, title: "Gone")
        deleted.deletedAt = .now
        let blank = JournalEntry(createdAt: weekAgo)
        #expect([deleted, blank].memory() == nil)
    }
}
