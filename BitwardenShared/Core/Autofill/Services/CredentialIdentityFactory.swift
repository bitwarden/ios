import AuthenticationServices
import BitwardenKit
import BitwardenSdk

/// Protocol of the factory to create credential identities.
protocol CredentialIdentityFactory {
    /// Creates the `ASCredentialIdentity` array from a `CipherView` (it may return empty).
    ///
    /// Identities are created for each of the login's URIs that's used for AutoFill, so the login is
    /// suggested on every site or app it's saved for.
    ///
    /// - Parameters:
    ///   - cipher: The cipher to get the identities from.
    ///   - accountHasPremium: Whether the active account has Premium access.
    ///   - excludeDesktopAppURIs: Whether the login's desktop app URIs are skipped, which is the case
    ///     when the `windows-desktop-autotype-ga` feature flag is enabled.
    /// - Returns: An array of `ASCredentialIdentity` (password or one time code)
    @available(iOS 17.0, *)
    func createCredentialIdentities(
        from cipher: CipherView,
        accountHasPremium: Bool,
        excludeDesktopAppURIs: Bool,
    ) async -> [ASCredentialIdentity]

    /// Creates an `ASPasswordCredentialIdentity` for each of the `cipher`'s login URIs that's used
    /// for AutoFill.
    ///
    /// - Parameters:
    ///   - cipher: Cipher to create the password identities.
    ///   - excludeDesktopAppURIs: Whether the login's desktop app URIs are skipped, which is the case
    ///     when the `windows-desktop-autotype-ga` feature flag is enabled.
    /// - Returns: The password credential identities, or an empty array if they can't be created.
    func createPasswordCredentialIdentities(
        from cipher: CipherView,
        excludeDesktopAppURIs: Bool,
    ) -> [ASPasswordCredentialIdentity]
}

/// Default implementation of `CredentialIdentityFactory` to create credential identities.
struct DefaultCredentialIdentityFactory: CredentialIdentityFactory {
    @available(iOS 17.0, *)
    func createCredentialIdentities(
        from cipher: CipherView,
        accountHasPremium: Bool,
        excludeDesktopAppURIs: Bool,
    ) async -> [ASCredentialIdentity] {
        var identities = [ASCredentialIdentity]()

        let isTotpAuthorized = accountHasPremium || cipher.organizationUseTotp
        if isTotpAuthorized {
            identities.append(
                contentsOf: createOneTimeCodeIdentities(from: cipher, excludeDesktopAppURIs: excludeDesktopAppURIs),
            )
        }

        guard !cipher.hasFido2Credentials || cipher.login?.password != nil else {
            // if this is the case then a passkey credential identity needs to be provided
            // but that's handled differently to improve performance from the SDK.
            return identities
        }

        identities.append(
            contentsOf: createPasswordCredentialIdentities(from: cipher, excludeDesktopAppURIs: excludeDesktopAppURIs),
        )
        return identities
    }

    func createPasswordCredentialIdentities(
        from cipher: BitwardenSdk.CipherView,
        excludeDesktopAppURIs: Bool,
    ) -> [ASPasswordCredentialIdentity] {
        guard let username = cipher.login?.username, !username.isEmpty else {
            return []
        }

        let serviceIdentifiers = createServiceIdentifiers(of: cipher, excludeDesktopAppURIs: excludeDesktopAppURIs)
        return serviceIdentifiers.map { serviceIdentifier in
            ASPasswordCredentialIdentity(
                serviceIdentifier: serviceIdentifier,
                user: username,
                recordIdentifier: cipher.id,
            )
        }
    }

    // MARK: Private

