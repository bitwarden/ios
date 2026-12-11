import BitwardenKit
import BitwardenKitMocks
import Testing

@testable import BitwardenShared

// MARK: - UriStateTests

struct UriStateTests {
    // MARK: Tests

    /// `isDesktopAppURI` returns `true` for desktop app URIs, whether or not they're valid
    /// pairings.
    @Test(arguments: [
        DesktopAutotypePairingURI.fixtureURI,
        "desktopapp://invalid",
    ])
    func isDesktopAppURI_desktopAppURIs(uri: String) {
        #expect(UriState(uri: uri).isDesktopAppURI)
    }

    /// `isDesktopAppURI` returns `false` for empty URIs and URIs that aren't desktop app URIs.
    @Test(arguments: [
        "",
        "https://bitwarden.com",
        "DesktopApp://autotype",
    ])
    func isDesktopAppURI_otherURIs(uri: String) {
        #expect(!UriState(uri: uri).isDesktopAppURI)
    }
}
