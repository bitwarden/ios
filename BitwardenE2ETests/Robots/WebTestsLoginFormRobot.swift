import Testing
import XCUIAutomation

// MARK: - WebTestsLoginFormRobot

/// The simple login form on webtests.dev, the public host of Bitwarden's test-the-web. Submitting
/// it shows the submitted values.
///
final class WebTestsLoginFormRobot: SafariRobot {
    // MARK: Properties

    private var usernameField: XCUIElement { app.webViews.textFields.firstMatch }

    // MARK: Methods

    /// Opens the form in Safari.
    ///
    static func open(sourceLocation: SourceLocation = #_sourceLocation) throws -> WebTestsLoginFormRobot {
        let url = URL(string: "https://webtests.dev/forms/login/simple/")!
        let safari = try openSafari(at: url, sourceLocation: sourceLocation)
        return try WebTestsLoginFormRobot(
            app: safari,
            anchor: safari.webViews.textFields.firstMatch,
            sourceLocation: sourceLocation,
        )
    }

    /// Asserts the page shows the given values as the submitted form. It's the only place the
    /// filled password is readable.
    ///
    @discardableResult
    func assertSubmitted(
        username: String,
        password: String,
        sourceLocation: SourceLocation = #_sourceLocation,
    ) throws -> Self {
        try waitForPageText("label CONTAINS %@", "\"username\": \"\(username)\"", sourceLocation: sourceLocation)
        try waitForPageText("label CONTAINS %@", "\"password\": \"\(password)\"", sourceLocation: sourceLocation)
        return self
    }

    /// Asserts the username field holds the given value.
    ///
    @discardableResult
    func assertUsername(_ username: String, sourceLocation: SourceLocation = #_sourceLocation) throws -> Self {
        #expect(
            usernameField.hasOrGetsValue(username, within: E2ETimeouts.element),
            "The username field is \(String(describing: usernameField.value))",
            sourceLocation: sourceLocation,
        )
        return self
    }

    /// Focuses the username field, which brings up the keyboard's AutoFill bar.
    ///
    func focusUsername(sourceLocation: SourceLocation = #_sourceLocation) throws {
        try focus(usernameField, sourceLocation: sourceLocation)
    }

    /// Submits the form.
    ///
    @discardableResult
    func submit(sourceLocation: SourceLocation = #_sourceLocation) throws -> Self {
        try tapPageButton("Login", sourceLocation: sourceLocation)
        return self
    }
}
