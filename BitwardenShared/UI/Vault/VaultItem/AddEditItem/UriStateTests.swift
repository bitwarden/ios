import BitwardenKit
import BitwardenKitMocks
import Testing

@testable import BitwardenShared

// MARK: - UriStateTests

struct UriStateTests {
    // MARK: Tests

    /// `isDesktopAppUri` returns `true` for desktop app URIs, whether or not they're valid
    /// pairings.
    @Test(arguments: [
        DesktopAutotypePairingUri.fixtureUri,
        "desktopapp://invalid",
    ])
    func isDesktopAppUri_desktopAppUris(uri: String) {
        #expect(UriState(uri: uri).isDesktopAppUri)
    }

    /// `isDesktopAppUri` returns `false` for empty URIs and URIs that aren't desktop app URIs.
    @Test(arguments: [
        "",
        "https://bitwarden.com",
        "DesktopApp://autotype",
    ])
    func isDesktopAppUri_otherUris(uri: String) {
        #expect(!UriState(uri: uri).isDesktopAppUri)
    }
}
