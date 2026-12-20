//
//  AppStoreScreenshotTests.swift
//  Journal-WhisperUITests
//
//  Captures App Store screenshots with realistic sample data (-seedShowcase)
//  and the mock AI. Screenshots are kept as test attachments; export them
//  from the .xcresult bundle.
//

import XCTest

final class AppStoreScreenshotTests: XCTestCase {
    private var app: XCUIApplication!

    override func setUpWithError() throws {
        continueAfterFailure = false
    }

    private func screenshot(_ name: String) {
        sleep(1)   // let animations settle
        let attachment = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)
    }

    @MainActor
    func testCaptureAppStoreScreenshots() throws {
        app = XCUIApplication()
        app.launchArguments = ["-uiTesting", "-mockAI", "-showOnboarding",
                               "-seedActive", "0", "-seedDeleted", "0", "-seedShowcase"]
        app.launch()

        // Onboarding: personalise with a name and lantern. Not captured, because
        // App Store screenshots must show the app in use (Guideline 2.3.3).
        let next = app.buttons["onboardingNext"]
        XCTAssertTrue(app.staticTexts["Your pages stay with you"].waitForExistence(timeout: 10))
        next.tap()

        let name = app.textFields["onboardingName"]
        XCTAssertTrue(name.waitForExistence(timeout: 5))
        name.tap()
        name.typeText("Maya")
        app.buttons["Ember"].tap()
        next.tap()

        XCTAssertTrue(app.staticTexts["What brings you here?"].waitForExistence(timeout: 5))
        app.buttons["goal-gratitude"].tap()
        next.tap()
        XCTAssertTrue(app.staticTexts["A gentle helper, on your iPhone"].waitForExistence(timeout: 5))
        next.tap()
        XCTAssertTrue(app.staticTexts["When do you like to write?"].waitForExistence(timeout: 5))
        app.buttons["time-evening"].tap()
        next.tap()

        XCTAssertTrue(app.staticTexts["Your lantern grows with you"].waitForExistence(timeout: 5))
        next.tap()

        // The personalised journal with the Today card.
        XCTAssertTrue(app.navigationBars["Journal"].waitForExistence(timeout: 10))
        sleep(5)   // let any lantern reaction pass
        screenshot("01 Journal")

        // A new entry with on-device reflection prompts.
        app.buttons["New Entry"].firstMatch.tap()
        let text = app.descendants(matching: .any)["entryText"].firstMatch
        XCTAssertTrue(text.waitForExistence(timeout: 5))
        text.typeText("Spent the afternoon at the library and then walked home the long way. "
                      + "The streets were quiet and I finally had time to think about the week and what comes next.")
        let chip = app.buttons["moodChip"]
        expectation(for: NSPredicate(format: "label BEGINSWITH 'Mood:'"), evaluatedWith: chip)
        waitForExpectations(timeout: 10)
        app.buttons["Done"].firstMatch.tap()
        app.buttons["reflectButton"].tap()
        XCTAssertTrue(app.buttons["reflectionPrompt"].firstMatch.waitForExistence(timeout: 5))
        screenshot("02 Reflection prompts")
        app.buttons["Close Prompts"].tap()

        // Mood picker.
        chip.tap()
        XCTAssertTrue(app.buttons["mood.calm"].waitForExistence(timeout: 5))
        screenshot("03 Mood")
        app.buttons["mood.calm"].tap()
        app.buttons["Done"].firstMatch.tap()

        // Back to the journal, then Insights and the weekly summary.
        app.navigationBars.buttons.element(boundBy: 0).tap()
        XCTAssertTrue(app.navigationBars["Journal"].waitForExistence(timeout: 5))
        app.buttons["Insights"].tap()
        XCTAssertTrue(app.navigationBars["Insights"].waitForExistence(timeout: 5))
        screenshot("04 Insights")

        // Scroll down to the weekly summary and mood charts.
        let chart = app.descendants(matching: .any)["moodFrequencyChart"].firstMatch
        app.swipeUp()
        for _ in 0..<5 where !(chart.exists && chart.isHittable) { app.swipeUp() }
        screenshot("05 Weekly summary")

        // Settings with the themes and app icons.
        app.navigationBars.buttons.element(boundBy: 0).tap()
        XCTAssertTrue(app.navigationBars["Journal"].waitForExistence(timeout: 5))
        app.buttons["Settings"].tap()
        XCTAssertTrue(app.navigationBars["Settings"].waitForExistence(timeout: 5))
        app.buttons["theme-forest"].tap()
        screenshot("06 Settings")
    }
}
