import Testing
import XCUIAutomation

// MARK: - AutoFillKeyboardRobot

/// The keyboard's AutoFill bar while a credential field is focused.
///
final class AutoFillKeyboardRobot: Robot {
    // MARK: Initialization

    /// Creates the robot once the bar shows its Passwords key.
    ///
    /// - Parameter app: The app whose field is focused.
    ///
    init(app: XCUIApplication, sourceLocation: SourceLocation = #_sourceLocation) throws {
        try super.init(
            app: app,
            anchor: app.buttons["Passwords"],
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
        try tap(app.buttons["Passwords"], sourceLocation: sourceLocation)
    }
}
