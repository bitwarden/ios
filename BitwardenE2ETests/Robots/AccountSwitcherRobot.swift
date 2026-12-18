import XCTest

// MARK: - AccountSwitcherRobot

/// The account switcher, opened from the account button in the navigation bar.
///
final class AccountSwitcherRobot: Robot {
    // MARK: Properties

    private var addAccountButton: XCUIElement { app.buttons["AddAccountButton"] }

    // MARK: Initialization

    /// Creates the robot once the account switcher is shown.
    ///
    init(app: XCUIApplication, file: StaticString = #filePath, line: UInt = #line) {
        super.init(app: app, anchor: app.buttons["AddAccountButton"], file: file, line: line)
    }

    // MARK: Methods

    /// Starts adding another account, which shows the landing screen.
    ///
    func tapAddAccount() {
        tap(addAccountButton)
    }
}
