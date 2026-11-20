//
//  OnboardingView.swift
//  Journal-Whisper
//
//  Shown once on first launch, and personal from the start: privacy first,
//  then names, what the writer wants from journaling, which helpers they'd
//  like, and when they like to write. Every step can be skipped, and every
//  choice can be changed later in Personalize. Finishing hands over to the
//  lock screen, which asks for Face ID straight away.
//

import SwiftUI

enum Onboarding {
    static let completedKey = "hasCompletedOnboarding"

    /// Shown until completed once. UI tests skip it unless they pass
    /// -showOnboarding, which shows it every launch regardless of the stored flag.
    static func shouldShow(
        completedBefore: Bool,
        finishedThisLaunch: Bool,
        arguments: [String] = ProcessInfo.processInfo.arguments
    ) -> Bool {
        if finishedThisLaunch { return false }
        #if DEBUG
        if arguments.contains("-showOnboarding") { return true }
        if arguments.contains("-uiTesting") { return false }
        #endif
        return !completedBefore
    }

    enum Step: Int, CaseIterable {
        case privacy, names, goals, helpers, rhythm, lantern
    }
}

struct OnboardingView: View {
    let onFinish: () -> Void
    @Environment(UserProfile.self) private var profile
    @State private var step: Onboarding.Step = .privacy
    @FocusState private var nameFocused: Bool

    private var steps: [Onboarding.Step] { Onboarding.Step.allCases }
    private var isLast: Bool { step == steps.last }

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                if step != .privacy {
                    Button("Back", systemImage: "chevron.left") { move(by: -1) }
                        .labelStyle(.iconOnly)
                        .font(.system(.body, design: .rounded, weight: .bold))
                        .foregroundStyle(Theme.inkSecondary)
                        .frame(minWidth: 44, minHeight: 44)
                        .accessibilityIdentifier("onboardingBack")
                }
                Spacer()
                Button("Skip", action: finish)
                    .font(.system(.body, design: .rounded, weight: .bold))
                    .foregroundStyle(Theme.inkSecondary)
                    .frame(minHeight: 44)
                    .opacity(isLast ? 0 : 1)
                    .accessibilityHidden(isLast)
                    .accessibilityIdentifier("onboardingSkip")
            }
            .padding(.horizontal, 24)

            TabView(selection: $step) {
                PrivacyPage().tag(Onboarding.Step.privacy)
                NamesPage(profile: profile, focused: $nameFocused).tag(Onboarding.Step.names)
                GoalsPage(profile: profile).tag(Onboarding.Step.goals)
                HelpersPage(profile: profile).tag(Onboarding.Step.helpers)
                RhythmPage(profile: profile).tag(Onboarding.Step.rhythm)
                LanternPage(profile: profile).tag(Onboarding.Step.lantern)
            }
            .tabViewStyle(.page(indexDisplayMode: .never))

            VStack(spacing: 24) {
                HStack(spacing: 8) {
                    ForEach(steps, id: \.self) { item in
                        Capsule()
                            .fill(item == step ? Theme.accent : Theme.border)
                            .frame(width: item == step ? 22 : 10, height: 10)
                    }
                }
                .animation(.spring(duration: 0.3), value: step)
                .accessibilityElement(children: .ignore)
                .accessibilityLabel("Page \(step.rawValue + 1) of \(steps.count)")

                Button(isLast ? "Let's go" : "Next") {
                    if isLast { finish() } else { move(by: 1) }
                }
                .buttonStyle(.chunky)
                .accessibilityIdentifier("onboardingNext")
            }
            .padding(.horizontal, 28)
            .padding(.bottom, 32)
        }
        .background(Theme.background.ignoresSafeArea())
        .foregroundStyle(Theme.ink)
        .fontDesign(.rounded)
        .onChange(of: step) { nameFocused = false }
        // A container, so its identifier doesn't overwrite the buttons' identifiers.
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("onboarding")
    }

    private func move(by offset: Int) {
        guard let next = Onboarding.Step(rawValue: step.rawValue + offset) else { return }
        withAnimation { step = next }
    }

    private func finish() {
        nameFocused = false
        ReminderScheduler.apply(profile)
        onFinish()
    }
}

// MARK: - Layout pieces

