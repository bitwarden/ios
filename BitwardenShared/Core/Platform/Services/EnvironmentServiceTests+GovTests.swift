import BitwardenKit
import BitwardenKitMocks
import Foundation
import Testing

@testable import BitwardenShared
@testable import BitwardenSharedMocks

extension EnvironmentServiceTests {
    // MARK: Tests

    /// `loadURLsForActiveAccount()` handles government cloud (FedRAMP) URLs.
    @Test
    func loadURLsForActiveAccount_gov() async {
        let urls = EnvironmentURLData.defaultGov
        environmentStateService.getEnvironmentURLsReturnValue = urls

        await subject.loadURLsForActiveAccount()

        #expect(environmentStateService.getEnvironmentURLsCallsCount == 1)
        #expect(environmentStateService.getEnvironmentURLsReceivedUserId == nil)
        #expect(subject.apiURL == URL(string: "https://api.bitwarden-gov.com"))
        #expect(subject.baseURL == URL(string: "https://vault.bitwarden-gov.com"))
        #expect(subject.changeEmailURL == URL(string: "https://vault.bitwarden-gov.com/#/settings/account"))
        #expect(subject.eventsURL == URL(string: "https://events.bitwarden-gov.com"))
        #expect(subject.iconsURL == URL(string: "https://icons.bitwarden-gov.com"))
        #expect(subject.identityURL == URL(string: "https://identity.bitwarden-gov.com"))
        #expect(subject.importItemsURL == URL(string: "https://vault.bitwarden-gov.com/#/tools/import"))
        #expect(
            subject.proxyCookieRedirectConnectorURL
                == URL(string: "https://vault.bitwarden-gov.com/proxy-cookie-redirect-connector.html"),
        )
        #expect(subject.recoveryCodeURL == URL(string: "https://vault.bitwarden-gov.com/#/recover-2fa"))
        #expect(subject.region == .gov)
        #expect(subject.sendShareURL == URL(string: "https://send.bitwarden-gov.com/#"))
        #expect(subject.settingsURL == URL(string: "https://vault.bitwarden-gov.com/#/settings"))
        #expect(
            subject.setUpTwoFactorURL
                == URL(string: "https://vault.bitwarden-gov.com/#/settings/security/two-factor"),
        )
        #expect(subject.webVaultURL == URL(string: "https://vault.bitwarden-gov.com"))
        #expect(environmentStateService.setPreAuthEnvironmentURLsReceivedUrls == urls)

        #expect(errorReporter.region?.region == "Gov")
        #expect(errorReporter.region?.isPreAuth == false)
    }
}
