//
//  Journal_WhisperApp.swift
//  Journal-Whisper
//
//  Created by shubh on 02/11/26.
//

import SwiftUI
import SwiftData

@main
struct Journal_WhisperApp: App {
    @State private var appLock = AppLock()
    @State private var profile: UserProfile = {
        #if DEBUG
        if ProcessInfo.processInfo.arguments.contains("-uiTesting") {
            return UserProfile(defaults: UserDefaults(suiteName: "uiTesting.\(UUID().uuidString)")!)
        }
        #endif
        return UserProfile()
    }()
    @State private var router = AppRouter()

    /// Built once per launch; views read it from the environment.
    private let reflectionEngine: any ReflectionEngine = {
        #if DEBUG
        ReflectionEngineFactory.makeForLaunch()
        #else
        ReflectionEngineFactory.makeDefault()
        #endif
    }()

    private let summaryEngine: any SummaryEngine = {
        #if DEBUG
        SummaryEngineFactory.makeForLaunch()
        #else
        SummaryEngineFactory.makeDefault()
        #endif
    }()

    var sharedModelContainer: ModelContainer = {
        #if DEBUG
        let inMemory = ProcessInfo.processInfo.arguments.contains("-uiTesting")
        #else
        let inMemory = false
        #endif

        do {
            let container = try ModelContainer.journal(inMemory: inMemory)
            #if DEBUG
            DebugSeed.apply(to: container)
            #endif
            return container
        } catch {
            fatalError("Could not create ModelContainer: \(error)")
        }
    }()

    init() {
        #if DEBUG
        DebugSeed.redirectLogIfRequested()
        #endif
        // Badges were replaced by the growing lantern in 1.1; drop what 1.0 stored.
        UserDefaults.standard.removeObject(forKey: "earnedMilestones")
    }

    var body: some Scene {
        WindowGroup {
            ContentView()
                .environment(appLock)
                .environment(profile)
                .environment(router)
                .onOpenURL { router.open($0) }
                .environment(\.reflectionEngine, reflectionEngine)
                .environment(\.summaryEngine, summaryEngine)
        }
        .modelContainer(sharedModelContainer)
    }
}
