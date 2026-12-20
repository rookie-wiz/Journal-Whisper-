//
//  ProgressBars.swift
//  Journal-Whisper (shared with the widgets)
//
//  The progress bars in Insights and the Progress widget: this week's goal,
//  the lantern's growth and the next badge. They only ever count days and
//  entries, never moods or anything written.
//

import SwiftUI

nonisolated enum WeeklyGoal {
    /// Writing days that fill the weekly bar. Leaves room for days off.
    static let days = 5
}

/// A badge that's on its way, as shared with the widgets.
nonisolated struct NextBadge: Codable, Equatable, Sendable {
    var title: String
    var symbol: String
    var current: Int
    var target: Int
}

nonisolated struct ProgressItem: Identifiable, Equatable, Sendable {
    let id: String
    let title: String
    let symbol: String
    let current: Int
    let target: Int

    var fraction: Double { target > 0 ? min(max(Double(current) / Double(target), 0), 1) : 1 }
    var isComplete: Bool { current >= target }
    var value: String { "\(min(current, target))/\(target)" }

    static func week(daysWritten: Int) -> ProgressItem {
        ProgressItem(id: "week", title: String(localized: "This week"), symbol: "calendar",
                     current: daysWritten, target: WeeklyGoal.days)
    }

    /// Days written since the last stage, out of the days between stages; nil when fully grown.
    static func lantern(_ lantern: LanternState) -> ProgressItem? {
        guard let next = lantern.stage.next else { return nil }
        return ProgressItem(id: "lantern", title: next.name, symbol: "lightbulb.max",
                            current: lantern.daysWritten - lantern.stage.daysNeeded,
                            target: next.daysNeeded - lantern.stage.daysNeeded)
    }

    static func badge(_ badge: NextBadge) -> ProgressItem {
        ProgressItem(id: "badge", title: badge.title, symbol: badge.symbol,
                     current: badge.current, target: badge.target)
    }
}

struct ProgressBarRow: View {
    let item: ProgressItem
    var compact = false

    var body: some View {
        VStack(alignment: .leading, spacing: compact ? 3 : 6) {
            HStack(spacing: 6) {
                Image(systemName: item.symbol)
                    .foregroundStyle(Theme.accent)
                    .frame(width: compact ? 14 : 20)
                Text(item.title)
                    .foregroundStyle(Theme.ink)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
                Spacer(minLength: 4)
                if item.isComplete {
                    Image(systemName: "checkmark.circle.fill").foregroundStyle(Theme.accent)
                } else {
                    Text(item.value).foregroundStyle(Theme.inkSecondary).monospacedDigit()
                }
            }
            .font(.system(compact ? .caption2 : .subheadline, design: .rounded, weight: .heavy))

            GeometryReader { geometry in
                ZStack(alignment: .leading) {
                    Capsule().fill(Theme.border)
                    Capsule()
                        .fill(Theme.flame)
                        .frame(width: item.fraction == 0 ? 0 : max(geometry.size.width * item.fraction, geometry.size.height))
                }
            }
            .frame(height: compact ? 7 : 12)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(item.title)
        .accessibilityValue(String(localized: "\(min(item.current, item.target)) of \(item.target)"))
        .accessibilityIdentifier("progress-\(item.id)")
    }
}
