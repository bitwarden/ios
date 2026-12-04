import XCTest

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
    init(app: XCUIApplication, file: StaticString = #filePath, line: UInt = #line) {
        super.init(app: app, anchor: app.buttons["ConfirmLoginButton"], file: file, line: line)
    }

    // MARK: Methods

    /// Asserts the request is for the account with the given email.
    ///
    @discardableResult
    func assertRequester(_ email: String, file: StaticString = #filePath, line: UInt = #line) -> Self {
        let label = text(of: requesterLabel, file: file, line: line)
        XCTAssertTrue(
            label.contains(email),
            "\(Self.self): requester label doesn't contain the email",
            file: file,
            line: line,
        )
        return self
    }

    /// Confirms the login.
    ///
    func confirm() {
        tap(confirmButton)
    }

    /// Denies the login.
    ///
    func deny() {
        tap(denyButton)
    }
}
