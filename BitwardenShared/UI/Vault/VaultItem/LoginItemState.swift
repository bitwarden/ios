import BitwardenKit
import BitwardenResources
import BitwardenSdk
import Foundation

// MARK: - LoginItemState

/// The state for adding a login item.
struct LoginItemState: Equatable {
    // MARK: Properties

    /// Whether the user has permissions to view the cipher's password.
    var canViewPassword: Bool = true

    /// The saved value in autofill settings for the default URI match type.
    var defaultUriMatchTypeSettingsValue: UriMatchType?

    /// Whether the user has permissions to edit the cipher
    var editView: Bool = true

    /// The FIDO2 credentials for the login.
    var fido2Credentials: [Fido2CredentialView] = []

    /// Whether the auth key is visible.
    var isAuthKeyVisible: Bool = false

    /// Whether the `windows-desktop-autotype-ga` feature flag is enabled, which adds support for the
    /// login's desktop app URIs. When disabled, desktop app URIs are handled like any other URI.
    var isAutotypeGAFeatureFlagEnabled: Bool = false

    /// A flag indicating if the password field is visible.
    var isPasswordVisible: Bool = false

    /// A flag indicating if this view has no data to display.
    var isEmpty: Bool {
        username.isEmpty
            && password.isEmpty
            && fido2Credentials.isEmpty
            && totpCode == nil
    }

    /// A flag indicating if the totp feature is available.
    let isTOTPAvailable: Bool

    /// The password for this item.
    var password: String = ""

    /// The password history count, if it exists.
    var passwordHistoryCount: Int?

    /// The date the password was last updated.
    var passwordUpdatedDate: Date?

    /// A toast message to show in the view.
    var toast: Toast?

    /// The TOTP key/code state.
    var totpState: LoginTOTPState

    /// The uris associated with this item. Used with autofill.
    var uris: [UriState] = [UriState()]

    /// The options for URI match types ordered based on menu display.
    var uriMatchTypeOptions: [DefaultableType<UriMatchType>] {
        [
            DefaultableType<UriMatchType>.default,
            DefaultableType<UriMatchType>.custom(UriMatchType.domain),
            DefaultableType<UriMatchType>.custom(UriMatchType.host),
            DefaultableType<UriMatchType>.custom(UriMatchType.exact),
            DefaultableType<UriMatchType>.custom(UriMatchType.never),
            DefaultableType<UriMatchType>.custom(UriMatchType.startsWith),
            DefaultableType<UriMatchType>.custom(UriMatchType.regularExpression),
        ]
    }

    /// The option label for the default uri match type.
    var defaultUriMatchTypeOptionLabel: String {
        guard let defaultUriMatchTypeSettingsValue else {
            return DefaultableType<UriMatchType>.default.localizedName
        }

        let suffix = switch defaultUriMatchTypeSettingsValue {
        case .regularExpression: Localizations.regEx
        case .startsWith: Localizations.startsWith
        default: defaultUriMatchTypeSettingsValue.localizedName
        }

        return Localizations.defaultX(suffix)
    }

    /// The username for this item.
    var username: String = ""

    /// The TOTP Key.
    var authenticatorKey: String {
        totpState.rawAuthenticatorKeyString ?? ""
    }

    /// BitwardenSDK loginView representation of loginItemState.
    var loginView: BitwardenSdk.LoginView {
        BitwardenSdk.LoginView(
            username: username.nilIfEmpty,
            password: password.nilIfEmpty,
            passwordRevisionDate: passwordUpdatedDate,
            uris: uris.compactMap(\.loginUriView).nilIfEmpty,
            totp: authenticatorKey.nilIfEmpty,
            autofillOnPageLoad: nil,
            fido2Credentials: nil,
        )
    }
}

extension LoginItemState {
    /// The website host that's passed to the generator to generate a website username. Desktop app
    /// URIs are skipped when the `windows-desktop-autotype-ga` feature flag is enabled.
    var generatorEmailWebsite: String? {
        uris.first { !(isAutotypeGAFeatureFlagEnabled && $0.isDesktopAppURI) }
            .flatMap { URL(string: $0.uri)?.sanitized.host }
    }

    /// Whether any of the login's URIs are displayed as desktop apps.
    var hasDisplayedDesktopAppURIs: Bool {
        uris.contains { desktopAppPairing(for: $0) != nil }
    }

    /// Returns the desktop app pairing to display for one of the login's URIs, or `nil` if the URI
    /// is displayed like any other URI. Desktop app URIs are only displayed as desktop apps when the
    /// `windows-desktop-autotype-ga` feature flag is enabled.
    ///
    /// - Parameter uriState: One of the login's URIs.
    /// - Returns: The desktop app pairing to display, or `nil` if the URI isn't displayed as a
    ///   desktop app.
    ///
    func desktopAppPairing(for uriState: UriState) -> UriState.DesktopAppPairing? {
        guard isAutotypeGAFeatureFlagEnabled else { return nil }
        return uriState.desktopAppPairing
    }
}

extension LoginItemState: ViewLoginItemState {
    var totpCode: TOTPCodeModel? {
        totpState.codeModel
    }
}
