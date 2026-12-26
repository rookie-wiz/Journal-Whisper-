//
//  RecycleBinUITests.swift
//  Journal-WhisperUITests
//
//  Exercises swipe-to-delete, Recently Deleted, restore, permanent delete and
//  empty-bin against an in-memory store seeded by DebugSeed.
//

import XCTest

final class RecycleBinUITests: XCTestCase {
    private var app: XCUIApplication!

    override func setUpWithError() throws {
        continueAfterFailure = false
    }

    private func launch(active: Int, deleted: Int) {
        app = XCUIApplication()
        app.launchArguments = ["-uiTesting", "-mockAI", "-logToFile",
                               "-seedActive", "\(active)", "-seedDeleted", "\(deleted)"]
        app.launch()
        // Simulator has no passcode, so the app unlocks itself.
        XCTAssertTrue(app.navigationBars["Journal"].waitForExistence(timeout: 10))
    }

    private func openRecycleBin() {
        app.openFromSettings("Recently Deleted")
    }

    /// Rows in Recently Deleted. Each is one item labelled "title, preview, date".
    private var deletedEntries: XCUIElementQuery {
        app.descendants(matching: .any).matching(identifier: "deletedEntry")
    }

    private func deletedEntry(_ label: String) -> XCUIElement {
        deletedEntries.matching(NSPredicate(format: "label == %@ OR label BEGINSWITH %@", label, label + ",")).firstMatch
    }

    private func timed(_ label: String, _ block: () -> Void) {
        let start = Date()
        block()
        print(String(format: "⏱ %@: %.2fs", label, Date().timeIntervalSince(start)))
    }

    @MainActor
    func testRecycleBinFlow() throws {
        launch(active: 50, deleted: 300)

        // Swipe left on a journal entry → confirmation → moved to bin.
        let first = app.entryRows.firstMatch
        let firstLabel = first.staticTexts.firstMatch.label
        timed("swipe-delete journal entry") {
            first.swipeLeft()
            XCTAssertTrue(app.buttons["Delete"].firstMatch.waitForExistence(timeout: 3))
            app.buttons["Delete"].firstMatch.tap()
            XCTAssertTrue(app.buttons["confirmDelete"].firstMatch.waitForExistence(timeout: 5))
            app.buttons["confirmDelete"].firstMatch.tap()
            XCTAssertFalse(app.staticTexts[firstLabel].waitForExistence(timeout: 1))
        }

        timed("open bin (301 entries)") { openRecycleBin() }
        XCTAssertTrue(deletedEntry(firstLabel).exists, "Deleted entry should appear in the bin")

        timed("scroll bin") {
            for _ in 0..<6 { app.swipeUp(velocity: .fast) }
            for _ in 0..<6 { app.swipeDown(velocity: .fast) }
        }

        // Restore (swipe right).
        let binRow = deletedEntry(firstLabel)
        // Flicks travel less far on a real iPhone, and a row under the navigation
        // bar still counts as hittable, but swiping there goes back instead.
        let bar = app.navigationBars["Recently Deleted"]
        func isClearOfBar() -> Bool { binRow.exists && binRow.frame.minY >= bar.frame.maxY }
        for _ in 0..<10 where !isClearOfBar() { app.swipeDown(velocity: .fast) }
        XCTAssertTrue(isClearOfBar(), "The deleted entry should be back on screen")
        timed("restore") {
            binRow.swipeRight()
            app.buttons["Restore"].firstMatch.tap()
            XCTAssertFalse(deletedEntry(firstLabel).waitForExistence(timeout: 1))
        }

        // Permanent delete of one entry (auth auto-passes with no passcode).
        let victim = try XCTUnwrap(deletedEntries.allElementsBoundByIndex.first { $0.frame.minY >= bar.frame.maxY })
        let victimLabel = victim.label
        timed("permanent delete one") {
            victim.swipeLeft()
            XCTAssertTrue(app.buttons["Delete"].firstMatch.waitForExistence(timeout: 3))
            app.buttons["Delete"].firstMatch.tap()
            XCTAssertTrue(app.buttons["confirmDelete"].firstMatch.waitForExistence(timeout: 5))
            app.buttons["confirmDelete"].firstMatch.tap()
            let gone = NSPredicate(format: "exists == false")
            expectation(for: gone, evaluatedWith: deletedEntry(victimLabel))
            waitForExpectations(timeout: 5)
        }

        // Empty the bin with Select All.
        timed("empty bin (299 entries)") {
            app.buttons["Select"].tap()
            app.buttons["Select All"].tap()
            app.buttons["Delete Selected"].tap()
            XCTAssertTrue(app.buttons["confirmDelete"].firstMatch.waitForExistence(timeout: 5))
            app.buttons["confirmDelete"].firstMatch.tap()
            XCTAssertTrue(app.staticTexts["No Recently Deleted Entries"].waitForExistence(timeout: 15))
        }

        // Back to the journal: restored entry is there.
        timed("back to journal") {
            app.backToJournalThroughSettings()
        }
        XCTAssertTrue(app.staticTexts[firstLabel].exists, "Restored entry should be back in the journal")
    }

