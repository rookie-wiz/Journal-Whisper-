//
//  SettingsView.swift
//  Journal-Whisper
//
//  Everything that isn't writing: how the app looks, your preferences,
//  Recently Deleted, support and privacy.
//

import SwiftUI
import WidgetKit

struct SettingsView: View {
    let profile: UserProfile

    var body: some View {
        List {
            Group {
                Section {
                    ThemePicker(profile: profile)
                } header: {
                    Text("Theme")
                } footer: {
                    Text("Changes the whole app and your widgets.")
                }

                Section {
                    AppIconPicker()
                } header: {
                    Text("App icon")
                }

                Section {
                    link("Personalize", symbol: "wand.and.stars", to: .personalize)
                } header: {
                    Text("You")
                } footer: {
                    Text("Names, helpers, reminders and what you're here for.")
                }

                Section {
                    link("Recently Deleted", symbol: "trash", to: .recycleBin)
                } header: {
                    Text("Journal")
                }

                Section {
                    link("Get Support", symbol: "heart", to: .support)
                    link("About & Privacy", symbol: "info.circle", to: .about)
                } header: {
                    Text("Safety and privacy")
                }
            }
            .listRowBackground(Theme.surface)
        }
        .themedList()
        .navigationTitle("Settings")
        .navigationBarTitleDisplayMode(.inline)
    }

    private func link(_ title: LocalizedStringKey, symbol: String, to route: JournalListView.Route) -> some View {
        NavigationLink(value: route) {
            Label(title, systemImage: symbol)
        }
    }
}

extension View {
    /// The theme's page colour and lettering behind a list or form.
    func themedList() -> some View {
        scrollContentBackground(.hidden)
            .background(Theme.background.ignoresSafeArea())
            .foregroundStyle(Theme.ink)
            .fontDesign(.rounded)
    }
}

private struct ThemePicker: View {
    let profile: UserProfile

    private let columns = Array(repeating: GridItem(.flexible(), spacing: 12), count: 2)

    var body: some View {
        LazyVGrid(columns: columns, spacing: 12) {
            ForEach(AppTheme.allCases) { theme in
                let isSelected = ThemeStore.shared.theme == theme
                Button {
                    withAnimation(.easeInOut(duration: 0.3)) { ThemeStore.shared.select(theme) }
                    WidgetCenter.shared.reloadAllTimelines()
                    // Reminder pictures use the theme's colours.
                    ReminderScheduler.apply(profile)
                } label: {
                    ThemeSwatch(theme: theme, isSelected: isSelected)
                }
                .buttonStyle(.plain)
                .accessibilityLabel(theme.title)
                .accessibilityAddTraits(isSelected ? .isSelected : [])
                .accessibilityIdentifier("theme-\(theme.rawValue)")
            }
        }
        .padding(.vertical, 6)
        .sensoryFeedback(.selection, trigger: ThemeStore.shared.theme)
    }
}

/// A tiny page drawn in the theme's own colours.
private struct ThemeSwatch: View {
    let theme: AppTheme
    let isSelected: Bool

    var body: some View {
        let palette = theme.palette
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 6) {
                Circle().fill(palette.accent).frame(width: 18, height: 18)
                Capsule().fill(palette.accentSoft).frame(height: 10)
            }
            RoundedRectangle(cornerRadius: 6)
                .fill(palette.surface)
                .overlay(RoundedRectangle(cornerRadius: 6).strokeBorder(palette.border, lineWidth: 1.5))
                .frame(height: 22)
            HStack {
                Text(theme.title)
                    .font(.system(.subheadline, design: .rounded, weight: .heavy))
                    .foregroundStyle(palette.ink)
                Spacer(minLength: 0)
                if isSelected {
                    Image(systemName: "checkmark.circle.fill").foregroundStyle(palette.accent)
                }
            }
        }
        .padding(12)
        .background(palette.background, in: .rect(cornerRadius: 14))
        .overlay(RoundedRectangle(cornerRadius: 14)
            .strokeBorder(isSelected ? palette.accent : palette.border, lineWidth: isSelected ? 3 : 2))
        .contentShape(.rect)
    }
}

private struct AppIconPicker: View {
    @State private var current = UIApplication.shared.alternateIconName
    @State private var failed = false

    var body: some View {
        HStack(spacing: 12) {
            ForEach(AppTheme.allCases) { theme in
                let isSelected = current == theme.iconName
                Button {
                    choose(theme)
                } label: {
                    VStack(spacing: 6) {
                        LanternView(brightness: 0.3, showsFace: false, size: 52, book: theme.palette.buttonFill)
                            .frame(width: 64, height: 64)
                            // The same page colours as the icons themselves.
                            .background(theme == .cozy ? Color(hex: 0xFDE3C4) : Color(uiColor: UIColor(theme.palette.accentSoft)
                                .resolvedColor(with: UITraitCollection(userInterfaceStyle: .light))), in: .rect(cornerRadius: 14))
                            .overlay(RoundedRectangle(cornerRadius: 14)
                                .strokeBorder(isSelected ? Theme.accent : Theme.border, lineWidth: isSelected ? 3 : 2))
                        Text(theme.title)
                            .font(.system(.caption, design: .rounded, weight: .heavy))
                            .lineLimit(1)
                            .minimumScaleFactor(0.8)
                    }
                    .frame(maxWidth: .infinity)
                }
                .buttonStyle(.plain)
                .accessibilityLabel(String(localized: "\(theme.title) icon"))
                .accessibilityAddTraits(isSelected ? .isSelected : [])
                .accessibilityIdentifier("icon-\(theme.rawValue)")
            }
        }
        .padding(.vertical, 6)
        .alert("Couldn't change the icon", isPresented: $failed) {
            Button("OK", role: .cancel) {}
        } message: {
            Text("Please try again in a moment.")
        }
    }

    private func choose(_ theme: AppTheme) {
        guard theme.iconName != current else { return }
        Task {
            do {
                try await UIApplication.shared.setAlternateIconName(theme.iconName)
                current = theme.iconName
            } catch {
                failed = true
            }
        }
    }
}

#Preview {
    NavigationStack { SettingsView(profile: UserProfile(defaults: UserDefaults(suiteName: "preview")!)) }
}
