import Testing
import XCUIAutomation

// MARK: - ViewLoginItemRobot

/// The screen showing the details of a login item.
///
final class ViewLoginItemRobot: Robot {
    // MARK: Properties

    private var passwordText: XCUIElement { app.staticTexts["LoginPasswordEntry"] }
    private var showPasswordButton: XCUIElement { app.buttons["ShowLoginPasswordButton"] }
    private var uriTexts: XCUIElementQuery { app.staticTexts.matching(identifier: "LoginUriEntry") }
    private var usernameText: XCUIElement { app.staticTexts["LoginUsernameEntry"] }

    // MARK: Initialization

    /// Creates the robot once the login item is shown.
    ///
    init(app: XCUIApplication, sourceLocation: SourceLocation = #_sourceLocation) throws {
        try super.init(app: app, anchor: app.buttons["ShowLoginPasswordButton"], sourceLocation: sourceLocation)
    }

    // MARK: Methods

    /// Asserts the revealed password.
    ///
    @discardableResult
    func assertPassword(_ password: String, sourceLocation: SourceLocation = #_sourceLocation) throws -> Self {
        // The app renders a zero-width space after every character so the password can wrap.
        let shown = try text(of: passwordText, sourceLocation: sourceLocation)
            .replacingOccurrences(of: "\u{200B}", with: "")
        #expect(shown == password, sourceLocation: sourceLocation)
        return self
    }

    /// Asserts the password is masked.
    ///
    @discardableResult
    func assertPasswordIsHidden(sourceLocation: SourceLocation = #_sourceLocation) throws -> Self {
        let shown = try text(of: passwordText, sourceLocation: sourceLocation)
        #expect(!shown.isEmpty, sourceLocation: sourceLocation)
        #expect(shown.allSatisfy { $0 == "•" }, "The password isn't masked", sourceLocation: sourceLocation)
        return self
    }

    /// Asserts one of the item's URIs is the given one.
    ///
    @discardableResult
    func assertURIsContain(_ uri: String, sourceLocation: SourceLocation = #_sourceLocation) throws -> Self {
        try waitFor(uriTexts.firstMatch, sourceLocation: sourceLocation)
        let shown = uriTexts.allElementsBoundByIndex.map(\.label)
        #expect(shown.contains(uri), "\(uri) isn't among the URIs shown: \(shown)", sourceLocation: sourceLocation)
        return self
    }

    /// Asserts the username.
    ///
    @discardableResult
    func assertUsername(_ username: String, sourceLocation: SourceLocation = #_sourceLocation) throws -> Self {
        let shown = try text(of: usernameText, sourceLocation: sourceLocation)
        #expect(shown == username, sourceLocation: sourceLocation)
        return self
    }

    /// Reveals the password.
    ///
    @discardableResult
    func revealPassword() throws -> Self {
        try tap(showPasswordButton)
        return self
    }
}
