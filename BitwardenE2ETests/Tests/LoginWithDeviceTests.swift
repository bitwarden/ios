import XCTest

// MARK: - LoginWithDeviceTests

/// End-to-end tests for answering a login request from its push notification.
///
/// These tests need the server under test to deliver push notifications to the device.
///
final class LoginWithDeviceTests: E2ETestCase {
    /// Testmo 18741: confirming a login request from its notification approves the login.
    @MainActor
    func test_logInRequest_confirmedFromNotification() throws {
        let account = try seeder.createFreeUser()
        let device = try seeder.addDevice(for: account)
        let loginRequests = try LoginRequestClient(configuration: E2EConfiguration())

        RobotFlows.logIn(app: app, account: account)
        VaultRobot(app: app).allowNotifications()
        XCUIDevice.shared.press(.home)
        let request = try loginRequests.createLoginRequest(for: account, from: device)

        NotificationBannerRobot(containing: "Login requested").open()
        LoginRequestRobot(app: app)
            .assertRequester(account.email)
            .confirm()

        XCTAssertEqual(try loginRequests.waitForAnswer(to: request), true)
    }

    /// Testmo 18725: a login request for an inactive account, received while another account is
    /// in use, opens the requested account's request after the switch is accepted.
    @MainActor
    func test_logInRequest_forInactiveAccount_showsThatAccountsRequest() throws {
        let requestedAccount = try seeder.createFreeUser()
        let activeAccount = try seeder.createFreeUser()
        let device = try seeder.addDevice(for: requestedAccount)
        let loginRequests = try LoginRequestClient(configuration: E2EConfiguration())

        RobotFlows.logIn(app: app, account: requestedAccount)
        VaultRobot(app: app).allowNotifications()
        RobotFlows.addAccount(app: app, account: activeAccount)
        _ = try loginRequests.createLoginRequest(for: requestedAccount, from: device)

        _ = NotificationBannerRobot(containing: "Login requested")
        SwitchAccountAlertRobot(app: app).accept()
        LoginRequestRobot(app: app).assertRequester(requestedAccount.email)
    }
}