    @MainActor
    func testRowMenuAndSelectingSome() throws {
        launch(active: 1, deleted: 4)
        openRecycleBin()
        let rows = app.buttons.matching(identifier: "More")
        XCTAssertEqual(rows.count, 4)

        // The popup sits by the entry it's about, and cancelling keeps the entry.
        let last = rows.element(boundBy: 3)
        last.tap()
        app.buttons["Delete"].firstMatch.tap()
        assertPopup(isNear: last)
        attachScreenshot("bin-confirm")
        app.buttons["cancelDelete"].firstMatch.tap()
        XCTAssertTrue(app.buttons["confirmDelete"].firstMatch.waitForNonExistence(timeout: 5))
        XCTAssertEqual(rows.count, 4)

        // Restore one from its menu.
        rows.firstMatch.tap()
        app.buttons["Restore"].firstMatch.tap()
        expectation(for: NSPredicate(format: "count == 3"), evaluatedWith: rows)
        waitForExpectations(timeout: 5)

        // Select one of the three and restore only that one.
        app.buttons["Select"].tap()
        XCTAssertTrue(app.navigationBars["Select Entries"].waitForExistence(timeout: 5))
        XCTAssertFalse(app.buttons["Restore Selected"].isEnabled, "Nothing selected yet")
        app.cells.element(boundBy: app.cells.count - 1).tap()
        XCTAssertTrue(app.buttons["Restore Selected"].isEnabled)
        app.buttons["Delete Selected"].tap()
        XCTAssertTrue(app.buttons["cancelDelete"].firstMatch.waitForExistence(timeout: 5))
        attachScreenshot("bin-select")
        app.buttons["cancelDelete"].firstMatch.tap()
        XCTAssertTrue(app.buttons["confirmDelete"].firstMatch.waitForNonExistence(timeout: 5))
        app.buttons["Restore Selected"].tap()
        XCTAssertTrue(app.navigationBars["Recently Deleted"].waitForExistence(timeout: 5))
        expectation(for: NSPredicate(format: "count == 2"), evaluatedWith: rows)
        waitForExpectations(timeout: 5)
    }

    @MainActor
    func testJournalDeletePopupIsByTheEntry() throws {
        launch(active: 3, deleted: 0)
        let row = app.entryRows.element(boundBy: 1)
        for _ in 0..<3 where !row.isHittable { app.swipeUp() }
        let title = row.staticTexts.firstMatch.label
        row.swipeLeft()
        app.buttons["Delete"].firstMatch.tap()
        assertPopup(isNear: row)
        attachScreenshot("journal-confirm")
        app.buttons["cancelDelete"].firstMatch.tap()
        XCTAssertTrue(app.buttons["confirmDelete"].firstMatch.waitForNonExistence(timeout: 5))
        XCTAssertTrue(app.staticTexts[title].exists, "Cancel keeps the entry")
    }

    /// Both buttons show, and the popup is just above, below or over the element.
    private func assertPopup(isNear element: XCUIElement) {
        let delete = app.buttons["confirmDelete"].firstMatch, cancel = app.buttons["cancelDelete"].firstMatch
        XCTAssertTrue(delete.waitForExistence(timeout: 5))
        XCTAssertTrue(cancel.exists)
        let popup = delete.frame.union(cancel.frame), target = element.frame
        let gap = max(popup.minY - target.maxY, target.minY - popup.maxY, 0)
        XCTAssertLessThan(gap, 150, "The popup should be beside the entry")
    }

    private func attachScreenshot(_ name: String) {
        let attachment = XCTAttachment(screenshot: app.screenshot())
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)
    }
}