private struct PageLayout<Art: View, Detail: View>: View {
    let title: String
    let message: String
    @ViewBuilder let art: Art
    @ViewBuilder let detail: Detail

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 24) {
                art
                VStack(alignment: .leading, spacing: 10) {
                    Text(title)
                        .font(.system(size: 32, weight: .black, design: .rounded))
                        .fixedSize(horizontal: false, vertical: true)
                        .accessibilityAddTraits(.isHeader)
                    Text(message)
                        .font(.system(.body, design: .rounded))
                        .foregroundStyle(Theme.inkSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                detail
            }
            .padding(.horizontal, 28)
            .padding(.vertical, 16)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .scrollBounceBehavior(.basedOnSize)
        .scrollDismissesKeyboard(.interactively)
    }
}

/// The lantern saying something, in a speech bubble.
private struct SpeechBubble: View {
    let text: String

    var body: some View {
        let shape = UnevenRoundedRectangle(topLeadingRadius: 18, bottomLeadingRadius: 4,
                                           bottomTrailingRadius: 18, topTrailingRadius: 18)
        Text(text)
            .font(.system(.subheadline, design: .rounded, weight: .bold))
            .padding(12)
            .background(Theme.surface, in: shape)
            .overlay(shape.strokeBorder(Theme.border, lineWidth: 2))
            .fixedSize(horizontal: false, vertical: true)
    }
}

private struct Tile: View {
    let symbol: String
    let text: String

    var body: some View {
        VStack(spacing: 8) {
            Image(systemName: symbol)
                .font(.title2.weight(.semibold))
                .foregroundStyle(Theme.accent)
                .accessibilityHidden(true)
            Text(text)
                .font(.system(.footnote, design: .rounded, weight: .heavy))
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity, minHeight: 92)
        .padding(.horizontal, 6)
        .background(Theme.surface, in: .rect(cornerRadius: 16))
        .overlay(RoundedRectangle(cornerRadius: 16).strokeBorder(Theme.border, lineWidth: 2))
        .accessibilityElement(children: .combine)
    }
}

/// A tappable card that shows whether it's chosen.
private struct ChoiceCard: View {
    let symbol: String
    let title: String
    var detail: String? = nil
    let selected: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 12) {
                Image(systemName: symbol)
                    .font(.title3.weight(.semibold))
                    .foregroundStyle(selected ? .white : Theme.accent)
                    .frame(width: 40, height: 40)
                    .background(selected ? Theme.buttonFill : Theme.accentSoft, in: .rect(cornerRadius: 12))
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 2) {
                    Text(title).font(.system(.callout, design: .rounded, weight: .bold))
                    if let detail {
                        Text(detail)
                            .font(.system(.caption, design: .rounded))
                            .foregroundStyle(Theme.inkSecondary)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
                .multilineTextAlignment(.leading)
                Spacer(minLength: 0)
                Image(systemName: selected ? "checkmark.circle.fill" : "circle")
                    .font(.title3)
                    .foregroundStyle(selected ? Theme.accent : Theme.border)
                    .accessibilityHidden(true)
            }
            .padding(12)
            .background(Theme.surface, in: .rect(cornerRadius: 16))
            .overlay(RoundedRectangle(cornerRadius: 16)
                .strokeBorder(selected ? Theme.accent : Theme.border, lineWidth: selected ? 3 : 2))
            .contentShape(.rect(cornerRadius: 16))
        }
        .buttonStyle(.plain)
        .foregroundStyle(Theme.ink)
        .sensoryFeedback(.selection, trigger: selected)
        .accessibilityAddTraits(selected ? .isSelected : [])
    }
}

private struct FieldStyle: ViewModifier {
    func body(content: Content) -> some View {
        content
            .font(.system(.title3, design: .rounded, weight: .bold))
            .padding(14)
            .background(Theme.surface, in: .rect(cornerRadius: 16))
            .overlay(RoundedRectangle(cornerRadius: 16).strokeBorder(Theme.border, lineWidth: 2))
    }
}

// MARK: - Pages

private struct PrivacyPage: View {
    var body: some View {
        PageLayout(
            title: String(localized: "Your pages stay with you"),
            message: String(localized: "Everything you write stays on this iPhone. No accounts, no servers, no ads.")
        ) {
            HStack(alignment: .bottom, spacing: 12) {
                LanternView(brightness: 0.5, size: 120)
                SpeechBubble(text: String(localized: "Hi! I'll keep your pages safe and private."))
                    .padding(.bottom, 44)
            }
        } detail: {
            HStack(spacing: 10) {
                Tile(symbol: "person.crop.circle.badge.xmark", text: String(localized: "No account"))
                Tile(symbol: "iphone", text: String(localized: "Stays on this iPhone"))
                Tile(symbol: "faceid", text: String(localized: "Face ID lock"))
            }
        }
    }
}

