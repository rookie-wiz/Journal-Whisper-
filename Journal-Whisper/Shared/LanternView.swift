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
    /// The book underneath; nil uses the current theme.
    var book: Color?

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
        // Read here, not while drawing, so a theme change redraws the book.
        let bookColor = book ?? Theme.buttonFill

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
                     face: face, blink: blinking && face.blinks, bookColor: bookColor)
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
                      growth: Double, face: LanternExpression, blink: Bool, bookColor: Color) {
        let s = size.width / 220
        func rect(_ x: Double, _ y: Double, _ w: Double, _ h: Double) -> CGRect {
            CGRect(x: x * s, y: y * s, width: w * s, height: h * s)
        }
        func point(_ x: Double, _ y: Double) -> CGPoint { CGPoint(x: x * s, y: y * s) }
        let line = StrokeStyle(lineWidth: 6 * s, lineCap: .round, lineJoin: .round)
        let fine = StrokeStyle(lineWidth: 3 * s, lineCap: .round, lineJoin: .round)

        // Book underneath: always the same size.
        let book = Path(roundedRect: rect(40, 160, 140, 36), cornerRadius: 10 * s)
        context.fill(book, with: .color(bookColor))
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

    /// Faces modelled on Apple's emoji, so they read at a glance even when small:
    /// happy 😊, joyful 😄, waiting 🙂, sleepy 😪 and resting 😴.
    private func drawFace(in context: inout GraphicsContext, face: LanternExpression, blink: Bool,
                          s: Double, fine: StrokeStyle) {
        func point(_ x: Double, _ y: Double) -> CGPoint { CGPoint(x: x * s, y: y * s) }
        func oval(_ x: Double, _ y: Double, _ w: Double, _ h: Double) -> Path {
            Path(ellipseIn: CGRect(x: x * s, y: y * s, width: w * s, height: h * s))
        }
        let ink = GraphicsContext.Shading.color(Theme.outline)
        // Never thinner than a crisp line, even on a small widget.
        let pen = StrokeStyle(lineWidth: max(fine.lineWidth, 1.4), lineCap: .round, lineJoin: .round)

        // Rosy cheeks, like 😊: the clearest "happy" cue at small sizes.
        if face == .happy || face == .joyful {
            let blush = GraphicsContext.Shading.color(Color(red: 0.96, green: 0.45, blue: 0.42).opacity(0.45))
            context.fill(oval(89, 105, 10, 6), with: blush)
            context.fill(oval(121, 105, 10, 6), with: blush)
        }

        // Eyes
        for x in [101.0, 119.0] {
            var eye = Path()
            switch (face, blink) {
            case (_, true):
                eye.move(to: point(x - 4.5, 101))
                eye.addLine(to: point(x + 4.5, 101))
                context.stroke(eye, with: ink, style: pen)
            case (.happy, _), (.joyful, _):
                // Smiling closed eyes: ^ ^
                eye.move(to: point(x - 5, 104))
                eye.addQuadCurve(to: point(x + 5, 104), control: point(x, 94))
                context.stroke(eye, with: ink, style: pen)
            case (.waiting, _):
                // Tall oval eyes, like 🙂.
                context.fill(oval(x - 3.5, 95.5, 7, 10), with: ink)
            case (.sleepy, _):
                // Heavy lids over half-open eyes, like 😪.
                var pupil = Path()
                pupil.addArc(center: point(x, 100), radius: 3.5 * s,
                             startAngle: .degrees(0), endAngle: .degrees(180), clockwise: false)
                pupil.closeSubpath()
                context.fill(pupil, with: ink)
                eye.move(to: point(x - 5.5, 100))
                eye.addLine(to: point(x + 5.5, 100))
                context.stroke(eye, with: ink, style: pen)
            case (.resting, _):
                // Peacefully closed: ◡ ◡, like 😴.
                eye.move(to: point(x - 5, 100))
                eye.addQuadCurve(to: point(x + 5, 100), control: point(x, 107))
                context.stroke(eye, with: ink, style: pen)
            }
        }

        // Mouth
        var mouth = Path()
        switch face {
        case .happy:
            mouth.move(to: point(102, 110))
            mouth.addQuadCurve(to: point(118, 110), control: point(110, 119))
            context.stroke(mouth, with: ink, style: pen)
        case .joyful:
            // Wide open grin, like 😄.
            mouth.move(to: point(100, 108.5))
            mouth.addLine(to: point(120, 108.5))
            mouth.addQuadCurve(to: point(100, 108.5), control: point(110, 125))
            mouth.closeSubpath()
            context.fill(mouth, with: ink)
            context.stroke(mouth, with: ink, style: pen)
        case .waiting:
            mouth.move(to: point(103.5, 111))
            mouth.addQuadCurve(to: point(116.5, 111), control: point(110, 117))
            context.stroke(mouth, with: ink, style: pen)
        case .sleepy:
            // A small, flat, tired mouth.
            mouth.move(to: point(105.5, 113))
            mouth.addQuadCurve(to: point(114.5, 113), control: point(110, 111.5))
            context.stroke(mouth, with: ink, style: pen)
        case .resting:
            // A little sleeping "o".
            context.fill(oval(107.5, 109.5, 5, 6), with: ink)
            // zzz, rising and growing like the emoji's.
            for (index, z) in [(138.0, 64.0, 10.0), (146.0, 53.0, 13.0), (156.0, 40.0, 16.0)].enumerated() {
                let letter = Text("z")
                    .font(.system(size: max(z.2 * s, 6), weight: .heavy, design: .rounded))
                    .foregroundStyle(Theme.outline.opacity(0.4 + 0.1 * Double(index)))
                context.draw(letter, at: point(z.0, z.1))
            }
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
            LanternView(state: .init(daysWritten: 12, streak: 4, daysSinceLastEntry: 0), size: 88)
            LanternView(state: .init(daysWritten: 12, streak: 4, daysSinceLastEntry: 1), size: 88)
            LanternView(state: .init(daysWritten: 12, streak: 0, daysSinceLastEntry: 2), size: 88)
            LanternView(state: .init(daysWritten: 12, streak: 0, daysSinceLastEntry: 9), size: 88)
        }
        HStack(alignment: .bottom, spacing: 4) {
            ForEach(LanternState.Stage.allCases, id: \.self) { stage in
                LanternView(state: .init(daysWritten: stage.daysNeeded, streak: 3, daysSinceLastEntry: 0), size: 68)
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

#Preview("Faces") {
    let faces: [LanternExpression] = [.joyful, .happy, .waiting, .sleepy, .resting]
    VStack(spacing: 16) {
        ForEach([76.0, 44.0], id: \.self) { size in
            HStack(spacing: 6) {
                ForEach(faces, id: \.self) { face in
                    LanternView(brightness: 0.8, size: size, expression: face)
                }
            }
        }
    }
    .padding()
    .background(Theme.background)
}
