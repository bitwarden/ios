import Testing
import XCUIAutomation

// MARK: - PasskeySheetRobot

/// The system passkey sheet. It is drawn by SpringBoard, not by the requesting app.
///
final class PasskeySheetRobot: Robot {
    // MARK: Properties

    private var continueButton: XCUIElement {
        app.otherElements["ASAuthorizationControllerContinueButton"].buttons.firstMatch
    }

    // MARK: Initialization

    /// Creates the robot once the sheet is shown.
    ///
    init(sourceLocation: SourceLocation = #_sourceLocation) throws {
        let springboard = SystemApps.springboard
        try super.init(
            app: springboard,
            anchor: springboard.otherElements["ASAuthorizationControllerContinueButton"],
            sourceLocation: sourceLocation,
        )
    }

    // MARK: Methods

    /// Asserts the sheet has closed. While it is closing, a page can't start another passkey
    /// request: the request is dropped and no sheet opens.
    ///
    func assertClosed(sourceLocation: SourceLocation = #_sourceLocation) throws {
        try #require(
            app.otherElements["ASAuthorizationControllerContinueButton"].isGoneOrDisappears(within: E2ETimeouts.screen),
            "\(Self.self): still shown",
            sourceLocation: sourceLocation,
        )
    }

    /// Confirms the sheet ("Add Passkey" or "Continue").
    ///
    @discardableResult
    func confirm(sourceLocation: SourceLocation = #_sourceLocation) throws -> Self {
        try tap(continueButton, sourceLocation: sourceLocation)
        return self
    }

    /// Picks Bitwarden's own list instead of a passkey offered on the sheet.
    ///
    /// iOS simulators don't offer a passkey Bitwarden saved moments ago, so signing in right after
    /// registering has to go through this option. If iOS starts offering the passkey, the option
    /// is no longer shown and this step fails.
    ///
    func chooseMoreFromBitwarden(sourceLocation: SourceLocation = #_sourceLocation) throws -> Self {
        // Matched by prefix: the label ends in a Unicode ellipsis.
        let moreFromBitwarden = app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'More from Bitwarden'"))
        try tap(moreFromBitwarden.element, sourceLocation: sourceLocation)
        return self
    }
}
