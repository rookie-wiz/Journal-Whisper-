//
//  LanternScreen.swift
//  Journal-Whisper
//
//  The lantern, full screen. Opening it plays the lantern's growth: it lights
//  up and grows through each stage it has reached, one step at a time. When
//  the lantern grows into a new stage it opens on its own to celebrate, growing
//  from the stage it was at.
//
//  With Reduce Motion on, it shows the lantern as it is now, without the steps.
//

import SwiftUI

/// How the full-screen lantern opens.
struct LanternPresentation: Identifiable, Equatable {
    let id = UUID()
    /// The stage the growth starts from.
    var growsFrom: LanternState.Stage = .spark
    /// It just grew into a new stage.
    var celebrating = false
}

struct LanternScreen: View {
    let lantern: LanternState
    let lanternName: String
    var presentation = LanternPresentation()

    @Environment(\.dismiss) private var dismiss
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    /// The stage being shown while it grows.
    @State private var shown: LanternState.Stage = .spark
    @State private var lit = false
    @State private var reaction = 0
    @State private var growing = false
    @State private var replays = 0

    private var brightness: Double { lit ? lantern.brightness : LanternState.minimumBrightness }

    var body: some View {
        GeometryReader { geometry in
            let full = min(geometry.size.width - 32, geometry.size.height * 0.5)
            // The lantern itself grows on screen, from about half size to full.
            let size = full * (0.55 + 0.45 * shown.growth)

            ZStack {
                background(brightness: brightness, size: geometry.size)

                if !reduceMotion {
                    Embers(intensity: brightness)
                        .allowsHitTesting(false)
                }

                VStack(spacing: 18) {
                    Spacer(minLength: 0)
                    headline
                    LanternView(
                        brightness: brightness,
                        showsFace: true,
                        size: size,
                        growth: shown.growth,
                        expression: LanternExpression(lantern.mood),
                        reaction: reaction
                    )
                    .frame(width: full, height: full, alignment: .bottom)
                    .contentShape(.rect)
                    .onTapGesture { replay() }
                    .accessibilityIdentifier("lanternScreenLantern")

                    stagePath
                    details
                    Spacer(minLength: 0)
                    buttons
                }
                .padding(.horizontal, 24)
                .padding(.bottom, 12)
            }
        }
        .foregroundStyle(Theme.ink)
        .fontDesign(.rounded)
        .overlay(alignment: .topTrailing) {
            Button("Close", systemImage: "xmark") { dismiss() }
                .labelStyle(.iconOnly)
                .font(.system(.body, weight: .bold))
                .frame(width: 44, height: 44)
                .background(Theme.surface.opacity(0.8), in: .circle)
                .padding()
                .accessibilityIdentifier("lanternScreenClose")
        }
        .sensoryFeedback(.impact(flexibility: .soft, intensity: 0.8), trigger: shown)
        .task(id: replays) { await grow(from: replays == 0 ? presentation.growsFrom : .spark) }
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("lanternScreen")
    }

    // MARK: - Parts

    private func background(brightness: Double, size: CGSize) -> some View {
        ZStack {
            Theme.background
            RadialGradient(
                colors: [Theme.glow.opacity(0.25 + 0.45 * brightness), Theme.glow.opacity(0)],
                center: UnitPoint(x: 0.5, y: 0.42),
                startRadius: 0,
                endRadius: max(size.width, size.height) * (0.25 + 0.45 * brightness * (0.6 + 0.4 * shown.growth))
            )
        }
        .ignoresSafeArea()
    }

    private var headline: some View {
        VStack(spacing: 6) {
            Text(presentation.celebrating
                 ? String(localized: "\(lanternName) grew!")
                 : lanternName)
                .font(.system(.largeTitle, design: .rounded, weight: .black))
                .multilineTextAlignment(.center)
                .accessibilityAddTraits(.isHeader)
            Text(shown.name)
                .font(.system(.title3, design: .rounded, weight: .heavy))
                .foregroundStyle(Theme.accent)
                .contentTransition(.interpolate)
                .id(shown)
                .transition(.scale(scale: 0.6).combined(with: .opacity))
                .accessibilityIdentifier("lanternScreenStage")
        }
    }

