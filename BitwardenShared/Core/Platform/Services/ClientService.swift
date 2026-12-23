// swiftlint:disable file_length

import BitwardenKit
import BitwardenSdk

/// A protocol for the service that handles common client functionality such as encryption and
/// decryption.
///
protocol ClientService {
    // MARK: Methods

    /// Returns a `AuthClientService` for auth data tasks.
    ///
    /// - Parameters:
    ///   - userId: The user ID mapped to the client instance.
    ///   - isPreAuth: Whether the client is being used for a user prior to authentication (when
    ///     the user's ID doesn't yet exist).
    /// - Returns: A `AuthClientService` for auth data tasks.
    ///
    func auth(for userId: String?, isPreAuth: Bool) async throws -> AuthClientService

    /// Returns a `CryptoClientProtocol` for crypto data tasks.
    ///
    /// - Parameter userId: The user ID mapped to the client instance.
    /// - Returns: A `CryptoClientProtocol` for crypto data tasks.
    ///
    func crypto(for userId: String?) async throws -> CryptoClientProtocol

    /// Returns a `CryptoSyncHandlerClientProtocol` for the key management work that runs on sync.
    ///
    /// - Parameter userId: The user ID mapped to the client instance.
    /// - Returns: A `CryptoSyncHandlerClientProtocol` for the key management work that runs on sync.
    ///
    func cryptoSyncHandler(for userId: String?) async throws -> CryptoSyncHandlerClientProtocol

    /// Returns a `ExporterClientProtocol` for vault export data tasks.
    ///
    /// - Parameter userId: The user ID mapped to the client instance.
    /// - Returns: A `ExporterClientProtocol` for vault export data tasks.
    ///
    func exporters(for userId: String?) async throws -> ExporterClientProtocol

    /// Returns a `GeneratorClientsProtocol` for generator data tasks.
    ///
    /// - Parameters:
    ///   - userId: The user ID mapped to the client instance.
    ///   - isPreAuth: Whether the client is being used for a user prior to authentication (when
    ///     the user's ID doesn't yet exist).
    /// - Returns: A `GeneratorClientsProtocol` for generator data tasks.
    ///
    func generators(for userId: String?, isPreAuth: Bool) async throws -> GeneratorClientsProtocol

    /// Returns a `PlatformClientService` for client platform tasks.
    ///
    /// - Parameters:
    ///   - userId: The user ID mapped to the client instance.
    ///   - isPreAuth: Whether the client is being used for a user prior to authentication (when
    ///     the user's ID doesn't yet exist).
    /// - Returns: A `PlatformClientService` for client platform tasks.
    ///
    func platform(for userId: String?, isPreAuth: Bool) async throws -> PlatformClientService

    /// Returns a `PoliciesClientProtocol` for policy data tasks.
    ///
    /// - Parameter userId: The user ID mapped to the client instance.
    /// - Returns: A `PoliciesClientProtocol` for policy data tasks.
    ///
    func policies(for userId: String?) async throws -> PoliciesClientProtocol

    /// Removes the user's client from memory.
    ///
    /// - Parameter userId: The user's ID.
    ///
    func removeClient(for userId: String?) async throws

    /// Returns a `SendClientProtocol` for send data tasks.
    ///
    /// - Parameter userId: The user ID mapped to the client instance.
    /// - Returns: A `SendClientProtocol` for vault data tasks.
    ///
    func sends(for userId: String?) async throws -> SendClientProtocol

    /// Returns a `UserCryptoManagementClientService` for SDK-managed user crypto state tasks.
    ///
    /// - Parameter userId: The user ID mapped to the client instance.
    /// - Returns: A `UserCryptoManagementClientService` for SDK-managed user crypto state tasks.
    ///
    func userCryptoManagement(for userId: String?) async throws -> UserCryptoManagementClientService

    /// Returns a `VaultClientService` for vault data tasks.
    ///
    /// - Parameter userId: The user ID mapped to the client instance.
    /// - Returns: A `VaultClientService` for vault data tasks.
    ///
    func vault(for userId: String?) async throws -> VaultClientService
}

// MARK: Extension

