//
//  DeepLink.swift
//  Journal-Whisper (shared with the widgets)
//
//  journalwhisper:// links that widgets and controls open. The app always
//  asks to unlock first; a link only says what to do once it's unlocked.
//

import Foundation

nonisolated enum DeepLink: Equatable, Hashable, Sendable {
    /// A new entry, optionally starting with a question to write under.
    case newEntry(prompt: String? = nil)
    /// A new entry from a template (its raw value).
    case template(String)
    case insights

    static let scheme = "journalwhisper"

    var url: URL {
        var components = URLComponents()
        components.scheme = Self.scheme
        switch self {
        case .newEntry(let prompt):
            components.host = "new"
            if let prompt, !prompt.isEmpty { components.queryItems = [URLQueryItem(name: "prompt", value: prompt)] }
        case .template(let id):
            components.host = "new"
            components.queryItems = [URLQueryItem(name: "template", value: id)]
        case .insights:
            components.host = "insights"
        }
        return components.url ?? URL(string: "\(Self.scheme)://new")!
    }

    init?(url: URL) {
        guard url.scheme == Self.scheme, let components = URLComponents(url: url, resolvingAgainstBaseURL: false) else { return nil }
        let items = components.queryItems ?? []
        func value(_ name: String) -> String? {
            items.first { $0.name == name }?.value.flatMap { $0.isEmpty ? nil : $0 }
        }
        switch components.host {
        case "new":
            if let template = value("template") {
                self = .template(template)
            } else {
                // Prompts come from our own widgets; cap the length anyway.
                self = .newEntry(prompt: value("prompt").map { String($0.prefix(200)) })
            }
        case "insights":
            self = .insights
        default:
            return nil
        }
    }
}