    /// Every stage, with the ones reached so far lit.
    private var stagePath: some View {
        HStack(spacing: 0) {
            ForEach(LanternState.Stage.allCases, id: \.self) { stage in
                let reached = stage <= shown
                if stage != .spark {
                    Capsule()
                        .fill(reached ? Theme.flame : Theme.border)
                        .frame(height: 4)
                }
                Circle()
                    .fill(reached ? Theme.flame : Theme.surface)
                    .overlay(Circle().strokeBorder(reached ? Theme.outline.opacity(0.6) : Theme.border, lineWidth: 2))
                    .frame(width: stage == shown ? 22 : 14, height: stage == shown ? 22 : 14)
                    .shadow(color: reached ? Theme.glow : .clear, radius: stage == shown ? 8 : 3)
            }
        }
        .frame(maxWidth: 280)
        .accessibilityElement()
        .accessibilityLabel(String(localized: "Stage \(lantern.stage.rawValue + 1) of \(LanternState.Stage.allCases.count): \(lantern.stage.name)"))
    }

    private var details: some View {
        VStack(spacing: 10) {
            Text(lantern.message(lanternName: lanternName))
                .font(.system(.body, design: .rounded))
                .foregroundStyle(Theme.inkSecondary)
            if let next = lantern.stage.next, let left = lantern.daysUntilNextStage {
                let from = lantern.stage.daysNeeded
                let progress = Double(lantern.daysWritten - from) / Double(next.daysNeeded - from)
                ProgressView(value: growing ? 0 : progress)
                    .tint(Theme.flame)
                    .frame(maxWidth: 240)
                    .animation(.easeOut(duration: 0.8), value: growing)
                    .accessibilityLabel(String(localized: "Growth to \(next.name.lowercased())"))
                    .accessibilityValue(String(localized: "\(left) writing days left"))
                if let message = lantern.growthMessage {
                    Text(message)
                        .font(.system(.footnote, design: .rounded))
                        .foregroundStyle(Theme.inkSecondary)
                }
            } else {
                Text("Fully grown. It keeps glowing as long as you keep writing.")
                    .font(.system(.footnote, design: .rounded))
                    .foregroundStyle(Theme.inkSecondary)
            }
            Text("\(lantern.daysWritten) writing days · \(lantern.streak)-day streak")
                .font(.system(.footnote, design: .rounded, weight: .bold))
                .foregroundStyle(Theme.inkSecondary)
        }
        .multilineTextAlignment(.center)
        .fixedSize(horizontal: false, vertical: true)
    }

    private var buttons: some View {
        HStack(spacing: 12) {
            if !reduceMotion, lantern.stage > .spark {
                Button("Watch it grow", systemImage: "arrow.counterclockwise") { replay() }
                    .font(.system(.subheadline, design: .rounded, weight: .heavy))
                    .padding(.horizontal, 16)
                    .padding(.vertical, 10)
                    .background(Theme.surface, in: .capsule)
                    .overlay(Capsule().strokeBorder(Theme.border, lineWidth: 2))
                    .buttonStyle(.plain)
                    .disabled(growing)
                    .accessibilityIdentifier("lanternScreenReplay")
            }
            Button(presentation.celebrating ? "Keep writing" : "Done") { dismiss() }
                .font(.system(.subheadline, design: .rounded, weight: .heavy))
                .padding(.horizontal, 20)
                .padding(.vertical, 10)
                .background(Theme.buttonFill, in: .capsule)
                .foregroundStyle(.white)
                .buttonStyle(.plain)
                .accessibilityIdentifier("lanternScreenDone")
        }
    }

    // MARK: - Growing

    private func replay() {
        guard !growing, !reduceMotion else { return }
        replays += 1
    }