extension ClientService {
    /// Returns a `AuthClientService` for auth data tasks.
    ///
    /// - Parameter isPreAuth: Whether the client is being used for a user prior to authentication
    ///     (when the user's ID doesn't yet exist).
    ///
    func auth(isPreAuth: Bool = false) async throws -> AuthClientService {
        try await auth(for: nil, isPreAuth: isPreAuth)
    }

    /// Returns a `CryptoClientProtocol` for crypto data tasks.
    ///
    func crypto() async throws -> CryptoClientProtocol {
        try await crypto(for: nil)
    }

    /// Returns a `ExporterClientProtocol` for vault export data tasks.
    ///
    func exporters() async throws -> ExporterClientProtocol {
        try await exporters(for: nil)
    }

    /// Returns a `GeneratorClientsProtocol` for generator data tasks.
    ///
    /// - Parameter isPreAuth: Whether the client is being used for a user prior to authentication
    ///     (when the user's ID doesn't yet exist). This primarily will happen in SSO flows.
    ///
    func generators(isPreAuth: Bool = false) async throws -> GeneratorClientsProtocol {
        try await generators(for: nil, isPreAuth: isPreAuth)
    }

    /// Returns a `PoliciesClientProtocol` for policy data tasks.
    ///
    func policies() async throws -> PoliciesClientProtocol {
        try await policies(for: nil)
    }

    /// Returns a `PlatformClientService` for client platform tasks.
    ///
    /// - Parameter isPreAuth: Whether the client is being used for a user prior to authentication
    ///     (when the user's ID doesn't yet exist).
    func platform(isPreAuth: Bool = false) async throws -> PlatformClientService {
        try await platform(for: nil, isPreAuth: isPreAuth)
    }

    /// Removes the active user's client from memory.
    ///
    func removeClient() async throws {
        try await removeClient(for: nil)
    }

    /// Returns a `SendClientProtocol` for send data tasks.
    ///
    func sends() async throws -> SendClientProtocol {
        try await sends(for: nil)
    }

    /// Returns a `UserCryptoManagementClientService` for SDK-managed user crypto state tasks.
    ///
    func userCryptoManagement() async throws -> UserCryptoManagementClientService {
        try await userCryptoManagement(for: nil)
    }

    /// Returns a `VaultClientService` for vault data tasks.
    ///
    func vault() async throws -> VaultClientService {
        try await vault(for: nil)
    }
}

// MARK: - DefaultClientService

