import AuthenticationServices
import BitwardenKit
import BitwardenSdk

/// Protocol of the factory to create credential identities.
protocol CredentialIdentityFactory {
    /// Creates the `ASCredentialIdentity` array from a `CipherView` (it may return empty).
    /// - Parameters:
    ///   - cipher: The cipher to get the identities from.
    ///   - accountHasPremium: Whether the active account has Premium access.
    ///   - excludeDesktopAppUris: Whether the login's desktop app URIs are skipped, which is the case
    ///     when the `windows-desktop-autotype-ga` feature flag is enabled.
    /// - Returns: An array of `ASCredentialIdentity` (password or one time code)
    @available(iOS 17.0, *)
    func createCredentialIdentities(
        from cipher: CipherView,
        accountHasPremium: Bool,
        excludeDesktopAppUris: Bool,
    ) async -> [ASCredentialIdentity]

    /// Tries to create a `ASPasswordCredentialIdentity` from the given `cipher`
    /// - Parameters:
    ///   - cipher: CIpher to create the password identity.
    ///   - excludeDesktopAppUris: Whether the login's desktop app URIs are skipped, which is the case
    ///     when the `windows-desktop-autotype-ga` feature flag is enabled.
    /// - Returns: The password credential identity or `nil` if it can't be created.
    func tryCreatePasswordCredentialIdentity(
        from cipher: CipherView,
        excludeDesktopAppUris: Bool,
    ) -> ASPasswordCredentialIdentity?
}

/// Default implementation of `CredentialIdentityFactory` to create credential identities.
struct DefaultCredentialIdentityFactory: CredentialIdentityFactory {
    @available(iOS 17.0, *)
    func createCredentialIdentities(
        from cipher: CipherView,
        accountHasPremium: Bool,
        excludeDesktopAppUris: Bool,
    ) async -> [ASCredentialIdentity] {
        var identities = [ASCredentialIdentity]()

        let isTotpAuthorized = accountHasPremium || cipher.organizationUseTotp
        if isTotpAuthorized,
           let oneTimeCodeIdentity = tryCreateOneTimeCodeIdentity(
               from: cipher,
               excludeDesktopAppUris: excludeDesktopAppUris,
           ) {
            identities.append(oneTimeCodeIdentity)
        }

        guard !cipher.hasFido2Credentials || cipher.login?.password != nil else {
            // if this is the case then a passkey credential identity needs to be provided
            // but that's handled differently to improve performance from the SDK.
            return identities
        }

        if let passwordIdentity = tryCreatePasswordCredentialIdentity(
            from: cipher,
            excludeDesktopAppUris: excludeDesktopAppUris,
        ) {
            identities.append(passwordIdentity)
        }
        return identities
    }

    func tryCreatePasswordCredentialIdentity(
        from cipher: BitwardenSdk.CipherView,
        excludeDesktopAppUris: Bool,
    ) -> ASPasswordCredentialIdentity? {
        guard let username = cipher.login?.username, !username.isEmpty,
              let serviceIdentifier = createServiceIdentifierFromFirstLoginUri(
                  of: cipher,
                  excludeDesktopAppUris: excludeDesktopAppUris,
              )
        else {
            return nil
        }

        return ASPasswordCredentialIdentity(
            serviceIdentifier: serviceIdentifier,
            user: username,
            recordIdentifier: cipher.id,
        )
    }

    // MARK: Private

    /// Returns the URI with an `https://` scheme added if it doesn't already have a scheme.
    ///
    /// `httpsNormalized()` isn't used because it would also add `https://` before URIs with a
    /// non-web scheme, such as app URIs (e.g. `iosapp://`), and remove trailing slashes.
    ///
    /// - Parameter uri: The login URI.
    /// - Returns: The URI unchanged if it has a scheme, otherwise the URI prefixed with `https://`.
    ///
    private func addingHttpsSchemeIfNeeded(to uri: String) -> String {
        uri.contains("://") ? uri : "https://" + uri
    }

