import BitwardenKit
import BitwardenKitMocks
import Testing

@testable import BitwardenShared
@testable import BitwardenSharedMocks

// MARK: - LoginItemStateTests

struct LoginItemStateTests {
    // MARK: Tests

    /// `desktopAppPairing(for:)` returns `nil` for every URI when the windows-desktop-autotype-ga
    /// feature flag is disabled, so desktop app URIs are displayed like any other URI.
    @Test
    func desktopAppPairing_flagDisabled() {
        let subject = LoginItemState.fixture(isAutotypeGAFeatureFlagEnabled: false)
        #expect(subject.desktopAppPairing(for: UriState(uri: DesktopAutotypePairingURI.fixtureURI)) == nil)
        #expect(subject.desktopAppPairing(for: UriState(uri: "desktopapp://invalid")) == nil)
        #expect(subject.desktopAppPairing(for: UriState(uri: "https://example.com")) == nil)
    }

    /// `desktopAppPairing(for:)` returns the pairing for a desktop app URI, and `nil` for other
    /// URIs, when the windows-desktop-autotype-ga feature flag is enabled.
    @Test
    func desktopAppPairing_flagEnabled() {
        let subject = LoginItemState.fixture(isAutotypeGAFeatureFlagEnabled: true)
        #expect(
            subject.desktopAppPairing(for: UriState(uri: DesktopAutotypePairingURI.fixtureURI))
                == .valid(appName: "Microsoft Teams"),
        )
        #expect(subject.desktopAppPairing(for: UriState(uri: "desktopapp://invalid")) == .invalid)
        #expect(subject.desktopAppPairing(for: UriState(uri: "https://example.com")) == nil)
    }

    /// `generatorEmailWebsite` uses the host of the first URI, even if it's a desktop app URI, when
    /// the windows-desktop-autotype-ga feature flag is disabled. The URI's scheme is kept, so the
    /// host of `desktopapp://autotype?…` is `autotype`.
    @Test
    func generatorEmailWebsite_flagDisabled_usesFirstURI() {
        let subject = LoginItemState.fixture(
            isAutotypeGAFeatureFlagEnabled: false,
            uris: [
                UriState(uri: DesktopAutotypePairingURI.fixtureURI),
                UriState(uri: "https://example.com/login"),
            ],
        )
        #expect(subject.generatorEmailWebsite == "autotype")
    }

    /// `generatorEmailWebsite` returns `nil` when the login only has desktop app URIs and the
    /// windows-desktop-autotype-ga feature flag is enabled.
    @Test
    func generatorEmailWebsite_flagEnabled_onlyDesktopAppURIs() {
        let subject = LoginItemState.fixture(
            isAutotypeGAFeatureFlagEnabled: true,
            uris: [UriState(uri: DesktopAutotypePairingURI.fixtureURI)],
        )
        #expect(subject.generatorEmailWebsite == nil)
    }

    /// `generatorEmailWebsite` returns the host of the first URI that isn't a desktop app URI when
    /// the windows-desktop-autotype-ga feature flag is enabled.
    @Test
    func generatorEmailWebsite_flagEnabled_skipsDesktopAppURIs() {
        let subject = LoginItemState.fixture(
            isAutotypeGAFeatureFlagEnabled: true,
            uris: [
                UriState(uri: DesktopAutotypePairingURI.fixtureURI),
                UriState(uri: "https://example.com/login"),
            ],
        )
        #expect(subject.generatorEmailWebsite == "example.com")
    }

    /// `hasDisplayedDesktopAppURIs` returns whether any of the login's URIs are displayed as desktop
    /// apps, including invalid pairings, which requires the windows-desktop-autotype-ga feature flag.
    @Test
    func hasDisplayedDesktopAppURIs() {
        #expect(!LoginItemState.fixture(isAutotypeGAFeatureFlagEnabled: true).hasDisplayedDesktopAppURIs)
        #expect(
            !LoginItemState.fixture(
                isAutotypeGAFeatureFlagEnabled: true,
                uris: [UriState(uri: "https://example.com")],
            ).hasDisplayedDesktopAppURIs,
        )
        #expect(
            LoginItemState.fixture(
                isAutotypeGAFeatureFlagEnabled: true,
                uris: [
                    UriState(uri: "https://example.com"),
                    UriState(uri: DesktopAutotypePairingURI.fixtureURI),
                ],
            ).hasDisplayedDesktopAppURIs,
        )
        #expect(
            LoginItemState.fixture(
                isAutotypeGAFeatureFlagEnabled: true,
                uris: [UriState(uri: "desktopapp://invalid")],
            ).hasDisplayedDesktopAppURIs,
        )
        #expect(
            !LoginItemState.fixture(
                uris: [UriState(uri: DesktopAutotypePairingURI.fixtureURI)],
            ).hasDisplayedDesktopAppURIs,
        )
    }
}
