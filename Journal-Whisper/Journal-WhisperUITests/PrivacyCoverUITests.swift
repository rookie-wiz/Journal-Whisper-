//
//  PrivacyCoverUITests.swift
//  Journal-WhisperUITests
//
//  The app switcher must never show the journal, including when a sheet is open.
//

import XCTest

final class PrivacyCoverUITests: XCTestCase {
    @MainActor
    func testOpenMoodSheetIsHiddenInAppSwitcher() throws {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launchArguments = ["-uiTesting", "-mockAI", "-seedActive", "0", "-seedDeleted", "0", "-seedShowcase"]
        app.launch()

        XCTAssertTrue(app.navigationBars["Journal"].waitForExistence(timeout: 10))
        app.entryRows.firstMatch.tap()
        XCTAssertTrue(app.buttons["moodChip"].waitForExistence(timeout: 5))
        app.buttons["moodChip"].tap()
        XCTAssertTrue(app.buttons["mood.calm"].waitForExistence(timeout: 5))

        // Swipe up and hold to open the app switcher.
        let springboard = XCUIApplication(bundleIdentifier: "com.apple.springboard")
        let bottom = springboard.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.999))
        let middle = springboard.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5))
        bottom.press(forDuration: 0.05, thenDragTo: middle, withVelocity: .slow, thenHoldForDuration: 1.5)
        sleep(1)

        // The sheet's own cover, not the root view's behind it.
        XCTAssertTrue(app.descendants(matching: .any)["sheetPrivacyCover"].firstMatch.waitForExistence(timeout: 5))

        let shot = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        shot.name = "App switcher with mood sheet open"
        shot.lifetime = .keepAlways
        add(shot)
    }
}
