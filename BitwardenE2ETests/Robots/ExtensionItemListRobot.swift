import Testing
import XCUIAutomation

// MARK: - ExtensionItemListRobot

/// The AutoFill extension's item list.
///
final class ExtensionItemListRobot: Robot {
    // MARK: Initialization

    /// Creates the robot once the list is shown.
    ///
    /// - Parameter app: The app hosting the extension: the requesting app for password AutoFill,
    ///   SpringBoard for passkeys.
    ///
    init(app: XCUIApplication, sourceLocation: SourceLocation = #_sourceLocation) throws {
        try super.init(app: app, anchor: app.buttons["AddItemFloatingActionButton"], sourceLocation: sourceLocation)
    }

    // MARK: Methods

    /// Saves the passkey being registered as a new login item.
    ///
    func savePasskeyAsNewLogin(sourceLocation: SourceLocation = #_sourceLocation) throws {
        try tap(app.buttons["Save passkey as new login"], sourceLocation: sourceLocation)
    }

    /// Selects the item with the given name.
    ///
    func selectItem(named name: String, sourceLocation: SourceLocation = #_sourceLocation) throws {
        try tap(app.cipherCell(named: name), sourceLocation: sourceLocation)
    }

    /// Selects the passkey saved for the given relying party username.
    ///
    func selectPasskey(forUsername username: String, sourceLocation: SourceLocation = #_sourceLocation) throws {
        try tap(app.cipherCell(subtitled: username), sourceLocation: sourceLocation)
    }
}
