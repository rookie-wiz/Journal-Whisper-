//
//  JourneyCards.swift
//  Journal-Whisper
//
//  The playful part of Insights: progress bars, the badge shelf and the
//  keepsakes the lantern has found. Anything not earned is shown as "not yet",
//  never as missing.
//

import SwiftUI

/// The same rounded card the rest of Insights uses.
private struct JourneyCard<Content: View>: View {
    let title: String
    var count: String?
    @ViewBuilder let content: Content

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack {
                Text(title).font(.headline)
                Spacer()
                if let count {
                    Text(count)
                        .font(.system(.subheadline, design: .rounded, weight: .heavy))
                        .foregroundStyle(Theme.accent)
                        .monospacedDigit()
                }
            }
            content
        }
        .foregroundStyle(Theme.ink)
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding()
        .background(Theme.surface, in: .rect(cornerRadius: 16))
        .overlay(RoundedRectangle(cornerRadius: 16).strokeBorder(Theme.border, lineWidth: 2))
    }
}

struct ProgressCard: View {
    let items: [ProgressItem]

    var body: some View {
        JourneyCard(title: String(localized: "Your progress")) {
            ForEach(items) { ProgressBarRow(item: $0) }
        }
    }
}

struct BadgeShelf: View {
    let stats: JourneyStats
    @State private var selected: Badge?

    private let columns = Array(repeating: GridItem(.flexible(), spacing: 10, alignment: .top), count: 3)

    var body: some View {
        let earned = Badge.earned(in: stats)
        JourneyCard(title: String(localized: "Badges"), count: "\(earned.count)/\(Badge.allCases.count)") {
            LazyVGrid(columns: columns, spacing: 14) {
                ForEach(Badge.allCases) { badge in
                    Button {
                        withAnimation(.snappy) { selected = selected == badge ? nil : badge }
                    } label: {
                        BadgeView(badge: badge, earned: earned.contains(badge))
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(badge.title)
                    .accessibilityValue(earned.contains(badge) ? String(localized: "Earned") : String(localized: "Not yet"))
                    .accessibilityHint(badge.detail)
                    .accessibilityIdentifier("badge-\(badge.rawValue)")
                }
            }
            Text(selected?.detail ?? String(localized: "Tap a badge to see how it's earned."))
                .font(.footnote)
                .foregroundStyle(Theme.inkSecondary)
                .accessibilityIdentifier("badgeDetail")
        }
    }
}

struct BadgeView: View {
    let badge: Badge
    let earned: Bool
    var showsTitle = true

    var body: some View {
        VStack(spacing: 6) {
            ZStack {
                Circle()
                    .fill(earned ? Theme.glow : Theme.background)
                    .overlay(Circle().strokeBorder(earned ? Theme.outline : Theme.border,
                                                   style: StrokeStyle(lineWidth: 3, dash: earned ? [] : [5, 4])))
                Image(systemName: badge.symbol)
                    .font(.system(size: 20, weight: .bold))
                    .foregroundStyle(earned ? Theme.outline : Theme.inkSecondary.opacity(0.6))
            }
            .frame(width: 54, height: 54)
            if showsTitle {
                Text(badge.title)
                    .font(.system(.caption, design: .rounded, weight: .heavy))
                    .foregroundStyle(earned ? Theme.ink : Theme.inkSecondary)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .frame(maxWidth: showsTitle ? .infinity : nil)
    }
}

struct KeepsakeShelf: View {
    let stats: JourneyStats
    let lanternName: String

    private let columns = Array(repeating: GridItem(.flexible(), spacing: 10, alignment: .top), count: 4)

    private var hint: String {
        guard let next = Keepsake.next(in: stats) else {
            return String(localized: "You've found them all.")
        }
        let left = next.daysNeeded - stats.daysWritten
        return left == 1
            ? String(localized: "1 more writing day until \(lanternName) finds something new.")
            : String(localized: "\(left) more writing days until \(lanternName) finds something new.")
    }

    var body: some View {
        let found = Keepsake.allCases.filter { $0.isFound(in: stats) }.count
        JourneyCard(title: String(localized: "Keepsakes"), count: "\(found)/\(Keepsake.allCases.count)") {
            LazyVGrid(columns: columns, spacing: 14) {
                ForEach(Keepsake.allCases) { keepsake in
                    let isFound = keepsake.isFound(in: stats)
                    VStack(spacing: 4) {
                        ZStack {
                            RoundedRectangle(cornerRadius: 14)
                                .fill(isFound ? Theme.accentSoft : Theme.background)
                            if isFound {
                                Text(keepsake.emoji).font(.system(size: 28))
                            } else {
                                Image(systemName: "questionmark")
                                    .font(.system(size: 18, weight: .bold))
                                    .foregroundStyle(Theme.inkSecondary.opacity(0.6))
                            }
                        }
                        .frame(height: 54)
                        Text(isFound ? keepsake.name : String(localized: "Day \(keepsake.daysNeeded)"))
                            .font(.system(.caption2, design: .rounded, weight: .heavy))
                            .foregroundStyle(isFound ? Theme.ink : Theme.inkSecondary)
                            .lineLimit(1)
                            .minimumScaleFactor(0.8)
                    }
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel(isFound ? keepsake.name : String(localized: "Not found yet"))
                    .accessibilityValue(isFound ? "" : String(localized: "After \(keepsake.daysNeeded) writing days"))
                    .accessibilityIdentifier("keepsake-\(keepsake.rawValue)")
                }
            }
            Text(hint)
                .font(.footnote)
                .foregroundStyle(Theme.inkSecondary)
                .accessibilityIdentifier("keepsakeHint")
        }
    }
}

/// A short celebration when a badge is earned.
struct BadgeToast: View {
    let badge: Badge

    var body: some View {
        HStack(spacing: 12) {
            BadgeView(badge: badge, earned: true, showsTitle: false)
            VStack(alignment: .leading, spacing: 2) {
                Text("New badge")
                    .font(.system(.footnote, design: .rounded, weight: .heavy))
                    .foregroundStyle(Theme.inkSecondary)
                Text(badge.title)
                    .font(.system(.subheadline, design: .rounded, weight: .heavy))
                    .foregroundStyle(Theme.ink)
            }
            Spacer(minLength: 0)
        }
        .padding(12)
        .background(Theme.surface, in: .rect(cornerRadius: 18))
        .overlay(RoundedRectangle(cornerRadius: 18).strokeBorder(Theme.border, lineWidth: 2))
        .shadow(color: .black.opacity(0.12), radius: 12, y: 4)
        .padding(.horizontal, 16)
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("badgeToast")
    }
}

#Preview {
    let stats = JourneyStats(entryCount: 12, daysWritten: 11, longestStreak: 4, moodCount: 3, goalWeeks: 1)
    ScrollView {
        VStack(spacing: 20) {
            ProgressCard(items: [.week(daysWritten: 3), .badge(Badge.next(in: stats)!)])
            BadgeShelf(stats: stats)
            KeepsakeShelf(stats: stats, lanternName: "Lumi")
            BadgeToast(badge: .threeDays)
        }
        .padding()
    }
    .background(Theme.background)
}
