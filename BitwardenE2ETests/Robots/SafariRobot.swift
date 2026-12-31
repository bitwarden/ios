import Testing
import XCUIAutomation

// MARK: - SafariRobot

/// A web page in Safari. Each page has its own subclass.
///
class SafariRobot: Robot {
    // MARK: Methods

    /// Opens `url` in a freshly started Safari, which doesn't keep a stuck AutoFill UI from an
    /// earlier test. Safari has to be in Private Browsing (`switchToPrivateBrowsing`): the page
    /// then opens in a new private tab, without the data sites stored earlier, such as a
    /// remembered username.
    ///
    static func openSafari(at url: URL, sourceLocation: SourceLocation = #_sourceLocation) throws -> XCUIApplication {
        let safari = SystemApps.safari
        safari.terminate()
        XCUIDevice.shared.system.open(url)
        try #require(
            safari.wait(for: .runningForeground, timeout: E2ETimeouts.screen),
            "Safari didn't open",
            sourceLocation: sourceLocation,
        )
        return safari
    }

    /// Switches Safari to Private Browsing by opening a private tab from the Tabs button's menu,
    /// which a long press shows. Safari stays in Private Browsing across restarts, so once per
    /// test class is enough.
    ///
    static func switchToPrivateBrowsing(sourceLocation: SourceLocation = #_sourceLocation) throws {
        // Not the tab Safari showed last: on a login form it can cover the Tabs button with its
        // "Fill Password" panel.
        let safari = try openSafari(at: URL(string: "https://webtests.dev")!, sourceLocation: sourceLocation)
        let tabs = safari.buttons["TabOverviewButton"]
        try #require(
            tabs.waitForExistence(timeout: E2ETimeouts.screen),
            "Safari: the Tabs button not found",
            sourceLocation: sourceLocation,
        )
        tabs.press(forDuration: E2ETimeouts.longPress)
        let newPrivateTab = safari.buttons["New Private Tab"]
        try #require(
            newPrivateTab.waitForExistence(timeout: E2ETimeouts.element),
            "Safari: the tabs menu didn't open",
            sourceLocation: sourceLocation,
        )
        newPrivateTab.tap()
        try #require(
            newPrivateTab.isGoneOrDisappears(within: E2ETimeouts.element),
            "Safari: the tabs menu is still shown",
            sourceLocation: sourceLocation,
        )
    }

    /// Closes the keyboard with its Done button. iOS 27: a tap inside a minimized keyboard's frame
    /// re-expands the keyboard instead of reaching the page.
    ///
    func dismissKeyboard(sourceLocation: SourceLocation = #_sourceLocation) throws {
        try tap(app.buttons["Done"], sourceLocation: sourceLocation)
        try #require(
            app.keyboards.firstMatch.isGoneOrDisappears(within: E2ETimeouts.element),
            "Safari: keyboard still shown",
            sourceLocation: sourceLocation,
        )
    }

    /// Types into a web field and checks the result. The field is empty: a private tab has no
    /// value from an earlier visit. It is tapped at its center because Safari draws an AutoFill
    /// button at the trailing edge of an empty credential field.
    ///
    func fill(_ field: XCUIElement, with text: String, sourceLocation: SourceLocation = #_sourceLocation) throws {
        try tap(field, sourceLocation: sourceLocation)
        // iOS 27 drops typeText until the keyboard is up.
        try waitToActOn(app.keyboards.keys.firstMatch, sourceLocation: sourceLocation)
        field.typeText(text)
        try #require(field.value as? String == text, "Safari: the field wasn't filled", sourceLocation: sourceLocation)
    }

    /// Focuses a field and requires the software keyboard, which carries the AutoFill bar.
    ///
    func focus(_ field: XCUIElement, sourceLocation: SourceLocation = #_sourceLocation) throws {
        try tap(field, sourceLocation: sourceLocation)
        let key = app.keyboards.keys.firstMatch
        // When the provider already offers a login for the page, Safari shows a "Fill Password"
        // panel in place of the keyboard. Seen on a device, not on a simulator.
        let closeFillPanel = app.otherElements["SFAutoFillInputView"].buttons["Close"]
        if !key.existsOrAppears(within: E2ETimeouts.element, unless: closeFillPanel) {
            try tap(closeFillPanel, sourceLocation: sourceLocation)
        }
        try #require(
            key.existsOrAppears(within: E2ETimeouts.element),
            "Safari: no software keyboard. Turn off I/O > Keyboard > Connect Hardware Keyboard in Simulator.",
            sourceLocation: sourceLocation,
        )
    }

    /// Taps a button of the page.
    ///
    func tapPageButton(_ label: String, sourceLocation: SourceLocation = #_sourceLocation) throws {
        try tap(app.webViews.buttons[label], sourceLocation: sourceLocation)
    }

    /// Waits for a text of the page that matches the predicate format.
    ///
    func waitForPageText(
        _ format: String,
        _ argument: String,
        sourceLocation: SourceLocation = #_sourceLocation,
    ) throws {
        try waitFor(
            app.webViews.staticTexts.matching(NSPredicate(format: format, argument)).firstMatch,
            sourceLocation: sourceLocation,
        )
    }
}
