import Testing
import XCUIAutomation

// MARK: - IOSAutoFillSettingsRobot

/// Settings > General > AutoFill & Passwords.
///
final class IOSAutoFillSettingsRobot: Robot {
    // MARK: Properties

    private static let bitwardenToggleIdentifier = "AutoFillFromBitwardenToggle"

    private var applePasswordsToggle: XCUIElement {
        app.switches.matching(identifier: "AutoFillFromPasswordsToggle").firstMatch
    }

    private var bitwardenToggle: XCUIElement {
        app.switches.matching(identifier: Self.bitwardenToggleIdentifier).firstMatch
    }

    // MARK: Methods

    /// Opens Settings on the AutoFill & Passwords screen.
    ///
    static func open(sourceLocation: SourceLocation = #_sourceLocation) throws -> IOSAutoFillSettingsRobot {
        let settings = SystemApps.relaunchSettings()
        let general = settings.cells.staticTexts["General"]
        try #require(
            general.waitForExistence(timeout: E2ETimeouts.screen),
            "Settings: General not found",
            sourceLocation: sourceLocation,
        )
        general.tap()
        let autofill = settings.staticTexts["AutoFill & Passwords"]
        if !autofill.waitForExistence(timeout: E2ETimeouts.element) {
            settings.swipeUp()
        }
        try #require(
            autofill.existsOrAppears(within: E2ETimeouts.element),
            "Settings: AutoFill & Passwords not found",
            sourceLocation: sourceLocation,
        )
        autofill.tap()
        return try IOSAutoFillSettingsRobot(
            app: settings,
            anchor: settings.switches.matching(identifier: bitwardenToggleIdentifier).firstMatch,
            sourceLocation: sourceLocation,
        )
    }

    /// Makes Bitwarden the only AutoFill provider: Apple Passwords off, Bitwarden on. With a single
    /// provider the keyboard's Passwords key opens it directly, without asking which one to use.
    ///
    /// Log in first: turning Bitwarden on starts the AutoFill extension, and a Debug build of it
    /// crashes when there is no account.
    ///
    /// Both settings outlive the test. Apple Passwords stays off on the simulator until it's turned
    /// back on in Settings.
    ///
    @discardableResult
    func useBitwardenAsOnlyProvider(sourceLocation: SourceLocation = #_sourceLocation) throws -> Self {
        if try isOn(applePasswordsToggle) {
            try flip(applePasswordsToggle)
        }
        if try !isOn(bitwardenToggle) {
            try flip(bitwardenToggle)
            // Turning Bitwarden on opens its setup screen over Settings. The provider is on without it.
            try tap(app.buttons["CancelButton"], sourceLocation: sourceLocation)
        }
        try assertValue("0", of: applePasswordsToggle, "Apple Passwords is still on", sourceLocation: sourceLocation)
        try assertValue("1", of: bitwardenToggle, "Bitwarden isn't on", sourceLocation: sourceLocation)
        return self
    }

    // MARK: Private

    /// Waits until a switch reports the given value.
    ///
    private func assertValue(
        _ value: String,
        of toggle: XCUIElement,
        _ message: String,
        sourceLocation: SourceLocation,
    ) throws {
        try #require(
            toggle.hasOrGetsValue(value, within: E2ETimeouts.element),
            "Settings: \(message)",
            sourceLocation: sourceLocation,
        )
    }

    /// Flips a provider switch. The row-sized switch doesn't toggle when tapped at its center; its
    /// inner switch does.
    ///
    private func flip(_ toggle: XCUIElement) throws {
        try tap(toggle.switches.firstMatch)
    }

    private func isOn(_ toggle: XCUIElement) throws -> Bool {
        try waitFor(toggle)
        return (toggle.value as? String) == "1"
    }
}
