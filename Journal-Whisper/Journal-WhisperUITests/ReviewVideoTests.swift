//
//  ReviewVideoTests.swift
//  Journal-WhisperUITests
//
//  A slow walkthrough of the app to film on a real iPhone for App Review.
//  It uses sample entries (-seedShowcase) in a temporary store, and the real AI
//  engines, so it shows what this iPhone actually does. Start the recording at
//  "TOUR READY" and stop it at "TOUR DONE".
//

import XCTest

final class ReviewVideoTests: XCTestCase {
    private var app: XCUIApplication!

    private func marker(_ text: String) { XCTContext.runActivity(named: text) { _ in } }
    private func pause(_ seconds: TimeInterval = 2) { Thread.sleep(forTimeInterval: seconds) }
    private func element(_ id: String) -> XCUIElement { app.descendants(matching: .any)[id].firstMatch }
    private func back() { app.navigationBars.buttons.element(boundBy: 0).tap() }

    @MainActor
    func testReviewWalkthrough() throws {
        continueAfterFailure = false
        try XCTSkipUnless(ProcessInfo.processInfo.environment["REVIEW_VIDEO"] == "1", "Only runs when filming.")
        app = XCUIApplication()
        app.launchArguments = ["-uiTesting", "-showOnboarding",
                               "-seedActive", "0", "-seedDeleted", "0", "-seedShowcase"]
        app.launch()

        // Onboarding.
        let next = app.buttons["onboardingNext"]
        XCTAssertTrue(app.staticTexts["Your pages stay with you"].waitForExistence(timeout: 15))
        marker("TOUR READY")
        pause(10)
        next.tap()
        let name = app.textFields["onboardingName"]
        XCTAssertTrue(name.waitForExistence(timeout: 5))
        name.tap()
        name.typeText("Maya")
        app.buttons["Ember"].tap()
        pause()
        next.tap()
        XCTAssertTrue(app.staticTexts["What brings you here?"].waitForExistence(timeout: 5))
        app.buttons["goal-gratitude"].tap()
        pause()
        next.tap()
        XCTAssertTrue(app.staticTexts["A gentle helper, on your iPhone"].waitForExistence(timeout: 5))
        pause(3)
        next.tap()
        XCTAssertTrue(app.staticTexts["When do you like to write?"].waitForExistence(timeout: 5))
        app.buttons["time-evening"].tap()
        pause()
        next.tap()
        XCTAssertTrue(app.staticTexts["Your lantern grows with you"].waitForExistence(timeout: 5))
        pause(3)
        next.tap()

        // The journal, and a new entry with a suggested mood and questions.
        XCTAssertTrue(app.navigationBars["Journal"].waitForExistence(timeout: 10))
        pause(5)
        app.buttons["New Entry"].firstMatch.tap()
        let text = element("entryText")
        XCTAssertTrue(text.waitForExistence(timeout: 5))
        text.typeText("Spent a calm, peaceful afternoon at the library and then walked home the long way. "
                      + "I felt relaxed and finally had time to think about the week and what comes next.")
        pause(6)
        app.buttons["Done"].firstMatch.tap()
        app.buttons["reflectButton"].tap()
        let prompt = app.buttons["reflectionPrompt"].firstMatch
        XCTAssertTrue(prompt.waitForExistence(timeout: 30))
        pause(4)
        prompt.tap()
        pause()
        if app.buttons["Done"].firstMatch.exists { app.buttons["Done"].firstMatch.tap() }
        app.buttons["moodChip"].tap()
        XCTAssertTrue(app.buttons["mood.calm"].waitForExistence(timeout: 5))
        pause()
        app.buttons["mood.content"].tap()
        pause()
        app.buttons["Done"].firstMatch.tap()
        pause()
        back()
        XCTAssertTrue(app.navigationBars["Journal"].waitForExistence(timeout: 5))
        pause(7)   // lantern and badge

        // Insights, down to the badges and keepsakes.
        app.buttons["Insights"].tap()
        XCTAssertTrue(app.navigationBars["Insights"].waitForExistence(timeout: 5))
        pause(4)
        for _ in 0..<4 {
            app.swipeUp(velocity: .slow)
            pause()
        }
        back()

        // Themes.
        XCTAssertTrue(app.navigationBars["Journal"].waitForExistence(timeout: 5))
        app.buttons["Settings"].tap()
        XCTAssertTrue(app.navigationBars["Settings"].waitForExistence(timeout: 5))
        pause()
        for theme in ["forest", "ocean", "blossom", "cozy"] {
            app.buttons["theme-\(theme)"].tap()
            pause(1.5)
        }
        back()

        // Help in a crisis, then privacy, AI status and deleting data.
        app.openFromSettings("Get Support")
        pause(4)
        app.backToJournalThroughSettings()
        app.openFromSettings("About & Privacy")
        pause(4)
        element("privacyPolicyLink").tap()
        XCTAssertTrue(element("privacyPolicy").waitForExistence(timeout: 5))
        pause(2)
        app.swipeUp(velocity: .slow)
        pause(2)
        back()
        let delete = element("deleteAllData")
        for _ in 0..<3 where !(delete.exists && delete.isHittable) { app.swipeUp() }
        delete.tap()
        XCTAssertTrue(app.buttons["Delete Everything"].waitForExistence(timeout: 5))
        pause(3)
        app.buttons["Delete Everything"].tap()   // sample entries only
        XCTAssertTrue(app.staticTexts["All journal data has been deleted."].waitForExistence(timeout: 5))
        pause(2)
        app.backToJournalThroughSettings()
        pause(3)
        marker("TOUR DONE")
        pause(10)
    }
}
