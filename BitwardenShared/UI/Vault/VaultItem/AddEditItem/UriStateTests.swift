import BitwardenKit
import BitwardenKitMocks
import Testing

@testable import BitwardenShared

// MARK: - UriStateTests

struct UriStateTests {
    // MARK: Tests

    /// `displayValue` is the host for an `http` or `https` URI.
    @Test(arguments: [
        ("https://www.example.com/login", "www.example.com"),
        ("http://example.com", "example.com"),
        ("HTTPS://Example.com/path", "Example.com"),
    ])
    func displayValue_webURI(uri: String, expected: String) {
        #expect(UriState(uri: uri).displayValue == expected)
    }

    /// `displayValue` is the full URI for a URI with another scheme, so its scheme and path are shown.
    @Test(arguments: [
        "walmart://checkin/today",
        "iosapp://com.example.app",
        "ssh://server.example.com",
        "mailto:admin@example.com",
    ])
    func displayValue_otherScheme(uri: String) {
        #expect(UriState(uri: uri).displayValue == uri)
    }

    /// `displayValue` is the URI as saved for a URI without a scheme.
    @Test(arguments: [
        "www.example.com",
        "www.example.com/login",
        "localhost:8080",
    ])
    func displayValue_noScheme(uri: String) {
        #expect(UriState(uri: uri).displayValue == uri)
    }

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
