//
//  ThemeAndOnboardingTests.swift
//  Journal-WhisperTests
//
//  Onboarding visibility and theme contrast.
//

import Foundation
import Testing
import SwiftData
import UIKit
import SwiftUI
@testable import Journal_Whisper

struct OnboardingTests {
    @Test func visibility() {
        // Real launches.
        #expect(Onboarding.shouldShow(completedBefore: false, finishedThisLaunch: false, arguments: []))
        #expect(!Onboarding.shouldShow(completedBefore: true, finishedThisLaunch: false, arguments: []))
        #expect(!Onboarding.shouldShow(completedBefore: false, finishedThisLaunch: true, arguments: []))
        // UI tests: skipped unless asked for, and then shown regardless of the stored flag.
        #expect(!Onboarding.shouldShow(completedBefore: false, finishedThisLaunch: false, arguments: ["-uiTesting"]))
        #expect(Onboarding.shouldShow(completedBefore: true, finishedThisLaunch: false, arguments: ["-uiTesting", "-showOnboarding"]))
        #expect(!Onboarding.shouldShow(completedBefore: true, finishedThisLaunch: true, arguments: ["-uiTesting", "-showOnboarding"]))
    }
}

@MainActor
struct ThemeContrastTests {
    @Test(arguments: AppTheme.allCases, [false, true])
    func warningTextIsReadable(theme: AppTheme, dark: Bool) {
        #expect(contrast(Theme.warning, theme.palette.background, dark: dark) >= 4.5)
    }

    /// WCAG relative-luminance contrast between two colours in one appearance.
    private func contrast(_ a: Color, _ b: Color, dark: Bool) -> Double {
        let traits = UITraitCollection(userInterfaceStyle: dark ? .dark : .light)
        func luminance(_ color: Color) -> Double {
            var r: CGFloat = 0, g: CGFloat = 0, bl: CGFloat = 0, alpha: CGFloat = 0
            UIColor(color).resolvedColor(with: traits).getRed(&r, green: &g, blue: &bl, alpha: &alpha)
            func channel(_ c: CGFloat) -> Double {
                let c = Double(c)
                return c <= 0.03928 ? c / 12.92 : pow((c + 0.055) / 1.055, 2.4)
            }
            return 0.2126 * channel(r) + 0.7152 * channel(g) + 0.0722 * channel(bl)
        }
        let (l1, l2) = (luminance(a), luminance(b))
        return (max(l1, l2) + 0.05) / (min(l1, l2) + 0.05)
    }

    @Test(arguments: AppTheme.allCases, [false, true])
    func textPairsMeetAA(theme: AppTheme, dark: Bool) {
        let colors = theme.palette
        for (fg, bg, name) in [
            (colors.ink, colors.background, "ink on background"),
            (colors.inkSecondary, colors.background, "secondary on background"),
            (colors.ink, colors.surface, "ink on surface"),
            (colors.inkSecondary, colors.surface, "secondary on surface"),
            (colors.ink, colors.accentSoft, "ink on soft accent"),
            (colors.accent, colors.background, "tint on background"),
            (colors.accent, colors.surface, "tint on surface"),
            (colors.accent, colors.accentSoft, "tint on soft accent"),
            (Color.white, colors.buttonFill, "button text"),
        ] {
            #expect(contrast(fg, bg, dark: dark) >= 4.5, "\(theme) \(name) in \(dark ? "dark" : "light"): \(contrast(fg, bg, dark: dark))")
        }
    }
}
