//
//  ReminderScheduler.swift
//  Journal-Whisper
//
//  One gentle, optional daily reminder, scheduled locally. Its wording never
//  includes anything from the journal, because notifications can appear on
//  the Lock Screen.
//

import Foundation
import UserNotifications

enum ReminderScheduler {
    static let identifier = "daily-writing-reminder"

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

    /// Replaces the reminder to match the profile (or removes it).
    static func apply(_ profile: UserProfile) {
        #if DEBUG
        if ProcessInfo.processInfo.arguments.contains("-uiTesting") { return }
        #endif
        let center = UNUserNotificationCenter.current()
        center.removePendingNotificationRequests(withIdentifiers: [identifier])
        guard profile.reminderEnabled else { return }

        let message = message(lanternName: profile.displayLanternName, name: profile.trimmedName)
        let content = UNMutableNotificationContent()
        content.title = message.title
        content.body = message.body
        content.sound = .default

        var time = DateComponents()
        time.hour = profile.reminderHour
        time.minute = profile.reminderMinute
        let request = UNNotificationRequest(
            identifier: identifier,
            content: content,
            trigger: UNCalendarNotificationTrigger(dateMatching: time, repeats: true)
        )
        center.add(request)
    }

    static func message(lanternName: String, name: String) -> (title: String, body: String) {
        let title = String(localized: "\(lanternName) saved you a page")
        let body = name.isEmpty
            ? String(localized: "A few lines is plenty. Your journal is here when you are.")
            : String(localized: "A few lines is plenty, \(name). Your journal is here when you are.")
        return (title, body)
    }
}
