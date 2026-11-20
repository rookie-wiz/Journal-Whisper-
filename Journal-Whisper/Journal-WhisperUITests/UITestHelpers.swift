//
//  UITestHelpers.swift
//  Journal-WhisperUITests
//

import XCTest

extension XCUIApplication {
    /// Journal entry rows, excluding the Today card at the top of the list.
    var entryRows: XCUIElementQuery { cells.containing(.any, identifier: "entryRow") }
}
