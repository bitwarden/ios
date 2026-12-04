import BitwardenKit
import BitwardenResources
import CryptoKit
import Foundation
import Security

// MARK: - ClientCertificate

/// A resolved client certificate for mTLS: the identity (leaf certificate + private key) plus any
/// intermediate certificates to present alongside it during the TLS handshake.
///
struct ClientCertificate {
    /// The identity containing the leaf certificate and its private key.
    let identity: SecIdentity

    /// The intermediate certificates (excluding the leaf). Presented alongside the identity so
    /// servers that trust only the root CA can build the full certificate chain. Empty when none
    /// are stored.
    let intermediates: [SecCertificate]

    /// A session-scoped `URLCredential` for answering a client-certificate challenge. The
    /// intermediate chain is included so servers that trust only the root CA can build the full
    /// chain — matching how browsers and Android send the entire chain from the PKCS#12 file.
    var urlCredential: URLCredential {
        URLCredential(
            identity: identity,
            certificates: intermediates.isEmpty ? nil : intermediates,
            persistence: .forSession,
        )
    }
}

// MARK: - ClientCertificateService

/// A service for managing client certificates used for mTLS authentication.
///
protocol ClientCertificateService: AnyObject { // sourcery: AutoMockable
    /// Gets the client certificate (identity plus intermediate chain) for the current environment.
    ///
    /// The environment service determines which URLs are active (pre-auth or logged-in account),
    /// so this returns the correct certificate for the current context. The intermediate
    /// certificates are presented alongside the identity during the TLS handshake so that servers
    /// configured to trust only the root CA can still build the full certificate chain — mirroring
    /// how browsers and Android send the entire chain from the PKCS#12 file.
    ///
    /// - Returns: The resolved client certificate, or `nil` if none is configured.
    ///
    func getClientCertificate() async -> ClientCertificate?

    /// Import a client certificate from PKCS#12 data.
    ///
    /// Parses the certificate, stores the identity in the Keychain, and returns the SHA-256
    /// fingerprint of the imported certificate.
    ///
    /// - Parameters:
    ///   - data: The PKCS#12 certificate data.
    ///   - password: The password for the certificate.
    ///   - alias: The human-readable label to associate with the certificate.
    /// - Returns: The SHA-256 fingerprint of the imported certificate.
    /// - Throws: An error if the certificate cannot be imported.
    ///
    func importCertificate(
        data: Data,
        password: String,
        alias: String,
    ) async throws -> String

    /// Removes the client certificate with the given fingerprint from the Keychain if no other
    /// account still references it.
    ///
    /// - Parameter fingerprint: The SHA-256 fingerprint of the certificate to remove.
    ///
    /// sourcery: useSelectorName
    func removeCertificate(fingerprint: String) async throws

    /// Removes the client certificate for a specific user account.
    ///
    /// Used during account logout to clean up certificate data. Reads the certificate fingerprint
    /// from the account's stored environment URLs and deletes the Keychain identity only if no
    /// other account still references it.
    ///
    /// - Parameter userId: The user ID of the account being removed.
    ///
    /// sourcery: useSelectorName
    func removeCertificate(userId: String) async throws
}

// MARK: - DefaultClientCertificateService

/// Default implementation of the `ClientCertificateService`.
///
final class DefaultClientCertificateService: ClientCertificateService {
    // MARK: Private Properties

    /// The service used to manage environment URLs (handles pre-auth vs active account).
    private let environmentService: EnvironmentService

    /// The service used by the application to manage environment URL state.
    private let environmentStateService: EnvironmentStateService

    /// The service used by the application to report non-fatal errors.
    private let errorReporter: ErrorReporter

    /// The repository used to store certificate data in the keychain.
    private let keychainRepository: KeychainRepository

    /// The service used to manage application state.
    private let stateService: StateService

    // MARK: Initialization

    /// Initialize a `DefaultClientCertificateService`.
    ///
    /// - Parameters:
    ///   - environmentService: The service used to manage environment URLs.
    ///   - environmentStateService: The service used by the application to manage environment URL state.
    ///   - errorReporter: The service used by the application to report non-fatal errors.
    ///   - keychainRepository: The repository used to store sensitive certificate data in the Keychain.
    ///   - stateService: The service used to manage application state.
    ///
    init(
        environmentService: EnvironmentService,
        environmentStateService: EnvironmentStateService,
        errorReporter: ErrorReporter,
        keychainRepository: KeychainRepository,
        stateService: StateService,
    ) {
        self.environmentService = environmentService
        self.environmentStateService = environmentStateService
        self.errorReporter = errorReporter
        self.keychainRepository = keychainRepository
        self.stateService = stateService
    }

    // MARK: Methods

    func getClientCertificate() async -> ClientCertificate? {
        guard let fingerprint = environmentService.clientCertificateFingerprint,
              !fingerprint.isEmpty else {
            return nil
        }

        let identity: SecIdentity
        do {
            guard let stored = try await keychainRepository.getClientCertificateIdentity(
                fingerprint: fingerprint,
            ) else {
                return nil
            }
            identity = stored
        } catch {
            errorReporter.log(error: error)
            return nil
        }

        // The intermediate chain is best-effort: if it can't be read, still present the leaf
        // identity alone so configurations that don't require the chain keep working.
        let intermediates: [SecCertificate]
        do {
            let chainData = try await keychainRepository.getClientCertificateChain(fingerprint: fingerprint) ?? []
            intermediates = chainData.compactMap { SecCertificateCreateWithData(nil, $0 as CFData) }
        } catch {
            errorReporter.log(error: error)
            intermediates = []
        }

        return ClientCertificate(identity: identity, intermediates: intermediates)
    }

