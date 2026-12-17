import Testing
import XCUIAutomation

// MARK: - AccountSwitcherRobot

/// The account switcher, opened from the account button in the navigation bar.
///
final class AccountSwitcherRobot: Robot {
    // MARK: Properties

    private var addAccountButton: XCUIElement { app.buttons["AddAccountButton"] }

    // MARK: Initialization

    /// Creates the robot once the account switcher is shown.
    ///
    init(app: XCUIApplication, sourceLocation: SourceLocation = #_sourceLocation) throws {
        try super.init(app: app, anchor: app.buttons["AddAccountButton"], sourceLocation: sourceLocation)
    }

    // MARK: Methods

    /// Starts adding another account, which shows the landing screen.
    ///
    func tapAddAccount() throws {
        try tap(addAccountButton)
    }
}
