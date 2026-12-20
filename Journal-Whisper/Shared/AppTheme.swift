//
//  AppTheme.swift
//  Journal-Whisper (shared with the widgets)
//
//  The colour themes you can pick in Settings. Each has light and dark steps,
//  and every text/background pair meets WCAG AA (4.5:1) in both; a unit test
//  guards this. The choice lives in the App Group so widgets match the app.
//
//  Lantern colours stay the same in every theme, so the companion always
//  looks like itself.
//

import Observation
import SwiftUI

nonisolated enum AppTheme: String, CaseIterable, Codable, Identifiable, Sendable {
    case cozy, forest, ocean, blossom

    var id: String { rawValue }

    var title: String {
        switch self {
        case .cozy: String(localized: "Cozy")
        case .forest: String(localized: "Forest")
        case .ocean: String(localized: "Ocean")
        case .blossom: String(localized: "Blossom")
        }
    }

    /// The matching alternate app icon, or nil for the main one.
    var iconName: String? {
        switch self {
        case .cozy: nil
        case .forest: "AppiconForest"
        case .ocean: "AppiconOcean"
        case .blossom: "AppiconBlossom"
        }
    }
}

struct ThemePalette {
    let background: Color
    let surface: Color
    let border: Color
    let ink: Color
    let inkSecondary: Color
    let accent: Color
    let buttonFill: Color
    let accentEdge: Color
    let accentSoft: Color

    static let cozy = ThemePalette(
        background: Color(light: 0xFFF4E6, dark: 0x1E1611),
        surface: Color(light: 0xFFFFFF, dark: 0x2A201A),
        border: Color(light: 0xF0D9BC, dark: 0x3D2F25),
        ink: Color(light: 0x3E2A1F, dark: 0xF7EBD8),
        inkSecondary: Color(light: 0x5C4A3D, dark: 0xCDBBA6),
        accent: Color(light: 0x23766D, dark: 0x4DB6A9),
        buttonFill: Color(hex: 0x23766D),
        accentEdge: Color(light: 0x174E48, dark: 0x0F3B36),
        accentSoft: Color(light: 0xD9EFEC, dark: 0x1C3A36)
    )

    static let forest = ThemePalette(
        background: Color(light: 0xEFF4E8, dark: 0x141B14),
        surface: Color(light: 0xFFFFFF, dark: 0x1F291F),
        border: Color(light: 0xD3E0C4, dark: 0x2F3D2E),
        ink: Color(light: 0x243324, dark: 0xEAF3E4),
        inkSecondary: Color(light: 0x465845, dark: 0xBACBB4),
        accent: Color(light: 0x3A6B35, dark: 0x8CC482),
        buttonFill: Color(hex: 0x3A6B35),
        accentEdge: Color(light: 0x234520, dark: 0x1B3418),
        accentSoft: Color(light: 0xDCEBD3, dark: 0x24381F)
    )

    static let ocean = ThemePalette(
        background: Color(light: 0xEAF3FA, dark: 0x0F1822),
        surface: Color(light: 0xFFFFFF, dark: 0x192633),
        border: Color(light: 0xC7DCEB, dark: 0x2A3B4C),
        ink: Color(light: 0x1B2E3F, dark: 0xE6F0F9),
        inkSecondary: Color(light: 0x43586B, dark: 0xB2C5D6),
        accent: Color(light: 0x1F6391, dark: 0x76B8E6),
        buttonFill: Color(hex: 0x1F6391),
        accentEdge: Color(light: 0x123F5E, dark: 0x0F3049),
        accentSoft: Color(light: 0xD6E8F5, dark: 0x1B3448)
    )

    static let blossom = ThemePalette(
        background: Color(light: 0xFDF0F3, dark: 0x20141A),
        surface: Color(light: 0xFFFFFF, dark: 0x2D1E26),
        border: Color(light: 0xF2D0DA, dark: 0x432D38),
        ink: Color(light: 0x3F2230, dark: 0xF9E8EE),
        inkSecondary: Color(light: 0x6B4556, dark: 0xD6B8C5),
        accent: Color(light: 0xA63A62, dark: 0xF08FB0),
        buttonFill: Color(hex: 0xA63A62),
        accentEdge: Color(light: 0x70223F, dark: 0x5A1B34),
        accentSoft: Color(light: 0xFADDE6, dark: 0x452433)
    )
}

extension AppTheme {
    var palette: ThemePalette {
        switch self {
        case .cozy: .cozy
        case .forest: .forest
        case .ocean: .ocean
        case .blossom: .blossom
        }
    }
}

/// The chosen theme. Observable, so every view that reads a `Theme` colour
/// redraws as soon as it changes.
@Observable
final class ThemeStore {
    static let shared = ThemeStore(defaults: launchDefaults)
    static let key = "appTheme"

    private(set) var theme: AppTheme

    @ObservationIgnored private let defaults: UserDefaults

    private static var launchDefaults: UserDefaults {
        #if DEBUG
        // UI tests always start from the default theme.
        if ProcessInfo.processInfo.arguments.contains("-uiTesting") {
            return UserDefaults(suiteName: "uiTesting.theme.\(UUID().uuidString)")!
        }
        #endif
        return WidgetStore.defaults
    }

    init(defaults: UserDefaults) {
        self.defaults = defaults
        theme = Self.stored(in: defaults)
    }

    func select(_ theme: AppTheme) {
        guard theme != self.theme else { return }
        self.theme = theme
        defaults.set(theme.rawValue, forKey: Self.key)
    }

    /// Picks up a change made by the app; widgets run in their own process.
    func reload() {
        let stored = Self.stored(in: defaults)
        if stored != theme { theme = stored }
    }

    private static func stored(in defaults: UserDefaults) -> AppTheme {
        defaults.string(forKey: key).flatMap(AppTheme.init(rawValue:)) ?? .cozy
    }
}
