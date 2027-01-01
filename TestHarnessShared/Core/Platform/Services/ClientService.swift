import BitwardenKit
import BitwardenSdk
import Foundation

// MARK: - ClientService

/// A service that owns the app's `BitwardenSdk` client and provides its mockable client services.
///
/// The TestHarness has no real account, so the client is crypto-initialized for a synthetic,
/// local-only identity that's persisted in the keychain. The same keys, and anything encrypted
/// under them, therefore stay usable across app launches.
///
protocol ClientService: AnyObject { // sourcery: AutoMockable
    /// Returns a `PlatformClientService` for platform tasks, such as Fido2 operations.
    ///
    /// - Returns: A `PlatformClientService` backed by the crypto-initialized SDK client.
    ///
    func platform() async throws -> PlatformClientService

    /// Returns a `VaultClientService` for vault tasks, such as encrypting and decrypting ciphers.
    ///
    /// - Returns: A `VaultClientService` backed by the crypto-initialized SDK client.
    ///
    func vault() async throws -> VaultClientService
}

// MARK: - DefaultClientService

/// The default `ClientService` implementation. Builds a single `BitwardenSdk.Client` per app
/// session the first time it's needed, loading the synthetic identity from the keychain or
/// creating one if none exists yet.
///
actor DefaultClientService: ClientService {
    // MARK: Private Properties

    /// The service used to persist ciphers encrypted under the synthetic identity's key. Cleared
    /// whenever a new identity is created, since its key can't decrypt them.
    private let cipherStorageService: CipherStorageService

    /// The in-flight or completed client bootstrap, cached so concurrent callers share a single
    /// client instead of each creating their own (and possibly their own identity).
    private var clientTask: Task<BitwardenSdk.Client, Error>?

    /// The facade used to persist and reload the synthetic identity across app launches.
    private let keychainServiceFacade: KeychainServiceFacade

    // MARK: Initialization

    /// Initializes a `DefaultClientService`.
    ///
    /// - Parameters:
    ///   - cipherStorageService: The service used to persist ciphers encrypted under the
    ///     synthetic identity's key.
    ///   - keychainServiceFacade: The facade used to persist and reload the synthetic identity
    ///     across app launches.
    ///
    init(
        cipherStorageService: CipherStorageService,
        keychainServiceFacade: KeychainServiceFacade,
    ) {
        self.cipherStorageService = cipherStorageService
        self.keychainServiceFacade = keychainServiceFacade
    }

    // MARK: Methods

    func platform() async throws -> PlatformClientService {
        try await client().platform()
    }

    func vault() async throws -> VaultClientService {
        try await client().vault()
    }

    // MARK: Private

    /// Returns this session's crypto-initialized SDK client, building it on first use.
    private func client() async throws -> BitwardenSdk.Client {
        if let clientTask {
            return try await clientTask.value
        }

        let task = Task { try await makeClient() }
        clientTask = task
        do {
            return try await task.value
        } catch {
            clientTask = nil
            throw error
        }
    }

    /// Loads the synthetic identity persisted from a previous launch, or generates and persists a
    /// new one via the SDK's local-only key-generation primitive if none exists yet.
    private func loadOrCreateIdentity() async throws -> SyntheticIdentity {
        do {
            let identity: SyntheticIdentity = try await keychainServiceFacade.getValue(
                for: PasskeyKeychainItem.syntheticIdentity,
            )
            return identity
        } catch KeychainServiceError.keyNotFound {
            // No identity yet, so fall through and create one. Any other error (a locked device,
            // a missing entitlement, a decode failure) is rethrown rather than treated as "not
            // found", which would otherwise overwrite the identity and wipe stored passkeys.
        }

        let email = Constants.syntheticIdentityEmail
        let password = UUID().uuidString
        let keys = try makeSdkClient().auth().makeRegisterKeys(
            email: email,
            password: password,
            kdf: Kdf.pbkdf2(iterations: Constants.syntheticIdentityKdfIterations),
        )
        let identity = SyntheticIdentity(
            email: email,
            encryptedUserKey: keys.encryptedUserKey,
            kdfIterations: Constants.syntheticIdentityKdfIterations,
            password: password,
            privateKey: keys.keys.private,
            userId: UUID().uuidString,
        )
        try await keychainServiceFacade.setValue(identity, for: PasskeyKeychainItem.syntheticIdentity)
        // The new identity's key can't decrypt anything persisted under the previous one.
        cipherStorageService.save(ciphers: [])
        return identity
    }

    /// Builds this session's SDK client and crypto-initializes it for the synthetic identity.
    private func makeClient() async throws -> BitwardenSdk.Client {
        let identity = try await loadOrCreateIdentity()
        let client = makeSdkClient()
        let kdf = Kdf.pbkdf2(iterations: identity.kdfIterations)
        try await client.crypto().initializeUserCrypto(
            req: InitUserCryptoRequest(
                userId: identity.userId,
                kdfParams: kdf,
                email: identity.email,
                accountCryptographicState: .v1(privateKey: identity.privateKey),
                method: .masterPasswordUnlock(
                    password: identity.password,
                    masterPasswordUnlock: MasterPasswordUnlockData(
                        kdf: kdf,
                        masterKeyWrappedUserKey: identity.encryptedUserKey,
                        salt: identity.email,
                    ),
                ),
                upgradeToken: nil,
            ),
        )
        return client
    }

    /// Builds a new, uninitialized SDK client. Only local-only SDK operations are used, so the
    /// client is pointed at an unreachable server rather than the SDK's production defaults. An
    /// unexpected network call fails instead of reaching a real Bitwarden server.
    private func makeSdkClient() -> BitwardenSdk.Client {
        BitwardenSdk.Client(
            tokenProvider: ClientManagedTokensProvider(),
            settings: ClientSettings(
                identityUrl: "\(Constants.sdkUnreachableServerURL)/identity",
                apiUrl: "\(Constants.sdkUnreachableServerURL)/api",
                userAgent: "Bitwarden_TestHarness",
                deviceType: .iOs,
                deviceIdentifier: nil,
                bitwardenClientVersion: nil,
                bitwardenPackageType: nil,
            ),
            managedSettings: ManagedSettingsBindingClient(),
        )
    }
}