    /// Gets the service identifier based on the first login uri, if there's one.
    ///
    /// - Parameters:
    ///   - cipher: The cipher to get the service identifier from.
    ///   - excludeDesktopAppUris: Whether the login's desktop app URIs are skipped.
    /// - Returns: The service identifier for the first login URI used for autofill, if there's one.
    ///
    private func createServiceIdentifierFromFirstLoginUri(
        of cipher: CipherView,
        excludeDesktopAppUris: Bool,
    ) -> ASCredentialServiceIdentifier? {
        // Desktop app URIs pair the login with an app on the Bitwarden desktop app and aren't used
        // to autofill on mobile.
        let uris = cipher.login?.uris?.filter { loginUri in
            loginUri.match != .never
                && loginUri.uri.isEmptyOrNil == false
                && !(excludeDesktopAppUris && DesktopAutotypePairingUri.isDesktopAppUri(loginUri.uri))
        }
        guard let firstUri = uris?.first, let uriString = firstUri.uri else {
            return nil
        }

        // Web URIs matched by domain or host are registered as a `.domain` service identifier with the
        // URI's host, so the system matches them regardless of the website's scheme or path. URIs
        // matched exactly or by prefix, regular expressions, and non-web URIs (e.g. app URIs) are
        // registered as a `.URL` service identifier with the URI as it's saved.
        if let host = domainIdentifier(for: uriString, match: firstUri.match) {
            return ASCredentialServiceIdentifier(identifier: host, type: .domain)
        }

        // The system doesn't match a `.URL` service identifier without a scheme (e.g. `www.example.com`)
        // to the website, so add one to an exact match URI that doesn't have one.
        // This is "best effort" fix because we don't know for sure the scheme should be `https://`.
        let urlIdentifier = firstUri.match == .exact ? addingHttpsSchemeIfNeeded(to: uriString) : uriString
        return ASCredentialServiceIdentifier(identifier: urlIdentifier, type: .URL)
    }

    /// Returns the host to register as a `.domain` service identifier for a login URI, if the URI
    /// is matched by domain or host.
    ///
    /// - Parameters:
    ///   - uri: The login URI as it's saved, with or without a scheme.
    ///   - match: The login URI's match type.
    /// - Returns: The lowercased host (without a scheme, port, or path) for a `.domain`, `.host`, or
    ///   default match type, or `nil` if the URI has a different match type or isn't an `http` or
    ///   `https` URI with a host.
    ///
    private func domainIdentifier(for uri: String, match: BitwardenSdk.UriMatchType?) -> String? {
        switch match {
        case .domain, .host, nil:
            break
        case .exact, .never, .regularExpression, .startsWith:
            return nil
        }

        // A URI with surrounding whitespace or without a scheme (e.g. `www.example.com`) may not be
        // parsed for its host, so trim it and add a scheme before parsing.
        let uriWithScheme = addingHttpsSchemeIfNeeded(to: uri.trimmingCharacters(in: .whitespacesAndNewlines))

        guard let url = URL(string: uriWithScheme),
              let scheme = url.scheme?.lowercased(),
              scheme == "http" || scheme == "https",
              let host = url.host, !host.isEmpty else {
            return nil
        }
        return host.lowercased()
    }

    /// Tries to create a one time code credential identity if possible from the `cipher`.
    /// - Parameters:
    ///   - cipher: The cipher to get the one time code identity.
    ///   - excludeDesktopAppUris: Whether the login's desktop app URIs are skipped.
    /// - Returns: An `ASOneTimeCodeCredentialIdentity` if possible, `nil` otherwise.
    @available(iOS 17.0, *)
    private func tryCreateOneTimeCodeIdentity(
        from cipher: CipherView,
        excludeDesktopAppUris: Bool,
    ) -> ASCredentialIdentity? {
        guard #available(iOSApplicationExtension 18.0, *) else {
            return nil
        }

        guard cipher.login?.totp != nil,
              let serviceIdentifier = createServiceIdentifierFromFirstLoginUri(
                  of: cipher,
                  excludeDesktopAppUris: excludeDesktopAppUris,
              )
        else {
            return nil
        }

        return ASOneTimeCodeCredentialIdentity(
            serviceIdentifier: serviceIdentifier,
            label: cipher.name,
            recordIdentifier: cipher.id,
        )
    }
}