/// A default `ClientService` implementation. This is a thin wrapper around the SDK `Client` so that
/// it can be swapped to a mock instance during tests.
///
actor DefaultClientService: ClientService {
    // MARK: Private properties

    /// A helper object that builds a Bitwarden SDK `Client`.
    private let clientBuilder: ClientBuilder

    /// The service to get server-specified configuration.
    private let configService: ConfigService

    /// The service used by the application to report non-fatal errors.
    private let errorReporter: ErrorReporter

    /// The factory to create SDK repositories.
    private let sdkRepositoryFactory: SdkRepositoryFactory

    /// The service used to manage the account state the SDK state bridge reads from and writes to.
    private let sdkStateBridgeStateService: SdkStateBridgeStateService

    /// The service used by the application to manage account state.
    private let stateService: StateService

    /// An array of user IDs and their associated client.
    private var userClientArray = [String: BitwardenSdkClient]()

    // MARK: Initialization

    /// Initialize a `DefaultClientService`.
    ///
    /// - Parameters:
    ///   - clientBuilder: A helper object that builds a Bitwarden SDK `Client`.
    ///   - configService: The service to get server-specified configuration.
    ///   - errorReporter: The service used by the application to report non-fatal errors.
    ///   - sdkRepositoryFactory: The factory to create SDK repositories.
    ///   - sdkStateBridgeStateService: The service used to manage the account state the SDK state
    ///     bridge reads from and writes to.
    ///   - stateService: The service used by the application to manage account state.
    ///
    init(
        clientBuilder: ClientBuilder,
        configService: ConfigService,
        errorReporter: ErrorReporter,
        sdkRepositoryFactory: SdkRepositoryFactory,
        sdkStateBridgeStateService: SdkStateBridgeStateService,
        stateService: StateService,
    ) {
        self.clientBuilder = clientBuilder
        self.configService = configService
        self.errorReporter = errorReporter
        self.sdkRepositoryFactory = sdkRepositoryFactory
        self.sdkStateBridgeStateService = sdkStateBridgeStateService
        self.stateService = stateService

        Task {
            for await result in await configService.configPublisher() {
                guard let result,
                      !result.isPreAuth,
                      let userId = result.userId else {
                    continue
                }

                try? await loadFlags(result.serverConfig, for: client(for: userId))
            }
        }
    }

    // MARK: Methods

    func auth(for userId: String?, isPreAuth: Bool = false) async throws -> AuthClientService {
        try await client(for: userId, isPreAuth: isPreAuth).auth()
    }

    func crypto(for userId: String?) async throws -> CryptoClientProtocol {
        try await client(for: userId).crypto()
    }

    func cryptoSyncHandler(for userId: String?) async throws -> CryptoSyncHandlerClientProtocol {
        try await client(for: userId).cryptoSyncHandler()
    }

    func exporters(for userId: String?) async throws -> ExporterClientProtocol {
        try await client(for: userId).exporters()
    }

    func generators(for userId: String?, isPreAuth: Bool = false) async throws -> GeneratorClientsProtocol {
        try await client(for: userId, isPreAuth: isPreAuth).generators()
    }

    func platform(for userId: String?, isPreAuth: Bool = false) async throws -> PlatformClientService {
        try await client(for: userId, isPreAuth: isPreAuth).platform()
    }

    func policies(for userId: String?) async throws -> PoliciesClientProtocol {
        try await client(for: userId).policies()
    }

    func removeClient(for userId: String?) async throws {
        let userId = try await stateService.getAccountIdOrActiveId(userId: userId)
        userClientArray.removeValue(forKey: userId)
    }

    func sends(for userId: String?) async throws -> SendClientProtocol {
        try await client(for: userId).sends()
    }

    func userCryptoManagement(for userId: String?) async throws -> UserCryptoManagementClientService {
        try await client(for: userId).userCryptoManagement()
    }

    func vault(for userId: String?) async throws -> VaultClientService {
        try await client(for: userId).vault()
    }

    // MARK: Private methods

    /// Returns a user's client if it exists. If the user has no client, create one and map it to their user ID.
    ///
    ///
    /// If there is no active user/there are no accounts, return a new client.
    /// This could occur if the app is launched from a fresh install.
    ///
    /// - Parameters:
    ///   - userId: A user ID for which a `Client` is mapped to or will be mapped to.
    ///   - isPreAuth: Whether the client is being used for a user prior to authentication (when
    ///     the user's ID doesn't yet exist).
    /// - Returns: A user's client.
    ///
    private func client(for userId: String?, isPreAuth: Bool = false) async throws -> BitwardenSdkClient {
        guard !isPreAuth else {
            // If this client is being used for a new user prior to authentication, a user ID doesn't
            // exist for the user to map the client to, so return a new client.
            return await clientBuilder.buildClient()
        }

        do {
            let userId = try await stateService.getAccountIdOrActiveId(userId: userId)

            // If the user has a client, return it.
            guard let client = userClientArray[userId] else {
                // If not, create one, map it to the user, then return it.
                let newClient = await createAndMapClient(for: userId)

                await configureNewClient(newClient, for: userId)

                return newClient
            }
            return client
        } catch StateServiceError.noAccounts, StateServiceError.noActiveAccount {
            // If there's no accounts nor an active account, `isPreAuth` should be set. But to be
            // safe, return a new client here and log an error for the missing `isPreAuth` parameter.
            errorReporter.log(
                error: BitwardenError.generalError(
                    type: "Missing isPreAuth",
                    message: "DefaultClientService.client(for:) was called without the isPreAuth " +
                        "flag set and there's no active account. Consider if isPreAuth should be " +
                        "set in this scenario.",
                ),
            )
            return await clientBuilder.buildClient()
        }
    }

    /// Configures a new SDK client.
    /// - Parameters:
    ///   - client: The SDK client to configure.
    ///   - userId: The user ID the SDK client instance belongs to.
    func configureNewClient(_ client: BitwardenSdkClient, for userId: String) async {
        client.kmStateBridge().registerBridgeImpl(bridgeImpl: SdkStateBridge(
            errorReporter: errorReporter,
            stateService: sdkStateBridgeStateService,
            userId: userId,
        ))
        client.platform().state().registerClientManagedRepositories(
            repositories: sdkRepositoryFactory.makeRepositories(userId: userId),
        )

        // Get the current config and load the flags.
        let config = await configService.getConfig()
        await loadFlags(config, for: client)
    }

    /// Creates a new client and maps it to an ID.
    ///
    /// - Parameter userId: A user ID that the new client is being mapped to.
    ///
    private func createAndMapClient(for userId: String) async -> BitwardenSdkClient {
        let client = await clientBuilder.buildClient()
        userClientArray.updateValue(client, forKey: userId)
        return client
    }

    /// Loads the flags into the SDK.
    /// - Parameter config: Config to update the flags.
    private func loadFlags(_ config: ServerConfig?, for client: BitwardenSdkClient) async {
        do {
            guard config != nil else {
                return
            }

            let p384PasskeysEnabled: Bool = await configService.getFeatureFlag(.p384Passkeys)
            let p521PasskeysEnabled: Bool = await configService.getFeatureFlag(.p521Passkeys)
            let mlDsaPasskeysEnabled: Bool = await configService.getFeatureFlag(.mlDsaPasskeys)
            try await client.platform().loadFlags(flags: [
                FeatureFlag.enableCipherKeyEncryption.rawValue: true,
                FeatureFlag.p384Passkeys.rawValue: p384PasskeysEnabled,
                FeatureFlag.p521Passkeys.rawValue: p521PasskeysEnabled,
                FeatureFlag.mlDsaPasskeys.rawValue: mlDsaPasskeysEnabled,
            ])
        } catch {
            errorReporter.log(error: error)
        }
    }
}

