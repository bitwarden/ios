import BitwardenKit
import BitwardenKitMocks
import Testing

@testable import BitwardenShared
@testable import BitwardenSharedMocks

// MARK: - LoginItemStateTests

struct LoginItemStateTests {
    // MARK: Tests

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
}
