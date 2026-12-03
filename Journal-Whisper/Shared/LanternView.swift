//
//  LanternView.swift
//  Journal-Whisper
//
//  The lantern companion, drawn in SwiftUI.
//  - `brightness` (0–1) sets how far its glow reaches and how big the flame is.
//  - `growth` (0–1) sets how big the lantern has grown on its book.
//  - `expression` is its little face.
//  - Changing `reaction` plays a short, happy bounce with a few sparkles.
//
//  Brightness and growth animate smoothly when they change. The flame
//  flickers gently and the face blinks now and then; with Reduce Motion on,
//  the flicker, bounce and sparkles are left out.
//

import SwiftUI

enum LanternExpression: Sendable {
    case happy, joyful, waiting, sleepy, resting

    init(_ mood: LanternState.Mood) {
        switch mood {
        case .glowing: self = .happy
        case .waiting: self = .waiting
        case .sleepy: self = .sleepy
        case .resting: self = .resting
        }
    }

    /// Open-eyed faces blink; sleepy and resting ones already have their eyes closed.
    var blinks: Bool { self == .happy || self == .waiting }
}

struct LanternView: View, Animatable {
    /// 0 = a small ember, 1 = glowing brightly.
    var brightness: Double = 0.6
    /// Show the little face (the companion) or a plain lantern.
    var showsFace = true
    var size: CGFloat = 180
    /// 0 = a small spark of a lantern, 1 = fully grown.
    var growth: Double = 1
    var expression: LanternExpression = .happy
    /// Change this to play a short reaction.
    var reaction: Int = 0

    var animatableData: AnimatablePair<Double, Double> {
        get { AnimatablePair(brightness, growth) }
        set {
            brightness = newValue.first
            growth = newValue.second
        }
    }

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var flicker = false
    @State private var reacting = false
    @State private var burst = false
    @State private var blinking = false

    var body: some View {
        let level = min(max(brightness + (reacting ? 0.2 : 0), 0), 1)
        let grown = min(max(growth, 0), 1)
        let face: LanternExpression = reacting ? .joyful : expression
        let bounce = reacting && !reduceMotion

        ZStack {
            // Glow: two soft discs that grow with brightness.
            Circle()
                .fill(Theme.glow.opacity(0.15 + 0.25 * level))
                .frame(width: size * (0.55 + 0.45 * level))
            Circle()
                .fill(Theme.glow.opacity(0.2 + 0.3 * level))
                .frame(width: size * (0.35 + 0.25 * level))

            if grown >= 1, level > 0.5 {
                fireflies
            }

            Canvas { context, canvasSize in
                draw(in: &context, size: canvasSize, level: level, growth: grown,
                     face: face, blink: blinking && face.blinks)
            }
            .frame(width: size, height: size)

            if bounce {
                sparkles
            }
        }
        .frame(width: size, height: size)
        .scaleEffect(flicker ? 1.0 : 0.985, anchor: .bottom)
        .scaleEffect(bounce ? 1.07 : 1, anchor: .bottom)
        .offset(y: bounce ? -size * 0.03 : 0)
        .onAppear {
            guard !reduceMotion else { return }
            withAnimation(.easeInOut(duration: 1.6).repeatForever(autoreverses: true)) { flicker = true }
        }
        .task(id: showsFace) { await blinkNowAndThen() }
        .task(id: reaction) { await react() }
        .accessibilityHidden(true)
    }

    // MARK: - Motion

    private func blinkNowAndThen() async {
        guard showsFace else { return }
        while !Task.isCancelled {
            try? await Task.sleep(for: .seconds(Double.random(in: 3.5...6.5)))
            guard !Task.isCancelled else { return }
            blinking = true
            try? await Task.sleep(for: .milliseconds(140))
            blinking = false
        }
    }

    private func react() async {
        guard reaction != 0 else { return }
        burst = false
        withAnimation(reduceMotion ? .easeInOut(duration: 0.3) : .spring(response: 0.35, dampingFraction: 0.5)) {
            reacting = true
        }
        if !reduceMotion {
            withAnimation(.easeOut(duration: 1.1)) { burst = true }
        }
        try? await Task.sleep(for: .seconds(1.5))
        withAnimation(.easeInOut(duration: 0.6)) { reacting = false }
    }

