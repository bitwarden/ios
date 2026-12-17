import Testing
import XCUIAutomation

// MARK: - SwitchAccountAlertRobot

/// The alert asking to switch to the account a login request is for.
///
final class SwitchAccountAlertRobot: Robot {
    // MARK: Properties

    private var yesButton: XCUIElement { app.alerts["Login requested"].buttons["Yes"] }

    // MARK: Initialization

    /// Creates the robot once the alert is shown.
    ///
    init(app: XCUIApplication, sourceLocation: SourceLocation = #_sourceLocation) throws {
        try super.init(app: app, anchor: app.alerts["Login requested"].buttons["Yes"], sourceLocation: sourceLocation)
    }

    // MARK: Methods

    /// Switches to the account the login request is for.
    ///
    func accept() throws {
        try tap(yesButton)
    }
}
