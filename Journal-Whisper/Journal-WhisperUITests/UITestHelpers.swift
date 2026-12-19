//
//  UITestHelpers.swift
//  Journal-WhisperUITests
//

import XCTest

extension XCUIApplication {
    /// Opens a screen from Settings, starting on the journal.
    func openFromSettings(_ title: String) {
        navigationBars["Journal"].buttons["Settings"].tap()
        XCTAssertTrue(navigationBars["Settings"].waitForExistence(timeout: 5))
        let row = buttons[title]
        for _ in 0..<3 where !(row.exists && row.isHittable) { swipeUp() }
        row.tap()
        XCTAssertTrue(navigationBars[title].waitForExistence(timeout: 5))
    }

    /// From a screen opened with `openFromSettings` back to the journal.
    func backToJournalThroughSettings() {
        navigationBars.buttons.element(boundBy: 0).tap()
        XCTAssertTrue(navigationBars["Settings"].waitForExistence(timeout: 5))
        navigationBars.buttons.element(boundBy: 0).tap()
        XCTAssertTrue(navigationBars["Journal"].waitForExistence(timeout: 5))
    }

    /// Journal entry rows, excluding the Today card at the top of the list.
    var entryRows: XCUIElementQuery { cells.containing(.any, identifier: "entryRow") }
}