    /// A few sparkles that drift out from the flame and fade.
    private var sparkles: some View {
        ZStack {
            ForEach(0..<5, id: \.self) { index in
                let angle = Angle.degrees(-160 + Double(index) * 35)
                let distance = size * (burst ? 0.42 : 0.12)
                Image(systemName: "sparkle")
                    .font(.system(size: size * (index.isMultiple(of: 2) ? 0.09 : 0.065), weight: .bold))
                    .foregroundStyle(Theme.flame)
                    .offset(x: distance * cos(angle.radians), y: distance * sin(angle.radians) - size * 0.05)
                    .opacity(burst ? 0 : 1)
            }
        }
        .allowsHitTesting(false)
    }

    /// A fully grown, bright lantern has a few fireflies drifting around it.
    private var fireflies: some View {
        ZStack {
            ForEach(0..<3, id: \.self) { index in
                let x = [-0.36, 0.38, -0.2][index] * size
                let y = [-0.12, -0.26, -0.36][index] * size
                Circle()
                    .fill(Theme.flame)
                    .frame(width: size * 0.03)
                    .shadow(color: Theme.glow, radius: size * 0.02)
                    .offset(x: x + (flicker ? 3 : -3) * (index == 1 ? -1 : 1), y: y + (flicker ? -4 : 2))
                    .opacity(flicker ? 0.95 : 0.55)
            }
        }
        .allowsHitTesting(false)
    }

    // MARK: - Drawing

    /// Lantern on a 220×220 grid, scaled to `size`.
    private func draw(in context: inout GraphicsContext, size: CGSize, level: Double,
                      growth: Double, face: LanternExpression, blink: Bool) {
        let s = size.width / 220
        func rect(_ x: Double, _ y: Double, _ w: Double, _ h: Double) -> CGRect {
            CGRect(x: x * s, y: y * s, width: w * s, height: h * s)
        }
        func point(_ x: Double, _ y: Double) -> CGPoint { CGPoint(x: x * s, y: y * s) }
        let line = StrokeStyle(lineWidth: 6 * s, lineCap: .round, lineJoin: .round)
        let fine = StrokeStyle(lineWidth: 3 * s, lineCap: .round, lineJoin: .round)

        // Book underneath: always the same size.
        let book = Path(roundedRect: rect(40, 160, 140, 36), cornerRadius: 10 * s)
        context.fill(book, with: .color(Theme.buttonFill))
        context.stroke(book, with: .color(Theme.outline), style: line)
        var pages = Path()
        pages.move(to: point(54, 172))
        pages.addLine(to: point(166, 172))
        context.stroke(pages, with: .color(Theme.page), style: StrokeStyle(lineWidth: 5 * s, lineCap: .round))

        // The lantern grows on the book, from the bottom of its base.
        var lantern = context
        let scale = 0.78 + 0.22 * growth
        lantern.translateBy(x: 110 * s, y: 152 * s)
        lantern.scaleBy(x: scale, y: scale)
        lantern.translateBy(x: -110 * s, y: -152 * s)

        // Handle
        var handle = Path()
        handle.addArc(center: point(110, 46), radius: 14 * s,
                      startAngle: .degrees(180), endAngle: .degrees(0), clockwise: false)
        lantern.stroke(handle, with: .color(Theme.outline), style: line)

        // Cap
        let cap = Path(roundedRect: rect(80, 46, 60, 14), cornerRadius: 6 * s)
        lantern.fill(cap, with: .color(Theme.brass))
        lantern.stroke(cap, with: .color(Theme.outline), style: line)

        // Glass
        let glass = Path(roundedRect: rect(84, 60, 52, 78), cornerRadius: 12 * s)
        lantern.fill(glass, with: .color(Theme.glass))
        lantern.stroke(glass, with: .color(Theme.outline), style: line)

        // Flame: taller and wider as it brightens, never gone.
        let flameTop = 92 - 14 * level
        let half = 9 + 3 * level
        var flame = Path()
        flame.move(to: point(110, flameTop))
        flame.addCurve(to: point(110, 122),
                       control1: point(110 - half, flameTop + 16),
                       control2: point(110 - half + 2, 116))
        flame.addCurve(to: point(110, flameTop),
                       control1: point(110 + half - 2, 116),
                       control2: point(110 + half, flameTop + 16))
        lantern.fill(flame, with: .color(Theme.flame.opacity(0.7 + 0.3 * level)))

        if showsFace {
            drawFace(in: &lantern, face: face, blink: blink, s: s, fine: fine)
        }

        // Base
        let base = Path(roundedRect: rect(76, 136, 68, 16), cornerRadius: 6 * s)
        lantern.fill(base, with: .color(Theme.brass))
        lantern.stroke(base, with: .color(Theme.outline), style: line)
    }