private struct NamesPage: View {
    @Bindable var profile: UserProfile
    var focused: FocusState<Bool>.Binding

    private var hello: String {
        profile.trimmedName.isEmpty
            ? String(localized: "What should I call you?")
            : String(localized: "Lovely to meet you, \(profile.trimmedName)!")
    }

    var body: some View {
        PageLayout(
            title: String(localized: "Let's get to know each other"),
            message: String(localized: "Your name is only used for greetings. It stays on this iPhone, and you can leave it blank.")
        ) {
            HStack(alignment: .bottom, spacing: 12) {
                LanternView(brightness: 0.6, size: 110)
                SpeechBubble(text: hello)
                    .padding(.bottom, 40)
                    .animation(.default, value: hello)
            }
        } detail: {
            VStack(alignment: .leading, spacing: 8) {
                Text("Your name")
                    .font(.system(.footnote, design: .rounded, weight: .heavy))
                    .foregroundStyle(Theme.inkSecondary)
                TextField("Optional", text: $profile.name)
                    .textContentType(.givenName)
                    .submitLabel(.next)
                    .focused(focused)
                    .modifier(FieldStyle())
                    .accessibilityLabel("Your name")
                    .accessibilityIdentifier("onboardingName")
            }
            VStack(alignment: .leading, spacing: 8) {
                Text("Name your lantern")
                    .font(.system(.footnote, design: .rounded, weight: .heavy))
                    .foregroundStyle(Theme.inkSecondary)
                TextField(UserProfile.defaultLanternName, text: $profile.lanternName)
                    .submitLabel(.done)
                    .modifier(FieldStyle())
                    .accessibilityLabel("Lantern's name")
                    .accessibilityIdentifier("onboardingLanternName")
                HStack(spacing: 8) {
                    ForEach(["Lumi", "Ember", "Pip", "Glow"], id: \.self) { suggestion in
                        Button(suggestion) { profile.lanternName = suggestion }
                            .font(.system(.footnote, design: .rounded, weight: .bold))
                            .padding(.horizontal, 12)
                            .padding(.vertical, 6)
                            .background(profile.lanternName == suggestion ? Theme.accentSoft : Theme.surface, in: .capsule)
                            .overlay(Capsule().strokeBorder(Theme.border, lineWidth: 2))
                            .buttonStyle(.plain)
                    }
                }
            }
        }
    }
}

private struct GoalsPage: View {
    let profile: UserProfile

    var body: some View {
        PageLayout(
            title: String(localized: "What brings you here?"),
            message: String(localized: "Pick as many as you like. I'll shape your daily questions and templates around them.")
        ) {
            EmptyView()
        } detail: {
            VStack(spacing: 10) {
                ForEach(JournalGoal.allCases) { goal in
                    ChoiceCard(symbol: goal.symbol, title: goal.title,
                               selected: profile.goals.contains(goal)) {
                        withAnimation(.snappy) { profile.toggle(goal) }
                    }
                    .accessibilityIdentifier("goal-\(goal.rawValue)")
                }
            }
        }
    }
}

private struct HelpersPage: View {
    let profile: UserProfile

    var body: some View {
        PageLayout(
            title: String(localized: "A gentle helper, on your iPhone"),
            message: String(localized: "Choose what you'd like help with. Apple Intelligence on this iPhone does the work and never goes online.")
        ) {
            EmptyView()
        } detail: {
            VStack(spacing: 10) {
                ForEach(HelperFeature.allCases) { feature in
                    ChoiceCard(symbol: feature.symbol, title: feature.title, detail: feature.detail,
                               selected: profile.isOn(feature)) {
                        withAnimation(.snappy) { profile.set(feature, on: !profile.isOn(feature)) }
                    }
                    .accessibilityIdentifier("helper-\(feature.rawValue)")
                }
            }
            Text("No Apple Intelligence? Everything still works with built-in offline features.")
                .font(.system(.footnote, design: .rounded))
                .foregroundStyle(Theme.inkSecondary)
                .fixedSize(horizontal: false, vertical: true)
        }
    }
}

private struct RhythmPage: View {
    @Bindable var profile: UserProfile
    @State private var denied = false

