import Testing
import XCUIAutomation

// MARK: - WebAuthnIORobot

/// webauthn.io, a public relying party for registering and using passkeys. test-the-web has no
/// passkey page, so this is the suite's one third-party site. It has no way to delete a
/// registration, so every run leaves one username behind there.
///
final class WebAuthnIORobot: SafariRobot {
    // MARK: Methods

    /// Opens the site in Safari.
    ///
    static func open(sourceLocation: SourceLocation = #_sourceLocation) throws -> WebAuthnIORobot {
        let url = URL(string: "https://webauthn.io")!
        let safari = try openSafari(at: url, sourceLocation: sourceLocation)
        return try WebAuthnIORobot(
            app: safari,
            anchor: safari.webViews.buttons["Register"],
            sourceLocation: sourceLocation,
        )
    }

    /// Asserts the site reports the passkey as registered.
    ///
    @discardableResult
    func assertRegistered(sourceLocation: SourceLocation = #_sourceLocation) throws -> Self {
        try waitForPageText("label BEGINSWITH %@", "Success", sourceLocation: sourceLocation)
        return self
    }

    /// Asserts the site reports the user as signed in.
    ///
    @discardableResult
    func assertSignedIn(sourceLocation: SourceLocation = #_sourceLocation) throws -> Self {
        try waitForPageText("label CONTAINS[c] %@", "logged in", sourceLocation: sourceLocation)
        return self
    }

    /// Starts signing in with a passkey, which brings up the system passkey sheet.
    ///
    func authenticate(sourceLocation: SourceLocation = #_sourceLocation) throws {
        try tapPageButton("Authenticate", sourceLocation: sourceLocation)
    }

    /// Enters the username the passkey is registered for, then closes the keyboard, which covers
    /// the page's buttons.
    ///
    @discardableResult
    func enterUsername(_ username: String, sourceLocation: SourceLocation = #_sourceLocation) throws -> Self {
        try fill(app.webViews.textFields.firstMatch, with: username, sourceLocation: sourceLocation)
        try dismissKeyboard(sourceLocation: sourceLocation)
        return self
    }

    /// Starts registering a passkey, which brings up the system passkey sheet.
    ///
    func register(sourceLocation: SourceLocation = #_sourceLocation) throws {
        try tapPageButton("Register", sourceLocation: sourceLocation)
    }
}