    /// Creates an `ASOneTimeCodeCredentialIdentity` for each of the `cipher`'s login URIs that's
    /// used for AutoFill, if the cipher has a TOTP.
    ///
    /// - Parameters:
    ///   - cipher: The cipher to get the one time code identities.
    ///   - excludeDesktopAppURIs: Whether the login's desktop app URIs are skipped.
    /// - Returns: The one time code credential identities, or an empty array if they can't be created.
    @available(iOS 17.0, *)
    private func createOneTimeCodeIdentities(
        from cipher: CipherView,
        excludeDesktopAppURIs: Bool,
    ) -> [ASCredentialIdentity] {
        guard #available(iOSApplicationExtension 18.0, *), cipher.login?.totp != nil else {
            return []
        }

        let serviceIdentifiers = createServiceIdentifiers(of: cipher, excludeDesktopAppURIs: excludeDesktopAppURIs)
        return serviceIdentifiers.map { serviceIdentifier in
            ASOneTimeCodeCredentialIdentity(
                serviceIdentifier: serviceIdentifier,
                label: cipher.name,
                recordIdentifier: cipher.id,
            )
        }
    }

    /// Creates a service identifier for each of the cipher's login URIs that's used for AutoFill.
    ///
    /// URIs that map to the same service identifier (e.g. `https://example.com` and
    /// `https://example.com/login`, which are both registered as the `example.com` domain) are only
    /// included once. An identifier whose host is already covered by another `.domain` identifier
    /// (e.g. `www.example.com` or `https://example.com/login` when `example.com` is registered) is
    /// skipped, since the system would otherwise list the login once for each matching identifier.
    ///
    /// - Parameters:
    ///   - cipher: The cipher to get the service identifiers from.
    ///   - excludeDesktopAppURIs: Whether the login's desktop app URIs are skipped.
    /// - Returns: The unique service identifiers, in the order of the login's URIs.
    ///
    private func createServiceIdentifiers(
        of cipher: CipherView,
        excludeDesktopAppURIs: Bool,
    ) -> [ASCredentialServiceIdentifier] {
        // Desktop app URIs pair the login with an app on the Bitwarden desktop app and aren't used
        // to autofill on mobile.
        let allServiceIdentifiers = (cipher.login?.uris ?? [])
            .filter { loginUri in !(excludeDesktopAppURIs && loginUri.isDesktopAppURI) }
            .compactMap(\.credentialServiceIdentifier)
        let domainServiceIdentifiers = allServiceIdentifiers.filter { $0.type == .domain }

        var serviceIdentifiers = [ASCredentialServiceIdentifier]()
        for serviceIdentifier in allServiceIdentifiers {
            guard !isCovered(serviceIdentifier, byAnyOf: domainServiceIdentifiers) else { continue }

            let isDuplicate = serviceIdentifiers.contains { existing in
                existing.type == serviceIdentifier.type && existing.identifier == serviceIdentifier.identifier
            }
            if !isDuplicate {
                serviceIdentifiers.append(serviceIdentifier)
            }
        }
        return serviceIdentifiers
    }

    /// Returns whether a service identifier's host is covered by a different `.domain` identifier.
    ///
    /// - Parameters:
    ///   - serviceIdentifier: The service identifier to check.
    ///   - domainServiceIdentifiers: The login's `.domain` service identifiers.
    /// - Returns: `true` if another `.domain` identifier covers the service identifier's host, so the
    ///   service identifier doesn't need to be registered.
    ///
    private func isCovered(
        _ serviceIdentifier: ASCredentialServiceIdentifier,
        byAnyOf domainServiceIdentifiers: [ASCredentialServiceIdentifier],
    ) -> Bool {
        let host: String? = switch serviceIdentifier.type {
        case .domain:
            serviceIdentifier.identifier
        case .URL:
            serviceIdentifier.identifier.httpHost
        default:
            nil
        }
        guard let host else { return false }

        return domainServiceIdentifiers.contains { domainServiceIdentifier in
            // An identifier doesn't cover itself. Identical identifiers are skipped as duplicates.
            let isSameIdentifier = domainServiceIdentifier.type == serviceIdentifier.type
                && domainServiceIdentifier.identifier == serviceIdentifier.identifier
            return !isSameIdentifier && domainServiceIdentifier.covers(host: host)
        }
    }
}
