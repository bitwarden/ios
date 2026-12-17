import Foundation
import Testing

// MARK: - AutoFillTests

extension E2ETests {
    /// End-to-end tests for AutoFill through the credential provider extension, driven from Safari.
    ///
    @MainActor
    @Suite(.safariPrivateBrowsing)
    struct AutoFillTests {
        /// Choosing a login from the Bitwarden list fills a Safari login form.
        @Test
        func autoFill_fromCredentialList_fillsSafariLoginForm() throws {
            let session = try E2ESession.require()
            let account = try session.seeder.createFreeUser()
            let item = SeededLoginItem(
                name: "autofill-safari",
                username: "autofill-safari-user",
                password: "Autofill-Safari-Password",
                uri: "https://webtests.dev",
            )
            try session.seeder.addLoginItem(item, for: account)
            try RobotFlows.logIn(app: session.app, account: account)
            try VaultRobot(app: session.app).assertShowsItem(named: item.name)
            try IOSAutoFillSettingsRobot.open().useBitwardenAsOnlyProvider()

            let form = try WebTestsLoginFormRobot.open()
            try form.focusUsername()
            try AutoFillKeyboardRobot(app: SystemApps.safari).openProvider()
            try ExtensionUnlockRobot(app: SystemApps.safari).unlock(with: account.password)
            try ExtensionItemListRobot(app: SystemApps.safari).selectItem(named: item.name)

            try form.assertUsername(item.username)
                .submit()
                .assertSubmitted(username: item.username, password: item.password)
        }

        /// A passkey saved to Bitwarden on webauthn.io signs in on webauthn.io.
        @Test
        func passkey_savedOnWebAuthnIO_signsIn() throws {
            let session = try E2ESession.require()
            let account = try session.seeder.createFreeUser()
            try RobotFlows.logIn(app: session.app, account: account)
            try IOSAutoFillSettingsRobot.open().useBitwardenAsOnlyProvider()

            let passkeyUsername = "e2e-\(UUID().uuidString.prefix(8).lowercased())"
            let site = try WebAuthnIORobot.open()
            try site.enterUsername(passkeyUsername).register()
            let registrationSheet = try PasskeySheetRobot().confirm()
            try ExtensionUnlockRobot(app: SystemApps.springboard).unlock(with: account.password)
            try ExtensionItemListRobot(app: SystemApps.springboard).savePasskeyAsNewLogin()
            try registrationSheet.assertClosed()
            try site.assertRegistered()

            try site.authenticate()
            try PasskeySheetRobot().chooseMoreFromBitwarden().confirm()
            try ExtensionUnlockRobot(app: SystemApps.springboard).unlock(with: account.password)
            try ExtensionItemListRobot(app: SystemApps.springboard).selectPasskey(forUsername: passkeyUsername)
            try site.assertSignedIn()
        }
    }
}
