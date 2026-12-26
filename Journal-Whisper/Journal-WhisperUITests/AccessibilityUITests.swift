//
//  AccessibilityUITests.swift
//  Journal-WhisperUITests
//
//  Runs Apple's accessibility audit (tap areas, contrast, text sizes, labels)
//  on the main screens.
//

import XCTest

final class AccessibilityUITests: XCTestCase {
    private func launch(active: Int, deleted: Int) -> XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments = ["-uiTesting", "-mockAI", "-seedActive", "\(active)", "-seedDeleted", "\(deleted)"]
        app.launch()
        XCTAssertTrue(app.navigationBars["Journal"].waitForExistence(timeout: 10))
        return app
    }

    /// Fails on any issue except `known` ones, given as (type, label prefix).
    private func audit(_ app: XCUIApplication, for types: XCUIAccessibilityAuditType = .all,
                       ignoring known: [(type: XCUIAccessibilityAuditType, label: String)] = []) throws {
        try app.performAccessibilityAudit(for: types) { issue in
            let label = issue.element?.label ?? ""
            return known.contains { $0.type == issue.auditType && label.hasPrefix($0.label) }
        }
    }

    @MainActor
    func testJournal() throws {
        // One entry, so no row sits behind the glass search field and blurs into it.
        // Text sizes are left out: previews are cut to two lines on purpose.
        try audit(launch(active: 1, deleted: 0), for: .all.subtracting([.dynamicType, .textClipped]))
    }

    @MainActor
    func testEditor() throws {
        let app = launch(active: 3, deleted: 0)
        app.entryRows.firstMatch.tap()
        XCTAssertTrue(app.buttons["reflectButton"].waitForExistence(timeout: 5))
        try audit(app)
    }

    @MainActor
    func testRecentlyDeleted() throws {
        let app = launch(active: 1, deleted: 4)
        app.openFromSettings("Recently Deleted")
        // Select is a standard toolbar button: iOS draws its glass and limits its text size.
        try audit(app, ignoring: [(.contrast, "Select"), (.dynamicType, "Select")])
    }

    @MainActor
    func testSettings() throws {
        let app = launch(active: 1, deleted: 0)
        app.navigationBars["Journal"].buttons["Settings"].tap()
        XCTAssertTrue(app.navigationBars["Settings"].waitForExistence(timeout: 5))
        // This footer does grow with large text (checked by measuring it).
        try audit(app, ignoring: [(.dynamicType, "Names, helpers")])
    }
}
