import Testing
import XCUIAutomation

// MARK: - LoginWithDeviceTests

extension E2ETests {
    /// End-to-end tests for answering a login request from its push notification.
    ///
    /// These tests need the server under test to deliver push notifications to the device.
    ///
    @MainActor
    @Suite
    struct LoginWithDeviceTests {
        /// Testmo 18741: confirming a login request from its notification approves the login.
        @Test
        func logInRequest_confirmedFromNotification() throws {
            let session = try E2ESession.require()
            let account = try session.seeder.createFreeUser()
            let device = try session.seeder.addDevice(for: account)
            let loginRequests = try LoginRequestClient(configuration: E2EConfiguration())

            try RobotFlows.logIn(app: session.app, account: account)
            try VaultRobot(app: session.app).allowNotifications()
            XCUIDevice.shared.press(.home)
            let request = try loginRequests.createLoginRequest(for: account, from: device)

            try NotificationBannerRobot(containing: "Login requested").open()
            try LoginRequestRobot(app: session.app)
                .assertRequester(account.email)
                .confirm()

            #expect(try loginRequests.waitForAnswer(to: request) == true)
        }

        /// Testmo 18725: a login request for an inactive account, received while another account is
        /// in use, opens the requested account's request after the switch is accepted.
        @Test
        func logInRequest_forInactiveAccount_showsThatAccountsRequest() throws {
            let session = try E2ESession.require()
            let requestedAccount = try session.seeder.createFreeUser()
            let activeAccount = try session.seeder.createFreeUser()
            let device = try session.seeder.addDevice(for: requestedAccount)
            let loginRequests = try LoginRequestClient(configuration: E2EConfiguration())

            try RobotFlows.logIn(app: session.app, account: requestedAccount)
            try VaultRobot(app: session.app).allowNotifications()
            try RobotFlows.addAccount(app: session.app, account: activeAccount)
            _ = try loginRequests.createLoginRequest(for: requestedAccount, from: device)

            _ = try NotificationBannerRobot(containing: "Login requested")
            try SwitchAccountAlertRobot(app: session.app).accept()
            try LoginRequestRobot(app: session.app).assertRequester(requestedAccount.email)
        }
    }
}
