//
//  OnboardingUITests.swift
//  Journal-WhisperUITests
//
//  First-run onboarding, and the lantern's first reaction.
//

import XCTest

final class OnboardingUITests: XCTestCase {
    private var app: XCUIApplication!

    override func setUpWithError() throws {
        continueAfterFailure = false
    }

    private func screenshot(_ name: String) {
        let attachment = XCTAttachment(screenshot: app.screenshot())
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)
    }

    @MainActor
    func testPersonalizedPagesThenJournal() throws {
        app = XCUIApplication()
        app.launchArguments = ["-uiTesting", "-mockAI", "-showOnboarding", "-seedActive", "0", "-seedDeleted", "0"]
        app.launch()

        let next = app.buttons["onboardingNext"]
        XCTAssertTrue(app.staticTexts["Your pages stay with you"].waitForExistence(timeout: 10))
        screenshot("Onboarding 1")
        next.tap()

        XCTAssertTrue(app.staticTexts["Let's get to know each other"].waitForExistence(timeout: 5))
        let name = app.textFields["onboardingName"]
        name.tap()
        name.typeText("Sam")
        XCTAssertTrue(app.staticTexts["Lovely to meet you, Sam!"].waitForExistence(timeout: 5))
        app.buttons["Ember"].tap()
        screenshot("Onboarding 2")
        next.tap()

        XCTAssertTrue(app.staticTexts["What brings you here?"].waitForExistence(timeout: 5))
        let gratitude = app.buttons["goal-gratitude"]
        gratitude.tap()
        XCTAssertTrue(gratitude.isSelected)
        screenshot("Onboarding 3")
        next.tap()

        XCTAssertTrue(app.staticTexts["A gentle helper, on your iPhone"].waitForExistence(timeout: 5))
        let moods = app.buttons["helper-moodSuggestions"]
        XCTAssertTrue(moods.isSelected)
        moods.tap()
        XCTAssertFalse(moods.isSelected)
        screenshot("Onboarding 4")
        next.tap()

        XCTAssertTrue(app.staticTexts["When do you like to write?"].waitForExistence(timeout: 5))
        app.buttons["time-morning"].tap()
        screenshot("Onboarding 5")
        next.tap()

        XCTAssertTrue(app.staticTexts["Your lantern grows with you"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.staticTexts["I'm Ember. Ready when you are, Sam!"].exists)
        XCTAssertEqual(next.label, "Let's go")
        screenshot("Onboarding 6")
        next.tap()

        // Lock screen asks to unlock (skipped in UI tests), then the personalized journal.
        XCTAssertTrue(app.navigationBars["Journal"].waitForExistence(timeout: 10))
        let greeting = app.staticTexts.matching(identifier: "greeting").firstMatch
        XCTAssertTrue(greeting.waitForExistence(timeout: 5))
        XCTAssertTrue(greeting.label.contains("Sam"), greeting.label)
        XCTAssertTrue(app.staticTexts["dailyPrompt"].exists)
        screenshot("Personalized journal")
    }

    @MainActor
    func testTemplateEntryIsDiscardedIfUntouched() throws {
        app = XCUIApplication()
        app.launchArguments = ["-uiTesting", "-mockAI", "-seedActive", "0", "-seedDeleted", "0"]
        app.launch()
        XCTAssertTrue(app.navigationBars["Journal"].waitForExistence(timeout: 10))

        app.buttons["template-gratitude"].tap()
        let text = app.descendants(matching: .any)["entryText"].firstMatch
        XCTAssertTrue(text.waitForExistence(timeout: 5))
        XCTAssertTrue((text.value as? String ?? "").contains("Three good things"))
        app.navigationBars.buttons.element(boundBy: 0).tap()
        XCTAssertTrue(app.staticTexts["No Entries Yet"].waitForExistence(timeout: 5))

        app.buttons["writeAboutPrompt"].tap()
        XCTAssertTrue(text.waitForExistence(timeout: 5))
        text.typeText("A walk in the sun.")
        app.navigationBars.buttons.element(boundBy: 0).tap()
        XCTAssertTrue(app.entryRows.firstMatch.waitForExistence(timeout: 5))
        XCTAssertEqual(app.entryRows.count, 1)
    }

    @MainActor
    func testSkip() throws {
        app = XCUIApplication()
        app.launchArguments = ["-uiTesting", "-mockAI", "-showOnboarding", "-seedActive", "0", "-seedDeleted", "0"]
        app.launch()
        XCTAssertTrue(app.buttons["onboardingSkip"].waitForExistence(timeout: 10))
        app.buttons["onboardingSkip"].tap()
        XCTAssertTrue(app.navigationBars["Journal"].waitForExistence(timeout: 10))
    }

    @MainActor
    func testLanternReactsToFirstEntryAndShowsInInsights() throws {
        app = XCUIApplication()
        app.launchArguments = ["-uiTesting", "-mockAI", "-seedActive", "0", "-seedDeleted", "0"]
        app.launch()
        XCTAssertTrue(app.navigationBars["Journal"].waitForExistence(timeout: 10))

        app.buttons["New Entry"].firstMatch.tap()
        let text = app.descendants(matching: .any)["entryText"].firstMatch
        XCTAssertTrue(text.waitForExistence(timeout: 5))
        text.typeText("First page in my new journal.")
        // No reaction while still writing.
        XCTAssertFalse(app.descendants(matching: .any)["lanternToast"].firstMatch.exists)
        app.navigationBars.buttons.element(boundBy: 0).tap()

        let toast = app.descendants(matching: .any)["lanternToast"].firstMatch
        XCTAssertTrue(toast.waitForExistence(timeout: 5))
        XCTAssertTrue(toast.label.contains("glowing"), toast.label)
        screenshot("Lantern reaction")

        app.buttons["Insights"].tap()
        let card = app.descendants(matching: .any)["companionCard"].firstMatch
        XCTAssertTrue(card.waitForExistence(timeout: 5))
        XCTAssertTrue(card.label.contains("Spark"), card.label)
        XCTAssertTrue(card.label.contains("2 more writing days"), card.label)
        screenshot("Insights companion")
    }

    @MainActor
    func testLanternOpensFullScreenAndGrows() throws {
        app = XCUIApplication()
        app.launchArguments = ["-uiTesting", "-mockAI", "-seedActive", "0", "-seedDeleted", "0", "-seedShowcase"]
        app.launch()
        XCTAssertTrue(app.navigationBars["Journal"].waitForExistence(timeout: 10))

        app.buttons["openLantern"].tap()
        let screen = app.descendants(matching: .any)["lanternScreen"].firstMatch
        XCTAssertTrue(screen.waitForExistence(timeout: 5))
        screenshot("Lantern full screen, growing")
        sleep(5)   // let it grow to its stage
        screenshot("Lantern full screen, grown")

        app.buttons["lanternScreenDone"].tap()
        XCTAssertTrue(app.navigationBars["Journal"].waitForExistence(timeout: 5))

        // From the Insights card too.
        app.buttons["Insights"].tap()
        let card = app.descendants(matching: .any)["companionCard"].firstMatch
        XCTAssertTrue(card.waitForExistence(timeout: 5))
        card.tap()
        XCTAssertTrue(screen.waitForExistence(timeout: 5))
        app.buttons["lanternScreenClose"].tap()
        XCTAssertTrue(app.navigationBars["Insights"].waitForExistence(timeout: 5))
    }
}
