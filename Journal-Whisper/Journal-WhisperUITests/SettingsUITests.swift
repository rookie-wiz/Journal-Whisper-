//
//  SettingsUITests.swift
//  Journal-WhisperUITests
//
//  Themes, app icons and the badge shelf.
//

import XCTest

final class SettingsUITests: XCTestCase {
    private var app: XCUIApplication!

    override func setUpWithError() throws {
        continueAfterFailure = false
    }

    private func launch(_ extra: [String] = []) {
        app = XCUIApplication()
        app.launchArguments = ["-uiTesting", "-mockAI", "-seedActive", "0", "-seedDeleted", "0"] + extra
        app.launch()
        XCTAssertTrue(app.navigationBars["Journal"].waitForExistence(timeout: 10))
    }

    private func screenshot(_ name: String) {
        sleep(1)
        let attachment = XCTAttachment(screenshot: app.screenshot())
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)
    }

    @MainActor
    func testThemesApplyStraightAway() throws {
        launch(["-seedWeek"])
        for theme in ["forest", "ocean", "blossom"] {
            app.buttons["Settings"].tap()
            XCTAssertTrue(app.navigationBars["Settings"].waitForExistence(timeout: 5))
            let button = app.buttons["theme-\(theme)"]
            button.tap()
            XCTAssertTrue(button.isSelected)
            XCTAssertFalse(app.buttons["theme-cozy"].isSelected)
            screenshot("Settings \(theme)")
            app.navigationBars.buttons.element(boundBy: 0).tap()
            XCTAssertTrue(app.navigationBars["Journal"].waitForExistence(timeout: 5))
            screenshot("Journal \(theme)")
        }
        app.buttons["Insights"].tap()
        screenshot("Insights blossom")
    }

    @MainActor
    func testAppIconChanges() throws {
        launch()
        app.buttons["Settings"].tap()
        for icon in ["icon-ocean", "icon-cozy"] {
            let button = app.buttons[icon]
            XCTAssertTrue(button.waitForExistence(timeout: 5))
            button.tap()
            // iOS confirms the change itself.
            let springboard = XCUIApplication(bundleIdentifier: "com.apple.springboard")
            let ok = springboard.alerts.buttons["OK"].firstMatch
            if ok.waitForExistence(timeout: 5) { ok.tap() }
            expectation(for: NSPredicate(format: "isSelected == true"), evaluatedWith: button)
            waitForExpectations(timeout: 5)
            XCTAssertFalse(app.alerts["Couldn't change the icon"].exists)
        }
    }

    @MainActor
    func testProgressBadgesAndKeepsakes() throws {
        launch(["-seedWeek"])   // 9 entries on 8 days, longest streak 5
        app.buttons["Insights"].tap()
        XCTAssertTrue(app.navigationBars["Insights"].waitForExistence(timeout: 5))
        let badgeBar = app.descendants(matching: .any)["progress-badge"].firstMatch
        XCTAssertTrue(badgeBar.waitForExistence(timeout: 5))
        XCTAssertEqual(badgeBar.value as? String, "9 of 10")
        screenshot("Insights top")

        let earned = app.buttons["badge-threeDays"]
        // The shelf only builds the rows on screen.
        let notYet = app.buttons["badge-sevenDays"]
        for _ in 0..<6 where !(notYet.exists && notYet.isHittable) { app.swipeUp(velocity: .slow) }
        XCTAssertEqual(earned.value as? String, "Earned")
        XCTAssertEqual(notYet.value as? String, "Not yet")
        earned.tap()
        XCTAssertEqual(app.staticTexts["badgeDetail"].label, "Write three days in a row.")
        app.swipeUp()
        XCTAssertTrue(app.staticTexts["keepsakeHint"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.staticTexts["keepsakeHint"].label.hasPrefix("2 more writing days"), app.staticTexts["keepsakeHint"].label)
        screenshot("Badges and keepsakes")
    }

    @MainActor
    func testBadgesCanBeTurnedOff() throws {
        launch(["-seedWeek"])
        app.buttons["Settings"].tap()
        app.buttons["Personalize"].tap()
        let toggle = app.switches["feature-progress"]
        for _ in 0..<4 where !toggle.isHittable { app.swipeUp() }
        toggle.switches.firstMatch.tap()
        XCTAssertEqual(toggle.value as? String, "0")
        app.navigationBars.buttons.element(boundBy: 0).tap()
        app.navigationBars.buttons.element(boundBy: 0).tap()
        app.buttons["Insights"].tap()
        XCTAssertTrue(app.staticTexts["currentStreak"].waitForExistence(timeout: 5))
        XCTAssertFalse(app.buttons["badge-threeDays"].exists)
        XCTAssertFalse(app.descendants(matching: .any)["progress-week"].exists)
    }

    @MainActor
    func testFirstEntryEarnsABadge() throws {
        launch()
        app.buttons["New Entry"].firstMatch.tap()
        let text = app.descendants(matching: .any)["entryText"].firstMatch
        XCTAssertTrue(text.waitForExistence(timeout: 5))
        text.typeText("A quiet, good day.")
        app.navigationBars.buttons.element(boundBy: 0).tap()
        // After the lantern's own reaction.
        XCTAssertTrue(app.descendants(matching: .any)["badgeToast"].waitForExistence(timeout: 12))
        screenshot("Badge toast")
    }
}
