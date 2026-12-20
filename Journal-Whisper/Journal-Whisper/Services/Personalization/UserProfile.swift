//
//  UserProfile.swift
//  Journal-Whisper
//
//  What the writer told us about themselves during onboarding (and can change
//  any time in Personalize): what to call them and their lantern, why they're
//  journaling, which helpers they want, and when they like to write.
//  Kept in UserDefaults on this iPhone only.
//

import Foundation
import Observation

/// Optional helpers the writer can turn off. New helpers default to on.
nonisolated enum HelperFeature: String, CaseIterable, Codable, Identifiable, Sendable {
    case moodSuggestions
    case reflectionPrompts
    case weeklyLookBack
    case lantern
    case progress

    var id: String { rawValue }

    var title: String {
        switch self {
        case .moodSuggestions: String(localized: "Mood suggestions")
        case .reflectionPrompts: String(localized: "Reflection questions")
        case .weeklyLookBack: String(localized: "Weekly look back")
        case .lantern: String(localized: "Lantern companion")
        case .progress: String(localized: "Badges and progress")
        }
    }

    var detail: String {
        switch self {
        case .moodSuggestions: String(localized: "Suggests a mood for each entry. You can always change it.")
        case .reflectionPrompts: String(localized: "Offers a few questions when you want a nudge.")
        case .weeklyLookBack: String(localized: "A short, kind summary of each week in Insights.")
        case .lantern: String(localized: "A lantern that grows as you write. Skip a day and it just gets sleepy, it never goes out.")
        case .progress: String(localized: "Progress bars, badges and keepsakes in Insights. A break never takes one away.")
        }
    }

    var symbol: String {
        switch self {
        case .moodSuggestions: "face.smiling"
        case .reflectionPrompts: "lightbulb"
        case .weeklyLookBack: "calendar"
        case .lantern: "sparkles"
        case .progress: "rosette"
        }
    }
}

/// When the writer likes to write; sets the reminder's default time.
nonisolated enum WritingTime: String, CaseIterable, Codable, Identifiable, Sendable {
    case morning, afternoon, evening, night, anytime

    var id: String { rawValue }

    var title: String {
        switch self {
        case .morning: String(localized: "Morning")
        case .afternoon: String(localized: "Afternoon")
        case .evening: String(localized: "Evening")
        case .night: String(localized: "Before bed")
        case .anytime: String(localized: "Whenever")
        }
    }

    var symbol: String {
        switch self {
        case .morning: "sunrise"
        case .afternoon: "sun.max"
        case .evening: "sunset"
        case .night: "moon.stars"
        case .anytime: "clock"
        }
    }

    /// Suggested reminder time (hour, minute).
    var reminderTime: (hour: Int, minute: Int) {
        switch self {
        case .morning: (8, 0)
        case .afternoon: (13, 0)
        case .evening: (20, 0)
        case .night: (22, 0)
        case .anytime: (20, 0)
        }
    }
}

@Observable
final class UserProfile {
    var name: String { didSet { save() } }
    var lanternName: String { didSet { save() } }
    var goals: [JournalGoal] { didSet { save() } }
    var writingTime: WritingTime { didSet { save() } }
    var reminderEnabled: Bool { didSet { save() } }
    var reminderHour: Int { didSet { save() } }
    var reminderMinute: Int { didSet { save() } }
    private(set) var disabledFeatures: Set<HelperFeature> { didSet { save() } }

    static let defaultLanternName = "Lumi"

    @ObservationIgnored private let defaults: UserDefaults
    private static let key = "userProfile"

    private struct Stored: Codable {
        var name = ""
        var lanternName = UserProfile.defaultLanternName
        var goals: [JournalGoal] = []
        var writingTime: WritingTime = .evening
        var reminderEnabled = false
        var reminderHour = 20
        var reminderMinute = 0
        var disabledFeatures: [HelperFeature] = []

        init() {}

        // Tolerates missing keys so stored profiles survive new fields.
        init(from decoder: Decoder) throws {
            let c = try decoder.container(keyedBy: CodingKeys.self)
            let d = Stored()
            name = try c.decodeIfPresent(String.self, forKey: .name) ?? d.name
            lanternName = try c.decodeIfPresent(String.self, forKey: .lanternName) ?? d.lanternName
            goals = (try? c.decodeIfPresent([JournalGoal].self, forKey: .goals)) ?? d.goals
            writingTime = (try? c.decodeIfPresent(WritingTime.self, forKey: .writingTime)) ?? d.writingTime
            reminderEnabled = try c.decodeIfPresent(Bool.self, forKey: .reminderEnabled) ?? d.reminderEnabled
            reminderHour = try c.decodeIfPresent(Int.self, forKey: .reminderHour) ?? d.reminderHour
            reminderMinute = try c.decodeIfPresent(Int.self, forKey: .reminderMinute) ?? d.reminderMinute
            disabledFeatures = (try? c.decodeIfPresent([HelperFeature].self, forKey: .disabledFeatures)) ?? d.disabledFeatures
        }
    }

    @ObservationIgnored private var isLoading = true

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        let stored = defaults.data(forKey: Self.key)
            .flatMap { try? JSONDecoder().decode(Stored.self, from: $0) } ?? Stored()
        name = stored.name
        lanternName = stored.lanternName
        goals = stored.goals
        writingTime = stored.writingTime
        reminderEnabled = stored.reminderEnabled
        reminderHour = stored.reminderHour
        reminderMinute = stored.reminderMinute
        disabledFeatures = Set(stored.disabledFeatures)
        isLoading = false
    }

    func isOn(_ feature: HelperFeature) -> Bool { !disabledFeatures.contains(feature) }

    func set(_ feature: HelperFeature, on: Bool) {
        if on { disabledFeatures.remove(feature) } else { disabledFeatures.insert(feature) }
    }

    func toggle(_ goal: JournalGoal) {
        if let index = goals.firstIndex(of: goal) { goals.remove(at: index) } else { goals.append(goal) }
    }

    /// Picks a writing time and moves the reminder to suit it.
    func choose(_ time: WritingTime) {
        writingTime = time
        reminderHour = time.reminderTime.hour
        reminderMinute = time.reminderTime.minute
    }

    var trimmedName: String { name.trimmingCharacters(in: .whitespacesAndNewlines) }

    /// The lantern's name, or a fallback if it was cleared.
    var displayLanternName: String {
        let trimmed = lanternName.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.isEmpty ? Self.defaultLanternName : trimmed
    }

    var reminderDate: Date {
        get {
            Calendar.current.date(bySettingHour: reminderHour, minute: reminderMinute, second: 0, of: .now) ?? .now
        }
        set {
            let parts = Calendar.current.dateComponents([.hour, .minute], from: newValue)
            reminderHour = parts.hour ?? reminderHour
            reminderMinute = parts.minute ?? reminderMinute
        }
    }

    private func save() {
        guard !isLoading else { return }
        var stored = Stored()
        stored.name = name
        stored.lanternName = lanternName
        stored.goals = goals
        stored.writingTime = writingTime
        stored.reminderEnabled = reminderEnabled
        stored.reminderHour = reminderHour
        stored.reminderMinute = reminderMinute
        stored.disabledFeatures = HelperFeature.allCases.filter(disabledFeatures.contains)
        if let data = try? JSONEncoder().encode(stored) {
            defaults.set(data, forKey: Self.key)
        }
    }
}
