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
    func generatorEmailWebsite_flagEnabled_skipsDesktopAppUris() {
        let subject = LoginItemState.fixture(
            isAutotypeGAFeatureFlagEnabled: true,
            uris: [
                UriState(uri: DesktopAutotypePairingUri.fixtureUri),
                UriState(uri: "https://example.com/login"),
            ],
        )
        #expect(subject.generatorEmailWebsite == "example.com")
    }

    /// `generatorEmailWebsite` returns `nil` when the login only has desktop app URIs and the
    /// windows-desktop-autotype-ga feature flag is enabled.
    @Test
    func generatorEmailWebsite_flagEnabled_onlyDesktopAppUris() {
        let subject = LoginItemState.fixture(
            isAutotypeGAFeatureFlagEnabled: true,
            uris: [UriState(uri: DesktopAutotypePairingUri.fixtureUri)],
        )
        #expect(subject.generatorEmailWebsite == nil)
    }

    /// `generatorEmailWebsite` uses the host of the first URI, even if it's a desktop app URI, when
    /// the windows-desktop-autotype-ga feature flag is disabled.
    @Test
    func generatorEmailWebsite_flagDisabled_usesFirstUri() {
        let subject = LoginItemState.fixture(
            isAutotypeGAFeatureFlagEnabled: false,
            uris: [
                UriState(uri: DesktopAutotypePairingUri.fixtureUri),
                UriState(uri: "https://example.com/login"),
            ],
        )
        #expect(subject.generatorEmailWebsite == "desktopapp")
    }
}
