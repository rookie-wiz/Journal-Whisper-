//
//  AppRouter.swift
//  Journal-Whisper
//
//  Holds a link opened from a widget or control until the journal is
//  unlocked and can act on it.
//

import Foundation
import Observation

@Observable
final class AppRouter {
    var pending: DeepLink?

    func open(_ url: URL) {
        if let link = DeepLink(url: url) { pending = link }
    }

    /// Returns the pending link once, then clears it.
    func take() -> DeepLink? {
        defer { pending = nil }
        return pending
    }
}
