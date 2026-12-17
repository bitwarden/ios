import Testing
import XCUIAutomation

// MARK: - LandingRobot

/// The landing screen, where the email is entered.
///
final class LandingRobot: Robot {
    // MARK: Properties

    private var continueButton: XCUIElement { app.buttons["ContinueButton"] }
    private var emailField: XCUIElement { app.textFields["LoginEmailAddressEntry"] }

    // MARK: Initialization

    /// Creates the robot once the landing screen is shown.
    ///
    init(app: XCUIApplication, sourceLocation: SourceLocation = #_sourceLocation) throws {
        try super.init(app: app, anchor: app.textFields["LoginEmailAddressEntry"], sourceLocation: sourceLocation)
    }

    // MARK: Methods

    /// Types the email.
    ///
    @discardableResult
    func enterEmail(_ email: String) throws -> Self {
        try type(email, into: emailField)
        return self
    }

    /// Submits the email with the continue button.
    ///
    func submitEmail() throws {
        try tap(continueButton)
    }
}
