//
//  ReminderScheduler.swift
//  Journal-Whisper
//
//  One gentle, optional reminder a day, scheduled locally. Its wording never
//  includes anything from the journal, because notifications can appear on
//  the Lock Screen.
//
//  With the lantern on, each day's reminder says how the lantern is doing and
//  shows its face. They're planned a week ahead and re-planned whenever the
//  journal changes, so:
//  - nothing is sent on a day you've already written,
//  - after a few missed days it goes quiet instead of nagging,
//  - and after a week away it stops, until you next open the app.
//

import Foundation
import SwiftUI
import UserNotifications

enum ReminderScheduler {
    /// The plain daily reminder, used when the lantern is off.
    static let identifier = "daily-writing-reminder"
    /// One per day ahead when the lantern is on.
    static let lanternIdentifiers = (0...daysAhead).map { "lantern-reminder-\($0)" }
    static let daysAhead = 7

    struct Reminder: Equatable {
        let date: Date
        let title: String
        let body: String
        /// How the lantern will be that day, for its picture.
        let lantern: LanternState
    }

    /// Asks for permission to notify. Returns true if allowed.
    static func requestPermission() async -> Bool {
        let center = UNUserNotificationCenter.current()
        let settings = await center.notificationSettings()
        switch settings.authorizationStatus {
        case .authorized, .provisional, .ephemeral: return true
        case .denied: return false
        default: return (try? await center.requestAuthorization(options: [.alert, .sound])) ?? false
        }
    }

    /// Replaces the reminders to match the profile and journal (or removes them).
    /// - Parameter snapshot: the days written, as last shared with the widgets.
    static func apply(_ profile: UserProfile, snapshot: WidgetSnapshot = WidgetStore.load(), now: Date = .now) {
        #if DEBUG
        if ProcessInfo.processInfo.arguments.contains("-uiTesting") { return }
        #endif
        let center = UNUserNotificationCenter.current()
        center.removePendingNotificationRequests(withIdentifiers: [identifier] + lanternIdentifiers)
        guard profile.reminderEnabled else { return }

        guard profile.isOn(.lantern) else {
            let message = message(lanternName: profile.displayLanternName, name: profile.trimmedName)
            var time = DateComponents()
            time.hour = profile.reminderHour
            time.minute = profile.reminderMinute
            center.add(UNNotificationRequest(
                identifier: identifier,
                content: content(title: message.title, body: message.body),
                trigger: UNCalendarNotificationTrigger(dateMatching: time, repeats: true)
            ))
            return
        }

        let calendar = Calendar.current
        let reminders = plan(
            lantern: snapshot.lantern(at: now, calendar: calendar),
            lanternName: profile.displayLanternName,
            name: profile.trimmedName,
            hour: profile.reminderHour,
            minute: profile.reminderMinute,
            now: now,
            calendar: calendar
        )
        for (index, reminder) in reminders.enumerated() {
            let content = content(title: reminder.title, body: reminder.body)
            if let picture = picture(of: reminder.lantern) {
                content.attachments = [picture]
            }
            let parts = calendar.dateComponents([.year, .month, .day, .hour, .minute], from: reminder.date)
            center.add(UNNotificationRequest(
                identifier: lanternIdentifiers[index],
                content: content,
                trigger: UNCalendarNotificationTrigger(dateMatching: parts, repeats: false)
            ))
        }
    }

    /// The reminders for the days ahead, assuming nothing more is written.
    static func plan(
        lantern: LanternState,
        lanternName: String,
        name: String,
        hour: Int,
        minute: Int,
        now: Date,
        calendar: Calendar = .current
    ) -> [Reminder] {
        let today = calendar.startOfDay(for: now)
        return (0...daysAhead).compactMap { offset in
            guard let day = calendar.date(byAdding: .day, value: offset, to: today),
                  let date = calendar.date(bySettingHour: hour, minute: minute, second: 0, of: day),
                  date > now
            else { return nil }
            let gap = lantern.daysSinceLastEntry.map { $0 + offset }
            let then = LanternState(
                daysWritten: lantern.daysWritten,
                streak: (gap ?? 0) <= 1 ? lantern.streak : 0,
                daysSinceLastEntry: gap
            )
            guard let words = lanternMessage(daysSinceLastEntry: gap, dayOffset: offset, streak: then.streak,
                                             lanternName: lanternName, name: name)
            else { return nil }
            return Reminder(date: date, title: words.title, body: words.body, lantern: then)
        }
    }

    // MARK: - Words (rewrite these in your own voice)

    /// The plain reminder, and the one before anything has been written.
    static func message(lanternName: String, name: String) -> (title: String, body: String) {
        let title = String(localized: "\(lanternName) saved you a page")
        let body = name.isEmpty
            ? String(localized: "A few lines is plenty. Your journal is here when you are.")
            : String(localized: "A few lines is plenty, \(name). Your journal is here when you are.")
        return (title, body)
    }

    /// What the lantern says on a day `daysSinceLastEntry` days after the last
    /// entry, or nil to stay quiet that day.
    static func lanternMessage(
        daysSinceLastEntry gap: Int?,
        dayOffset: Int,
        streak: Int,
        lanternName: String,
        name: String
    ) -> (title: String, body: String)? {
        switch gap {
        case nil:
            // Nothing written yet: a few gentle nudges in the first week, then quiet.
            return [0, 1, 2, 6].contains(dayOffset) ? message(lanternName: lanternName, name: name) : nil
        case 0?:
            return nil   // Already wrote today.
        case 1?:
            return streak > 1
                ? (String(localized: "\(lanternName) is waiting for you"),
                   String(localized: "Your \(streak)-day glow is still going. A few lines keeps it lit."))
                : message(lanternName: lanternName, name: name)
        case 2?:
            return (String(localized: "\(lanternName) is getting a little sleepy"),
                    String(localized: "Write a line or two and watch it light up again."))
        case 3?:
            return (String(localized: "\(lanternName) is dozing"),
                    String(localized: "Still a small flame here, whenever you're ready."))
        case 7?:
            return (String(localized: "\(lanternName) kept a tiny flame for you"),
                    String(localized: "No pressure. It'll light right up when you're back."))
        default:
            return nil   // Quiet days: no nagging.
        }
    }

    // MARK: - Helpers

    private static func content(title: String, body: String) -> UNMutableNotificationContent {
        let content = UNMutableNotificationContent()
        content.title = title
        content.body = body
        content.sound = .default
        return content
    }

    /// Rendered pictures, so re-planning on every unlock doesn't redraw them.
    private static var pictures: [String: Data] = [:]

    /// The lantern's face as a small picture for the notification.
    private static func picture(of lantern: LanternState) -> UNNotificationAttachment? {
        let key = "\(ThemeStore.shared.theme.rawValue)-\(lantern.stage.rawValue)-\(lantern.mood.rawValue)-\(Int(lantern.brightness * 100))"
        if pictures[key] == nil {
            let renderer = ImageRenderer(content:
                LanternView(state: lantern, size: 180)
                    .padding(10)
                    .background(Theme.background)
            )
            renderer.scale = 3
            pictures[key] = renderer.uiImage?.pngData()
        }
        guard let data = pictures[key] else { return nil }
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("lantern-\(UUID().uuidString).png")
        do {
            try data.write(to: url)
            // The system moves the file into its own store.
            return try UNNotificationAttachment(identifier: "lantern", url: url)
        } catch {
            try? FileManager.default.removeItem(at: url)
            return nil
        }
    }
}