    func importCertificate(
        data: Data,
        password: String,
        alias: String,
    ) async throws -> String {
        let importOptions: [String: Any] = [
            kSecImportExportPassphrase as String: password,
        ]

        var importResult: CFArray?
        let status = SecPKCS12Import(data as CFData, importOptions as CFDictionary, &importResult)

        if status == errSecAuthFailed {
            throw ClientCertificateError.invalidPassword
        }

        guard status == errSecSuccess,
              let importArray = importResult as? [[String: Any]],
              let firstItem = importArray.first,
              let identityRef = firstItem[kSecImportItemIdentity as String] else {
            throw ClientCertificateError.invalidCertificate
        }

        // SecIdentity is a CoreFoundation type; use CFTypeRef bridge instead of conditional cast.
        let identity = identityRef as! SecIdentity // swiftlint:disable:this force_cast
        let leafData = try leafCertificateData(for: identity)
        let fingerprint = sha256Fingerprint(for: leafData)

        // Extract the intermediate certificates (excluding the leaf) so they can be presented
        // during the TLS handshake. Servers that trust only the root CA need these to build the
        // full certificate chain — matching browser and Android behavior.
        let chain = firstItem[kSecImportItemCertChain as String] as? [SecCertificate] ?? []
        let intermediates = chain
            .map { SecCertificateCopyData($0) as Data }
            .filter { $0 != leafData }

        // Only add to Keychain if this certificate isn't already stored.
        // Multiple users may share the same certificate — keyed by fingerprint, not userId.
        let existing = try await keychainRepository.getClientCertificateIdentity(fingerprint: fingerprint)
        if existing == nil {
            try await keychainRepository.setClientCertificateIdentity(identity, fingerprint: fingerprint)
        }

        // Persist the chain unconditionally (even when the identity already exists) so re-importing
        // a certificate refreshes it. Skip empty chains to avoid storing an empty entry.
        if !intermediates.isEmpty {
            try await keychainRepository.setClientCertificateChain(intermediates, fingerprint: fingerprint)
        }

        return fingerprint
    }

    func removeCertificate(fingerprint: String) async throws {
        // Only delete the Keychain item if no other account still references this certificate.
        let inUse = await isFingerprintInUse(fingerprint)
        if !inUse {
            try await keychainRepository.deleteClientCertificateIdentity(fingerprint: fingerprint)
            try await keychainRepository.deleteClientCertificateChain(fingerprint: fingerprint)
        }
    }

    func removeCertificate(userId: String) async throws {
        // Read the fingerprint from the account's stored environment URLs.
        let environmentURLs = try await environmentStateService.getEnvironmentURLs(userId: userId)
        let fingerprint = environmentURLs?.clientCertificateFingerprint

        guard let fingerprint else { return }

        // Only delete the Keychain item if no other account still references this certificate.
        let inUse = await isFingerprintInUse(fingerprint, excludingUserId: userId)
        if !inUse {
            try await keychainRepository.deleteClientCertificateIdentity(fingerprint: fingerprint)
            try await keychainRepository.deleteClientCertificateChain(fingerprint: fingerprint)
        }
    }

    // MARK: Private

    /// Returns the DER-encoded data of the leaf certificate within a SecIdentity.
    ///
    private func leafCertificateData(for identity: SecIdentity) throws -> Data {
        var certificate: SecCertificate?
        let status = SecIdentityCopyCertificate(identity, &certificate)
        guard status == errSecSuccess, let cert = certificate else {
            throw ClientCertificateError.invalidCertificate
        }
        return SecCertificateCopyData(cert) as Data
    }

    /// Computes the SHA-256 fingerprint of DER-encoded certificate data.
    ///
    private func sha256Fingerprint(for data: Data) -> String {
        SHA256.hash(data: data).compactMap { String(format: "%02x", $0) }.joined()
    }

    /// Returns whether any account's environment URLs still reference the given fingerprint.
    ///
    /// - Parameters:
    ///   - fingerprint: The certificate fingerprint to check.
    ///   - excludingUserId: An optional user ID to exclude from the check (e.g., the account being removed).
    ///
    private func isFingerprintInUse(_ fingerprint: String, excludingUserId: String? = nil) async -> Bool {
        // Check the pre-auth environment URLs.
        let preAuthURLs = await environmentStateService.getPreAuthEnvironmentURLs()
        if preAuthURLs?.clientCertificateFingerprint == fingerprint {
            return true
        }

        // Check all regular accounts' environment URLs.
        let accounts = await (try? stateService.getAccounts()) ?? []
        for account in accounts {
            let accountUserId = account.profile.userId
            if let excludingUserId, accountUserId == excludingUserId { continue }
            let accountURLs = try? await environmentStateService.getEnvironmentURLs(userId: accountUserId)
            if accountURLs?.clientCertificateFingerprint == fingerprint { return true }
        }

        return false
    }
}

// MARK: - ClientCertificateError

/// Errors that can occur when working with client certificates.
///
enum ClientCertificateError: Error, LocalizedError {
    /// The certificate data is invalid or cannot be parsed.
    case invalidCertificate

    /// The certificate password is incorrect.
    case invalidPassword

    /// The certificate has expired.
    case certificateExpired

    var errorDescription: String? {
        switch self {
        case .invalidCertificate:
            Localizations.theCertificateFileIsInvalidOrCorrupted
        case .invalidPassword:
            Localizations.theCertificatePasswordIsIncorrect
        case .certificateExpired:
            Localizations.theCertificateHasExpired
        }
    }
}
