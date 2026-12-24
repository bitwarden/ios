import XCTest

// MARK: - SwitchAccountAlertRobot

/// The alert asking to switch to the account a login request is for.
///
final class SwitchAccountAlertRobot: Robot {
    // MARK: Properties

    private var yesButton: XCUIElement { app.alerts["Login requested"].buttons["Yes"] }

    // MARK: Initialization

    /// Creates the robot once the alert is shown.
    ///
    init(app: XCUIApplication, file: StaticString = #filePath, line: UInt = #line) {
        super.init(app: app, anchor: app.alerts["Login requested"].buttons["Yes"], file: file, line: line)
    }

    // MARK: Methods

    /// Switches to the account the login request is for.
    ///
    func accept() {
        tap(yesButton)
    }
}
