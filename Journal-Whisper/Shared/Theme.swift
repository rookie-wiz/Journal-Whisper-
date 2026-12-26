//
//  Theme.swift
//  Journal-Whisper
//
//  The colours every screen uses, from the theme chosen in Settings (see
//  AppTheme). Playful in touch (chunky buttons, haptics), calm in content.
//

import SwiftUI
import UIKit

enum Theme {
    // Read through the observable store, so views redraw when the theme changes.
    private static var palette: ThemePalette { ThemeStore.shared.theme.palette }

    /// Page background.
    static var background: Color { palette.background }
    /// Cards and tiles.
    static var surface: Color { palette.surface }
    static var border: Color { palette.border }
    static var ink: Color { palette.ink }
    static var inkSecondary: Color { palette.inkSecondary }
    /// Tint for text, icons and controls.
    static var accent: Color { palette.accent }
    /// Filled buttons, with white text.
    static var buttonFill: Color { palette.buttonFill }
    /// The chunky button's bottom edge.
    static var accentEdge: Color { palette.accentEdge }
    static var accentSoft: Color { palette.accentSoft }

    /// Urgent text, readable on every theme's background (system red isn't).
    static let warning = Color(light: 0xB3261E, dark: 0xFF8A80)

    // Lantern: the same in every theme.
    static let glow = Color(light: 0xFFD27A, dark: 0xFFC85A)
    static let glass = Color(hex: 0xFFE29A)
    static let flame = Color(hex: 0xF2913D)
    static let brass = Color(hex: 0xC9763C)
    static let outline = Color(hex: 0x4A2E1F)
    static let page = Color(hex: 0xF7EBD8)
}

extension Color {
    init(hex: UInt32) {
        self.init(uiColor: UIColor(hex: hex))
    }

    /// A colour with separate light and dark appearances.
    init(light: UInt32, dark: UInt32) {
        self.init(uiColor: UIColor { $0.userInterfaceStyle == .dark ? UIColor(hex: dark) : UIColor(hex: light) })
    }
}

extension UIColor {
    convenience init(hex: UInt32) {
        self.init(
            red: CGFloat((hex >> 16) & 0xff) / 255,
            green: CGFloat((hex >> 8) & 0xff) / 255,
            blue: CGFloat(hex & 0xff) / 255,
            alpha: 1
        )
    }
}

/// The chunky, game-feel button: a solid face on a darker edge that presses
/// down when tapped, with a light haptic.
struct ChunkyButtonStyle: ButtonStyle {
    var fill: Color = Theme.buttonFill
    var edge: Color = Theme.accentEdge
    var foreground: Color = .white

    private static let depth: CGFloat = 5

    func makeBody(configuration: Configuration) -> some View {
        let pressed = configuration.isPressed
        return configuration.label
            .font(.system(.title3, design: .rounded, weight: .heavy))
            .foregroundStyle(foreground)
            .frame(maxWidth: .infinity, minHeight: 56)
            .background(fill, in: .rect(cornerRadius: 18))
            // Face and label sink onto the edge when pressed…
            .offset(y: pressed ? Self.depth : 0)
            // …which stays put underneath (offset doesn't move layout, so this sits at the resting spot).
            .background(RoundedRectangle(cornerRadius: 18).fill(edge).offset(y: Self.depth))
            .padding(.bottom, Self.depth)
            .animation(.spring(duration: 0.15), value: pressed)
            .sensoryFeedback(.impact(weight: .light), trigger: pressed) { _, isPressed in isPressed }
    }
}

extension ButtonStyle where Self == ChunkyButtonStyle {
    static var chunky: ChunkyButtonStyle { ChunkyButtonStyle() }
}