// MARK: - BitwardenSdkClient

/// A protocol that exposed the SDK `ClientProtocol` methods.
///
protocol BitwardenSdkClient {
    /// Returns auth operations.
    func auth() -> AuthClientService

    /// Returns crypto operations.
    func crypto() -> CryptoClientProtocol

    /// Returns the crypto sync handler, which runs the key management work on sync.
    func cryptoSyncHandler() -> CryptoSyncHandlerClientProtocol

    ///  Returns exporters.
    func exporters() -> ExporterClientProtocol

    /// Returns generator operations.
    func generators() -> GeneratorClientsProtocol

    /// Returns the key management state bridge client, used to register the app's
    /// `StateBridgeForeignImpl` implementation so the SDK can read/write mobile state directly.
    func kmStateBridge() -> StateBridgeClientProtocol

    /// Returns platform operations.
    func platform() -> PlatformClientService

    /// Returns policy operations.
    func policies() -> PoliciesClientProtocol

    /// Returns sends operations.
    func sends() -> SendClientProtocol

    /// Returns SDK-managed user crypto state operations.
    func userCryptoManagement() -> UserCryptoManagementClientService

    /// Returns vault operations.
    func vault() -> VaultClientService
}

// MARK: BitwardenSdkClient Extension

extension Client: BitwardenSdkClient {
    func auth() -> AuthClientService {
        auth() as AuthClient
    }

    func crypto() -> CryptoClientProtocol {
        crypto() as CryptoClient
    }

    func cryptoSyncHandler() -> CryptoSyncHandlerClientProtocol {
        cryptoSyncHandler() as CryptoSyncHandlerClient
    }

    func exporters() -> ExporterClientProtocol {
        exporters() as ExporterClient
    }

    func generators() -> GeneratorClientsProtocol {
        generators() as GeneratorClients
    }

    func kmStateBridge() -> StateBridgeClientProtocol {
        kmStateBridge() as StateBridgeClient
    }

    func platform() -> PlatformClientService {
        platform() as PlatformClient
    }

    func policies() -> PoliciesClientProtocol {
        policies() as PoliciesClient
    }

    func sends() -> SendClientProtocol {
        sends() as SendClient
    }

    func userCryptoManagement() -> UserCryptoManagementClientService {
        userCryptoManagement() as UserCryptoManagementClient
    }

    func vault() -> VaultClientService {
        vault() as VaultClient
    }
}
