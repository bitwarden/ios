import BitwardenKit
import BitwardenKitMocks
import BitwardenResources
import BitwardenSdk
import Testing

@testable import BitwardenShared
@testable import BitwardenSharedMocks

// MARK: - UriStateTests

struct UriStateTests {
    // MARK: Tests

    /// `desktopAppPairing` returns `.invalid`, displayed as "Invalid app pairing" with a message
    /// explaining how to fix it, for a desktop app URI that isn't a valid pairing.
    @Test(arguments: [
        "desktopapp://",
        "desktopapp://autotype?version=2.0.0&data=abc",
        "desktopapp://something-else",
    ])
    func desktopAppPairing_invalidPairing(uri: String) {
        #expect(UriState(uri: uri).desktopAppPairing == .invalid)
        #expect(UriState(uri: uri).desktopAppPairing?.appName == Localizations.invalidAppPairing)
        #expect(UriState(uri: uri).desktopAppPairing?.message == Localizations.thisPairingCantBeReadDescriptionLong)
    }

    /// `desktopAppPairing` returns `nil` for a URI that isn't shown as a desktop app.
    @Test(arguments: [
        "",
        "https://bitwarden.com",
        "iosapp://com.bitwarden",
        "DesktopApp://autotype",
        " desktopapp://autotype",
    ])
    func desktopAppPairing_notDesktopApp(uri: String) {
        #expect(UriState(uri: uri).desktopAppPairing == nil)
    }

    /// `desktopAppPairing` is set from the initial `uri` and isn't changed by editing `uri`, so a
    /// desktop app URI the user types isn't shown as a desktop app.
    @Test
    func desktopAppPairing_typedURI() {
        var subject = UriState()
        subject.uri = DesktopAutotypePairingURI.fixtureURI
        #expect(subject.desktopAppPairing == nil)
    }

    /// `desktopAppPairing` returns a valid pairing with the paired app's name for a valid desktop
    /// app pairing URI.
    @Test
    func desktopAppPairing_validPairing() {
        let subject = UriState(uri: DesktopAutotypePairingURI.fixtureURI)
        #expect(subject.desktopAppPairing == .valid(appName: "Microsoft Teams"))
        #expect(subject.desktopAppPairing?.appName == "Microsoft Teams")
        #expect(subject.desktopAppPairing?.message == nil)
    }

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

    /// `loginUriView` keeps a desktop app URI, its match type, and its checksum unchanged.
    @Test
    func loginUriView_desktopAppUnchanged() {
        let subject = UriState(
            matchType: .custom(.exact),
            uri: DesktopAutotypePairingURI.fixtureURI,
            uriChecksum: "checksum",
        )
        #expect(
            subject.loginUriView == .fixture(
                uri: DesktopAutotypePairingURI.fixtureURI,
                match: .exact,
                uriChecksum: "checksum",
            ),
        )
    }
}