    private func drawFace(in context: inout GraphicsContext, face: LanternExpression, blink: Bool,
                          s: Double, fine: StrokeStyle) {
        func point(_ x: Double, _ y: Double) -> CGPoint { CGPoint(x: x * s, y: y * s) }
        let ink = GraphicsContext.Shading.color(Theme.outline)

        // Eyes
        for x in [102.0, 118.0] {
            var eye = Path()
            switch (face, blink) {
            case (_, true):
                eye.move(to: point(x - 3.5, 102))
                eye.addLine(to: point(x + 3.5, 102))
                context.stroke(eye, with: ink, style: fine)
            case (.joyful, _):
                // Happy closed eyes: ^ ^
                eye.move(to: point(x - 3.5, 104))
                eye.addQuadCurve(to: point(x + 3.5, 104), control: point(x, 97))
                context.stroke(eye, with: ink, style: fine)
            case (.sleepy, _):
                // Heavy-lidded.
                eye.move(to: point(x - 3.5, 102))
                eye.addQuadCurve(to: point(x + 3.5, 102), control: point(x, 105))
                context.stroke(eye, with: ink, style: fine)
            case (.resting, _):
                // Peacefully closed.
                eye.move(to: point(x - 3.5, 101))
                eye.addQuadCurve(to: point(x + 3.5, 101), control: point(x, 106))
                context.stroke(eye, with: ink, style: fine)
            case (.happy, _), (.waiting, _):
                context.fill(Path(ellipseIn: CGRect(x: (x - 3.5) * s, y: 98.5 * s, width: 7 * s, height: 7 * s)), with: ink)
            }
        }

        // Mouth
        var mouth = Path()
        switch face {
        case .happy:
            mouth.move(to: point(104, 110))
            mouth.addQuadCurve(to: point(116, 110), control: point(110, 115))
            context.stroke(mouth, with: ink, style: fine)
        case .joyful:
            mouth.move(to: point(103, 109))
            mouth.addQuadCurve(to: point(117, 109), control: point(110, 120))
            mouth.closeSubpath()
            context.fill(mouth, with: ink)
        case .waiting:
            mouth.move(to: point(106, 111))
            mouth.addQuadCurve(to: point(114, 111), control: point(110, 113.5))
            context.stroke(mouth, with: ink, style: fine)
        case .sleepy:
            mouth.addEllipse(in: CGRect(x: 108 * s, y: 109 * s, width: 4 * s, height: 4 * s))
            context.stroke(mouth, with: ink, style: StrokeStyle(lineWidth: 2.5 * s))
        case .resting:
            mouth.move(to: point(107, 111))
            mouth.addQuadCurve(to: point(113, 111), control: point(110, 113))
            context.stroke(mouth, with: ink, style: fine)
            // A small "z" floating off the cap.
            let z = Text("z").font(.system(size: 16 * s, weight: .heavy, design: .rounded)).foregroundStyle(Theme.outline.opacity(0.55))
            context.draw(z, at: point(150, 48))
        }
    }
}

extension LanternView {
    /// The lantern as `state` says it is right now.
    init(state: LanternState, size: CGFloat, reaction: Int = 0) {
        self.init(
            brightness: state.brightness,
            showsFace: true,
            size: size,
            growth: state.stage.growth,
            expression: LanternExpression(state.mood),
            reaction: reaction
        )
    }
}

#Preview("Moods") {
    VStack(spacing: 20) {
        HStack {
            LanternView(state: .init(daysWritten: 12, streak: 4, daysSinceLastEntry: 0), size: 110)
            LanternView(state: .init(daysWritten: 12, streak: 4, daysSinceLastEntry: 1), size: 110)
            LanternView(state: .init(daysWritten: 12, streak: 0, daysSinceLastEntry: 2), size: 110)
            LanternView(state: .init(daysWritten: 12, streak: 0, daysSinceLastEntry: 9), size: 110)
        }
        HStack(alignment: .bottom) {
            ForEach(LanternState.Stage.allCases, id: \.self) { stage in
                LanternView(state: .init(daysWritten: stage.daysNeeded, streak: 3, daysSinceLastEntry: 0), size: 80)
            }
        }
    }
    .padding()
    .background(Theme.background)
}

#Preview("Reaction") {
    @Previewable @State var reaction = 0
    VStack {
        LanternView(state: .init(daysWritten: 8, streak: 2, daysSinceLastEntry: 0), size: 160, reaction: reaction)
        Button("React") { reaction += 1 }
    }
    .padding()
    .background(Theme.background)
}
