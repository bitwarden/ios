import Testing
import XCUIAutomation

// MARK: - RobotFlows

/// Shared multi-screen flows.
///
@MainActor
enum RobotFlows {
    /// Adds `account` from the vault of a logged-in account and ends on the new account's vault.
    ///
    static func addAccount(app: XCUIApplication, account: SeededAccount) throws {
        try VaultRobot(app: app).openAccountSwitcher()
        try AccountSwitcherRobot(app: app).tapAddAccount()
        try LandingRobot(app: app).enterEmail(account.email).submitEmail()
        try LoginRobot(app: app).enterMasterPassword(account.password).tapLogIn()
        _ = try VaultRobot(app: app, timeout: E2ETimeouts.login)
    }

    /// Logs in as `account` from the intro carousel and ends on the vault.
    ///
    /// The first login on an install is followed by the app's "Allow automatic syncing" alert and
    /// the system notification prompt. XCUITest's default interruption handler accepts both at the
    /// next interaction, so no step here waits for them.
    ///
    /// - Parameters:
    ///   - app: The application under test.
    ///   - account: The account to log in with.
    ///
    static func logIn(app: XCUIApplication, account: SeededAccount) throws {
        try IntroCarouselRobot(app: app).tapLogIn()
        try LandingRobot(app: app).enterEmail(account.email).submitEmail()
        try LoginRobot(app: app).enterMasterPassword(account.password).tapLogIn()
        _ = try VaultRobot(app: app, timeout: E2ETimeouts.login)
    }
}