    var body: some View {
        PageLayout(
            title: String(localized: "When do you like to write?"),
            message: String(localized: "There's no wrong answer, and no pressure. A reminder is optional.")
        ) {
            EmptyView()
        } detail: {
            LazyVGrid(columns: [GridItem(.flexible(), spacing: 10), GridItem(.flexible(), spacing: 10)], spacing: 10) {
                ForEach(WritingTime.allCases) { time in
                    let selected = profile.writingTime == time
                    Button {
                        withAnimation(.snappy) { profile.choose(time) }
                    } label: {
                        VStack(spacing: 6) {
                            Image(systemName: time.symbol)
                                .font(.title2.weight(.semibold))
                                .foregroundStyle(selected ? .white : Theme.accent)
                            Text(time.title)
                                .font(.system(.footnote, design: .rounded, weight: .heavy))
                                .foregroundStyle(selected ? .white : Theme.ink)
                        }
                        .frame(maxWidth: .infinity, minHeight: 76)
                        .background(selected ? Theme.buttonFill : Theme.surface, in: .rect(cornerRadius: 16))
                        .overlay(RoundedRectangle(cornerRadius: 16).strokeBorder(selected ? Theme.accentEdge : Theme.border, lineWidth: 2))
                    }
                    .buttonStyle(.plain)
                    .sensoryFeedback(.selection, trigger: selected)
                    .accessibilityAddTraits(selected ? .isSelected : [])
                    .accessibilityIdentifier("time-\(time.rawValue)")
                }
            }

            VStack(alignment: .leading, spacing: 10) {
                Toggle(isOn: Binding(get: { profile.reminderEnabled }, set: setReminder)) {
                    Label("Remind me gently", systemImage: "bell")
                        .font(.system(.callout, design: .rounded, weight: .bold))
                }
                .tint(Theme.accent)
                .accessibilityIdentifier("onboardingReminder")
                if profile.reminderEnabled {
                    DatePicker("Every day at", selection: $profile.reminderDate, displayedComponents: .hourAndMinute)
                        .font(.system(.callout, design: .rounded))
                }
                Text(denied
                     ? "Notifications are off for Journal Whisper. You can turn them on later in Settings."
                     : "Reminders never show anything you've written.")
                    .font(.system(.footnote, design: .rounded))
                    .foregroundStyle(Theme.inkSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .padding(14)
            .background(Theme.surface, in: .rect(cornerRadius: 16))
            .overlay(RoundedRectangle(cornerRadius: 16).strokeBorder(Theme.border, lineWidth: 2))
        }
    }

    private func setReminder(_ on: Bool) {
        guard on else { profile.reminderEnabled = false; return }
        Task {
            let allowed = await ReminderScheduler.requestPermission()
            denied = !allowed
            withAnimation { profile.reminderEnabled = allowed }
        }
    }
}

private struct LanternPage: View {
    let profile: UserProfile

    private var bubble: String {
        profile.trimmedName.isEmpty
            ? String(localized: "I'm \(profile.displayLanternName). Let's write!")
            : String(localized: "I'm \(profile.displayLanternName). Ready when you are, \(profile.trimmedName)!")
    }

    var body: some View {
        PageLayout(
            title: String(localized: "Your lantern grows with you"),
            message: profile.isOn(.lantern)
                ? String(localized: "Each day you write, your lantern glows a little brighter. Along the way you'll collect small badges, and they're yours to keep. Missed a day? Nothing is lost.")
                : String(localized: "You've turned the lantern and badges off, so your journal stays quiet and simple. You can switch them on any time in Personalize.")
        ) {
            VStack(alignment: .leading, spacing: 8) {
                SpeechBubble(text: bubble)
                HStack(alignment: .bottom, spacing: 4) {
                    LanternView(brightness: 0.1, showsFace: false, size: 84)
                    LanternView(brightness: 0.5, showsFace: false, size: 104)
                    LanternView(brightness: 1, size: 128)
                }
                .frame(maxWidth: .infinity)
            }
        } detail: {
            if profile.isOn(.lantern) {
                HStack(spacing: 10) {
                    ForEach([Milestone.firstEntry, .threeDays, .sevenDays]) { milestone in
                        BadgeView(milestone: milestone, earned: true, compact: true)
                    }
                }
            }
            Text("You can add widgets to your Home Screen and Lock Screen for today's question and your lantern. They never show what you write.")
                .font(.system(.footnote, design: .rounded))
                .foregroundStyle(Theme.inkSecondary)
                .fixedSize(horizontal: false, vertical: true)
        }
    }
}

#Preview {
    OnboardingView(onFinish: {})
        .environment(UserProfile(defaults: UserDefaults(suiteName: "preview")!))
}
