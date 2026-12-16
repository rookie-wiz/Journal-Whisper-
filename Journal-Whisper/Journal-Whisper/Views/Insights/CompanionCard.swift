//
//  CompanionCard.swift
//  Journal-Whisper
//
//  The lantern in Insights: how big it has grown, how it's feeling today, and
//  how close it is to growing again. No badges, points or levels to chase.
//

import SwiftUI

struct CompanionCard: View {
    let lantern: LanternState
    var lanternName = String(localized: "Your lantern")

    var body: some View {
        HStack(spacing: 14) {
            LanternView(state: lantern, size: 110)
                .animation(.easeInOut(duration: 0.8), value: lantern)
            VStack(alignment: .leading, spacing: 6) {
                Text(lanternName)
                    .font(.system(.headline, design: .rounded, weight: .heavy))
                Text(lantern.stage.name)
                    .font(.system(.caption, design: .rounded, weight: .heavy))
                    .foregroundStyle(Theme.accent)
                    .accessibilityIdentifier("lanternStage")
                Text(lantern.message(lanternName: lanternName))
                    .font(.system(.subheadline, design: .rounded))
                    .foregroundStyle(Theme.inkSecondary)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityIdentifier("lanternMessage")
                if let growth = lantern.growthMessage {
                    Text(growth)
                        .font(.system(.footnote, design: .rounded))
                        .foregroundStyle(Theme.inkSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            Spacer(minLength: 0)
        }
        .foregroundStyle(Theme.ink)
        .padding()
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Theme.surface, in: .rect(cornerRadius: 16))
        .overlay(RoundedRectangle(cornerRadius: 16).strokeBorder(Theme.border, lineWidth: 2))
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("companionCard")
    }
}

/// A short reaction from the lantern after the first entry of the day.
struct LanternToast: View {
    let event: LanternEvent
    let lantern: LanternState
    let lanternName: String

    @State private var reaction = 0

    var body: some View {
        HStack(spacing: 12) {
            LanternView(state: lantern, size: 60, reaction: reaction)
            VStack(alignment: .leading, spacing: 2) {
                Text(event.title(lanternName: lanternName))
                    .font(.system(.subheadline, design: .rounded, weight: .heavy))
                    .foregroundStyle(Theme.ink)
                Text(event.detail(lanternName: lanternName))
                    .font(.system(.footnote, design: .rounded))
                    .foregroundStyle(Theme.inkSecondary)
            }
            Spacer(minLength: 0)
        }
        .padding(12)
        .background(Theme.surface, in: .rect(cornerRadius: 18))
        .overlay(RoundedRectangle(cornerRadius: 18).strokeBorder(Theme.border, lineWidth: 2))
        .shadow(color: .black.opacity(0.12), radius: 12, y: 4)
        .padding(.horizontal, 16)
        .task {
            // Once it has slid in.
            try? await Task.sleep(for: .milliseconds(250))
            reaction += 1
        }
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("lanternToast")
    }
}

#Preview {
    VStack {
        CompanionCard(lantern: .init(daysWritten: 5, streak: 3, daysSinceLastEntry: 0))
        CompanionCard(lantern: .init(daysWritten: 20, streak: 0, daysSinceLastEntry: 3))
        LanternToast(event: .lit(streak: 3), lantern: .init(daysWritten: 5, streak: 3, daysSinceLastEntry: 0), lanternName: "Lumi")
    }
    .padding()
    .background(Theme.background)
}