    /// Lights the lantern, then grows it one stage at a time up to where it is now.
    private func grow(from start: LanternState.Stage) async {
        let target = lantern.stage
        guard !reduceMotion else {
            shown = target
            lit = true
            return
        }
        growing = true
        defer { growing = false }

        let first = min(start, target)
        withAnimation(.easeInOut(duration: 0.4)) {
            shown = first
            lit = false
        }
        try? await Task.sleep(for: .milliseconds(450))
        withAnimation(.easeInOut(duration: 1.0)) { lit = true }
        try? await Task.sleep(for: .milliseconds(700))

        // Quicker steps when there's a long way to grow.
        let steps = target.rawValue - first.rawValue
        let pause = steps > 2 ? 0.75 : 1.1
        var stage = first
        while let next = stage.next, next <= target {
            guard !Task.isCancelled else { return }
            withAnimation(.spring(duration: 0.8, bounce: 0.4)) { shown = next }
            reaction += 1
            stage = next
            try? await Task.sleep(for: .seconds(pause))
        }
        if steps == 0 {
            reaction += 1
        }
        if presentation.celebrating, replays == 0 {
            AccessibilityNotification.Announcement(
                String(localized: "\(lanternName) grew into a \(target.name.lowercased())")
            ).post()
        }
    }
}

/// Little embers drifting up from the bottom of the screen.
private struct Embers: View {
    var intensity: Double

    private struct Ember {
        let x: Double, speed: Double, size: Double, sway: Double, phase: Double
    }

    private static let embers: [Ember] = (0..<24).map { index in
        var generator = SeededGenerator(seed: UInt64(index + 1))
        return Ember(
            x: .random(in: 0...1, using: &generator),
            speed: .random(in: 0.04...0.11, using: &generator),
            size: .random(in: 2...5, using: &generator),
            sway: .random(in: 6...22, using: &generator),
            phase: .random(in: 0...1, using: &generator)
        )
    }

    var body: some View {
        TimelineView(.animation) { timeline in
            let time = timeline.date.timeIntervalSinceReferenceDate
            Canvas { context, size in
                let count = Int(8 + 16 * intensity)
                for ember in Self.embers.prefix(count) {
                    let rise = (ember.phase + time * ember.speed).truncatingRemainder(dividingBy: 1)
                    let y = size.height * (1 - rise)
                    let x = size.width * ember.x + sin(time * 1.3 + ember.phase * 6) * ember.sway
                    // Fade in at the bottom, out near the top.
                    let fade = min(rise * 4, 1) * min((1 - rise) * 2, 1)
                    let rect = CGRect(x: x, y: y, width: ember.size, height: ember.size)
                    context.fill(Path(ellipseIn: rect),
                                 with: .color(Theme.flame.opacity(fade * (0.3 + 0.6 * intensity))))
                }
            }
        }
        .ignoresSafeArea()
    }
}

/// The same embers every time, so they don't jump around between redraws.
private struct SeededGenerator: RandomNumberGenerator {
    var state: UInt64
    init(seed: UInt64) { state = seed &* 0x9E37_79B9_7F4A_7C15 }
    mutating func next() -> UInt64 {
        state &+= 0x9E37_79B9_7F4A_7C15
        var z = state
        z = (z ^ (z >> 30)) &* 0xBF58_476D_1CE4_E5B9
        z = (z ^ (z >> 27)) &* 0x94D0_49BB_1331_11EB
        return z ^ (z >> 31)
    }
}

#Preview("Open") {
    LanternScreen(lantern: .init(daysWritten: 16, streak: 4, daysSinceLastEntry: 0), lanternName: "Lumi")
}

#Preview("Grew") {
    LanternScreen(
        lantern: .init(daysWritten: 7, streak: 7, daysSinceLastEntry: 0),
        lanternName: "Lumi",
        presentation: .init(growsFrom: .candle, celebrating: true)
    )
}

#Preview("Brand new") {
    LanternScreen(lantern: .init(daysWritten: 0, streak: 0, daysSinceLastEntry: nil), lanternName: "Lumi")
}
