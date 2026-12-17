import Testing
import XCUIAutomation

// MARK: - ExtensionUnlockRobot

/// The AutoFill extension's master password screen.
///
final class ExtensionUnlockRobot: Robot {
    // MARK: Initialization

    /// Creates the robot once the screen is shown.
    ///
    /// - Parameter app: The app hosting the extension: the requesting app for password AutoFill,
    ///   SpringBoard for passkeys.
    ///
    init(app: XCUIApplication, sourceLocation: SourceLocation = #_sourceLocation) throws {
        try super.init(app: app, anchor: app.secureTextFields["MasterPasswordEntry"], sourceLocation: sourceLocation)
    }

    // MARK: Methods

    /// Types the master password and unlocks.
    ///
    func unlock(with password: String, sourceLocation: SourceLocation = #_sourceLocation) throws {
        try type(password, into: app.secureTextFields["MasterPasswordEntry"], sourceLocation: sourceLocation)
        try tap(app.buttons["UnlockVaultButton"], sourceLocation: sourceLocation)
    }
}
