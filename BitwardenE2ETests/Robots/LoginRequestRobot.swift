import Testing
import XCUIAutomation

// MARK: - LoginRequestRobot

/// The login request screen, where a login from another device is confirmed or denied.
///
final class LoginRequestRobot: Robot {
    // MARK: Properties

    private var confirmButton: XCUIElement { app.buttons["ConfirmLoginButton"] }
    private var denyButton: XCUIElement { app.buttons["DenyLoginButton"] }
    private var requesterLabel: XCUIElement { app.staticTexts["LogInAttemptByLabel"] }

    // MARK: Initialization

    /// Creates the robot once the login request screen is shown.
    ///
    init(app: XCUIApplication, sourceLocation: SourceLocation = #_sourceLocation) throws {
        try super.init(app: app, anchor: app.buttons["ConfirmLoginButton"], sourceLocation: sourceLocation)
    }

    // MARK: Methods

    /// Asserts the request is for the account with the given email.
    ///
    @discardableResult
    func assertRequester(_ email: String, sourceLocation: SourceLocation = #_sourceLocation) throws -> Self {
        let label = try text(of: requesterLabel, sourceLocation: sourceLocation)
        #expect(
            label.contains(email),
            "\(Self.self): requester label doesn't contain the email",
            sourceLocation: sourceLocation,
        )
        return self
    }

    /// Confirms the login.
    ///
    func confirm() throws {
        try tap(confirmButton)
    }

    /// Denies the login.
    ///
    func deny() throws {
        try tap(denyButton)
    }
}
