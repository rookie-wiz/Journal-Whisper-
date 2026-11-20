//
//  PersonalizeView.swift
//  Journal-Whisper
//
//  Everything chosen during onboarding, changeable any time.
//

import SwiftUI

struct PersonalizeView: View {
    @Bindable var profile: UserProfile
    @State private var reminderDenied = false

    var body: some View {
        Form {
            Section {
                TextField("Your name", text: $profile.name)
                    .textContentType(.givenName)
                    .accessibilityIdentifier("profileName")
                TextField("Lantern's name", text: $profile.lanternName)
                    .accessibilityIdentifier("lanternName")
            } header: {
                Text("Names")
            } footer: {
                Text("Used for greetings in the app and widgets. Leave your name blank if you'd rather not.")
            }

            Section {
                ForEach(JournalGoal.allCases) { goal in
                    Button {
                        profile.toggle(goal)
                    } label: {
                        HStack {
                            Label(goal.title, systemImage: goal.symbol)
                                .foregroundStyle(Theme.ink)
                            Spacer()
                            if profile.goals.contains(goal) {
                                Image(systemName: "checkmark")
                                    .fontWeight(.bold)
                                    .foregroundStyle(Theme.accent)
                            }
                        }
                    }
                    .accessibilityAddTraits(profile.goals.contains(goal) ? .isSelected : [])
                }
            } header: {
                Text("What you're here for")
            } footer: {
                Text("Shapes today's question and which templates come first.")
            }

            Section {
                ForEach(HelperFeature.allCases) { feature in
                    Toggle(isOn: Binding(
                        get: { profile.isOn(feature) },
                        set: { profile.set(feature, on: $0) }
                    )) {
                        Label {
                            VStack(alignment: .leading, spacing: 2) {
                                Text(feature.title)
                                Text(feature.detail).font(.caption).foregroundStyle(.secondary)
                            }
                        } icon: {
                            Image(systemName: feature.symbol)
                        }
                    }
                    .accessibilityIdentifier("feature-\(feature.rawValue)")
                }
            } header: {
                Text("Helpers")
            }

            Section {
                Picker("I like to write", selection: Binding(
                    get: { profile.writingTime },
                    set: { profile.choose($0) }
                )) {
                    ForEach(WritingTime.allCases) { Label($0.title, systemImage: $0.symbol).tag($0) }
                }
                Toggle("Daily reminder", isOn: Binding(
                    get: { profile.reminderEnabled },
                    set: { on in setReminder(on) }
                ))
                .accessibilityIdentifier("reminderToggle")
                if profile.reminderEnabled {
                    DatePicker("Time", selection: $profile.reminderDate, displayedComponents: .hourAndMinute)
                }
            } header: {
                Text("Your rhythm")
            } footer: {
                Text(reminderDenied
                     ? "Notifications are off for Journal Whisper. You can turn them on in Settings."
                     : "Reminders never show anything you've written.")
            }
        }
        .scrollContentBackground(.hidden)
        .background(Theme.background.ignoresSafeArea())
        .fontDesign(.rounded)
        .navigationTitle("Personalize")
        .navigationBarTitleDisplayMode(.inline)
        .onChange(of: profile.reminderEnabled) { ReminderScheduler.apply(profile) }
        .onChange(of: profile.reminderHour) { ReminderScheduler.apply(profile) }
        .onChange(of: profile.reminderMinute) { ReminderScheduler.apply(profile) }
        .onChange(of: profile.name) { ReminderScheduler.apply(profile) }
        .onChange(of: profile.lanternName) { ReminderScheduler.apply(profile) }
    }

    private func setReminder(_ on: Bool) {
        guard on else { profile.reminderEnabled = false; return }
        Task {
            let allowed = await ReminderScheduler.requestPermission()
            reminderDenied = !allowed
            profile.reminderEnabled = allowed
        }
    }
}

#Preview {
    NavigationStack { PersonalizeView(profile: UserProfile(defaults: UserDefaults(suiteName: "preview")!)) }
}
