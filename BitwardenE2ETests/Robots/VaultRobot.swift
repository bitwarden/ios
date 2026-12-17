import Testing
import XCUIAutomation

// MARK: - VaultRobot

/// The vault list, the first screen after logging in.
///
final class VaultRobot: Robot {
    // MARK: Type Properties

    /// The system asks for notification permission once per install, so only the first login of
    /// a run can show the prompt.
    private static var notificationPromptHandled = false

    // MARK: Initialization

    /// Creates the robot once the vault is shown.
    ///
    /// - Parameters:
    ///   - app: The application under test.
    ///   - timeout: How long to wait for the vault. Pass `E2ETimeouts.login` right after logging in.
    ///   - sourceLocation: The location to attribute a failure to.
    ///
    init(
        app: XCUIApplication,
        timeout: TimeInterval = E2ETimeouts.screen,
        sourceLocation: SourceLocation = #_sourceLocation,
    ) throws {
        try super.init(app: app, anchor: app.tabBars.firstMatch, timeout: timeout, sourceLocation: sourceLocation)
    }

    // MARK: Methods

    /// Accepts the app's push notification explanation and the system permission prompt that
    /// follow the first login on an install.
    ///
    @discardableResult
    func allowNotifications() throws -> Self {
        guard !Self.notificationPromptHandled else { return self }
        Self.notificationPromptHandled = true
        let explanation = app.alerts.buttons["OK, got it!"]
        guard explanation.waitForExistence(timeout: E2ETimeouts.permissionPrompt) else { return self }
        explanation.tap()
        try tap(NotificationBannerRobot.springboard.alerts.buttons["Allow"])
        return self
    }

    /// Asserts the vault list shows the item with the given name.
    ///
    @discardableResult
    func assertShowsItem(named name: String, sourceLocation: SourceLocation = #_sourceLocation) throws -> Self {
        try waitFor(app.cipherCell(named: name), sourceLocation: sourceLocation)
        return self
    }

    /// Opens the account switcher.
    ///
    func openAccountSwitcher() throws {
        try tap(app.buttons["CurrentActiveAccount"])
    }

    /// Opens the item with the given name.
    ///
    func openItem(named name: String) throws {
        try tap(app.cipherCell(named: name))
    }
}
