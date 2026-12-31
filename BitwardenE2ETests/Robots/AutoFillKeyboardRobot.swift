import Testing
import XCUIAutomation

// MARK: - AutoFillKeyboardRobot

/// The keyboard's AutoFill bar while a credential field is focused.
///
final class AutoFillKeyboardRobot: Robot {
    // MARK: Type Properties

    /// Matches the key that opens the AutoFill provider. It's labeled "Passwords" on an empty bar
    /// and "Password Auto-fill" next to a suggested login.
    private static let providerKey = NSPredicate(format: "label IN %@", ["Passwords", "Password Auto-fill"])

    // MARK: Initialization

    /// Creates the robot once the bar shows the key that opens the provider.
    ///
    /// - Parameter app: The app whose field is focused.
    ///
    init(app: XCUIApplication, sourceLocation: SourceLocation = #_sourceLocation) throws {
        try super.init(
            app: app,
            anchor: app.buttons.matching(Self.providerKey).firstMatch,
            timeout: E2ETimeouts.element,
            sourceLocation: sourceLocation,
        )
    }

    // MARK: Methods

    /// Opens the AutoFill provider. Bitwarden has to be the only one turned on
    /// (`IOSAutoFillSettingsRobot.useBitwardenAsOnlyProvider`); with a second provider iOS asks
    /// which one to use and the next screen never appears.
    ///
    func openProvider(sourceLocation: SourceLocation = #_sourceLocation) throws {
        try tap(app.buttons.matching(Self.providerKey).firstMatch, sourceLocation: sourceLocation)
    }
}
