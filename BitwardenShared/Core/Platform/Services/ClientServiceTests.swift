// swiftlint:disable file_length

import BitwardenKit
import BitwardenKitMocks
import BitwardenSdk
import TestHelpers
import XCTest

@testable import BitwardenShared
@testable import BitwardenSharedMocks

final class ClientServiceTests: BitwardenTestCase { // swiftlint:disable:this type_body_length
    var clientBuilder: MockClientBuilder!
    var configService: MockConfigService!
    var errorReporter: MockErrorReporter!
    var sdkRepositoryFactory: MockSdkRepositoryFactory!
    var sdkStateBridgeStateService: MockSdkStateBridgeStateService!
    var stateService: MockStateService!
    var subject: DefaultClientService!

    // MARK: Setup and Teardown

    override func setUp() {
        super.setUp()

        clientBuilder = MockClientBuilder()
        configService = MockConfigService()
        errorReporter = MockErrorReporter()
        sdkRepositoryFactory = MockSdkRepositoryFactory()
        sdkRepositoryFactory.makeRepositoriesReturnValue = BitwardenSdk.Repositories(
            cipher: nil,
            folder: nil,
            localUserDataKeyState: nil,
            organizationSharedKey: nil,
            send: nil,
            policy: nil,
            organization: nil,
        )
        sdkStateBridgeStateService = MockSdkStateBridgeStateService()
        stateService = MockStateService()
        subject = DefaultClientService(
            clientBuilder: clientBuilder,
            configService: configService,
            errorReporter: errorReporter,
            sdkRepositoryFactory: sdkRepositoryFactory,
            sdkStateBridgeStateService: sdkStateBridgeStateService,
            stateService: stateService,
        )
    }

    override func tearDown() {
        super.tearDown()

        clientBuilder = nil
        configService = nil
        errorReporter = nil
        sdkRepositoryFactory = nil
        sdkStateBridgeStateService = nil
        stateService = nil
        subject = nil
    }

    // MARK: Tests

    /// `auth(for:)` returns a new `AuthClientProtocol` for every user.
    func test_auth() async throws {
        stateService.activeAccount = .fixture(profile: .fixture(userId: "1"))

        let auth = try await subject.auth()
        XCTAssertIdentical(auth, clientBuilder.clients.first?.authClient)

        let user2Auth = try await subject.auth(for: "2")
        XCTAssertNotIdentical(auth, user2Auth)
    }

    /// `auth(for:)` logs an error if there's no accounts and the `isPreAuth` flag isn't set.
    func test_auth_noAccountsNotPreAuth() async throws {
        let auth1 = try await subject.auth()
        let auth2 = try await subject.auth()
        XCTAssertNotIdentical(auth1, auth2)

        XCTAssertEqual(errorReporter.errors.count, 2)
        XCTAssertEqual((errorReporter.errors[0] as NSError).domain, "General Error: Missing isPreAuth")
        XCTAssertEqual((errorReporter.errors[1] as NSError).domain, "General Error: Missing isPreAuth")
    }

    /// `client(for:)` called concurrently doesn't crash.
    func test_client_calledConcurrently() async throws {
        // Calling `client(for:)` concurrently shouldn't throw an exception due to simultaneous
        // access to shared state. Since it's a race condition, running it repeatedly should expose
        // the failure if it's going to fail.
        for _ in 0 ..< 5 {
            async let concurrentTask1 = subject.auth(for: "1")
            async let concurrentTask2 = subject.auth(for: "1")

            _ = try await (concurrentTask1, concurrentTask2)
        }
    }

    /// Tests that `client(for:)` creates a new client if there is no active user/if there are no users.
    /// Also tests that `client(for:)` returns a user's existing client.
    /// Also tests that a `client(for:)` creates a new client if a user doesn't  have one.
    func test_client_multiple_users() async throws {
        // No active user.
        let noActiveUserAuth = try await subject.auth()
        let auth = clientBuilder.clients.first?.authClient
        XCTAssertIdentical(noActiveUserAuth, auth)

        // Creates new client for user that doesn't have one.
        let userAuth = try await subject.auth(for: "1")
        XCTAssertNotIdentical(noActiveUserAuth, userAuth)

        // Creates a new client for a different user.
        let user2Auth = try await subject.auth(for: "2")
        XCTAssertNotIdentical(noActiveUserAuth, user2Auth)
        XCTAssertNotIdentical(userAuth, user2Auth)

        // Returns a user's existing client.
        let userExistingAuthClient = try await subject.auth(for: "1")
        XCTAssertIdentical(userAuth, userExistingAuthClient)
    }

    /// `client(for:)` loads an empty flags dictionary into the SDK.
    @MainActor
    func test_client_loadFlags() async throws {
        configService.configMocker.withResult(ServerConfig(
            date: Date(year: 2024, month: 2, day: 14, hour: 7, minute: 50, second: 0),
            responseModel: ConfigResponseModel(
                communication: nil,
                environment: nil,
                featureStates: [:],
                gitHash: "75238191",
                server: nil,
                version: "2024.4.0",
            ),
        ))

        _ = try await subject.auth(for: "1")

        let client = try XCTUnwrap(clientBuilder.clients.first)
        XCTAssertEqual(
            client.platformClient.loadFlagsReceivedFlags,
            [
                FeatureFlag.enableCipherKeyEncryption.rawValue: true,
                FeatureFlag.p384Passkeys.rawValue: false,
                FeatureFlag.p521Passkeys.rawValue: false,
                FeatureFlag.mlDsaPasskeys.rawValue: false,
            ],
        )
    }

    /// `client(for:)` passes the server's ML-DSA passkeys flag to the SDK.
    @MainActor
    func test_client_loadFlags_mlDsaPasskeysEnabled() async throws {
        configService.configMocker.withResult(ServerConfig(
            date: Date(year: 2024, month: 2, day: 14, hour: 7, minute: 50, second: 0),
            responseModel: ConfigResponseModel(
                communication: nil,
                environment: nil,
                featureStates: [:],
                gitHash: "75238191",
                server: nil,
                version: "2024.4.0",
            ),
        ))
        configService.featureFlagsBool[.mlDsaPasskeys] = true

        _ = try await subject.auth(for: "1")

        let client = try XCTUnwrap(clientBuilder.clients.first)
        XCTAssertEqual(
            client.platformClient.loadFlagsReceivedFlags,
            [
                FeatureFlag.enableCipherKeyEncryption.rawValue: true,
                FeatureFlag.p384Passkeys.rawValue: false,
                FeatureFlag.p521Passkeys.rawValue: false,
                FeatureFlag.mlDsaPasskeys.rawValue: true,
            ],
        )
    }

    /// `client(for:)` passes the server's P-384 passkeys flag to the SDK.
    @MainActor
    func test_client_loadFlags_p384PasskeysEnabled() async throws {
        configService.configMocker.withResult(ServerConfig(
            date: Date(year: 2024, month: 2, day: 14, hour: 7, minute: 50, second: 0),
            responseModel: ConfigResponseModel(
                communication: nil,
                environment: nil,
                featureStates: [:],
                gitHash: "75238191",
                server: nil,
                version: "2024.4.0",
            ),
        ))
        configService.featureFlagsBool[.p384Passkeys] = true

        _ = try await subject.auth(for: "1")

        let client = try XCTUnwrap(clientBuilder.clients.first)
        XCTAssertEqual(
            client.platformClient.loadFlagsReceivedFlags,
            [
                FeatureFlag.enableCipherKeyEncryption.rawValue: true,
                FeatureFlag.p384Passkeys.rawValue: true,
                FeatureFlag.p521Passkeys.rawValue: false,
                FeatureFlag.mlDsaPasskeys.rawValue: false,
            ],
        )
    }

    /// `client(for:)` passes the server's P-521 passkeys flag to the SDK.
    @MainActor
    func test_client_loadFlags_p521PasskeysEnabled() async throws {
        configService.configMocker.withResult(ServerConfig(
            date: Date(year: 2024, month: 2, day: 14, hour: 7, minute: 50, second: 0),
            responseModel: ConfigResponseModel(
                communication: nil,
                environment: nil,
                featureStates: [:],
                gitHash: "75238191",
                server: nil,
                version: "2024.4.0",
            ),
        ))
        configService.featureFlagsBool[.p521Passkeys] = true

        _ = try await subject.auth(for: "1")

        let client = try XCTUnwrap(clientBuilder.clients.first)
        XCTAssertEqual(
            client.platformClient.loadFlagsReceivedFlags,
            [
                FeatureFlag.enableCipherKeyEncryption.rawValue: true,
                FeatureFlag.p384Passkeys.rawValue: false,
                FeatureFlag.p521Passkeys.rawValue: true,
                FeatureFlag.mlDsaPasskeys.rawValue: false,
            ],
        )
    }

    /// `client(for:)` loading flags throws.
    @MainActor
    func test_client_loadFlagsThrows() async throws {
        configService.configMocker.withResult(ServerConfig(
            date: Date(year: 2024, month: 2, day: 14, hour: 7, minute: 50, second: 0),
            responseModel: ConfigResponseModel(
                communication: nil,
                environment: nil,
                featureStates: [:],
                gitHash: "75238191",
                server: nil,
                version: "2024.6.0",
            ),
        ))
        clientBuilder.setupClientOnCreation = { client in
            client.platformClient.loadFlagsThrowableError = BitwardenTestError.example
        }

        _ = try await subject.auth(for: "1")

        XCTAssertEqual(errorReporter.errors as? [BitwardenTestError], [.example])
    }

    /// `client(for:)` does not load flags when config is `nil`.
    @MainActor
    func test_client_doesNotloadFlags() async throws {
        configService.configMocker.withResult(nil)

        _ = try await subject.auth(for: "1")

        let client = try XCTUnwrap(clientBuilder.clients.first)
        XCTAssertNil(client.platformClient.loadFlagsReceivedFlags)
    }

    /// `client(for:)` registers the SDK client managed repositories.
    func test_client_registersClientManagedRepositories() async throws {
        stateService.activeAccount = .fixture(profile: .fixture(userId: "1"))

        let auth = try await subject.auth()
        let client = try XCTUnwrap(clientBuilder.clients.first)
        XCTAssertIdentical(auth, client.authClient)
        XCTAssertTrue(sdkRepositoryFactory.makeRepositoriesCalled)
        XCTAssertNotNil(client.platformClient.mockState.registerClientManagedRepositoriesReceivedRepositories)
    }

    /// `client(for:)` registers a user-scoped `SdkStateBridge` with the SDK's key management
    /// state bridge.
    func test_client_registersKmStateBridge() async throws {
        stateService.activeAccount = .fixture(profile: .fixture(userId: "1"))

        _ = try await subject.auth()
        let client = try XCTUnwrap(clientBuilder.clients.first)
        XCTAssertNotNil(client.kmStateBridgeClient.registerBridgeImplReceivedBridgeImpl)
    }

    /// `configPublisher` loads flags into the SDK.
    @MainActor
    func test_configPublisher_loadFlags() async throws {
        configService.configSubject.send(
            MetaServerConfig(
                isPreAuth: false,
                userId: "1",
                serverConfig: ServerConfig(
                    date: Date(year: 2024, month: 2, day: 14, hour: 7, minute: 50, second: 0),
                    responseModel: ConfigResponseModel(
                        communication: nil,
                        environment: nil,
                        featureStates: [:],
                        gitHash: "75238191",
                        server: nil,
                        version: "2024.4.0",
                    ),
                ),
            ),
        )

        try await waitForAsync {
            guard let client = self.clientBuilder.clients.first else {
                return false
            }
            return client.platformClient.loadFlagsReceivedFlags == [
                FeatureFlag.enableCipherKeyEncryption.rawValue: true,
                FeatureFlag.p384Passkeys.rawValue: false,
                FeatureFlag.p521Passkeys.rawValue: false,
                FeatureFlag.mlDsaPasskeys.rawValue: false,
            ]
        }
    }

    /// `configPublisher` does not load flags into the SDK when the config sent is pre authentication.
    @MainActor
    func test_configPublisher_doesNotloadFlagsWhenIsPreAuth() async throws {
        configService.configSubject.send(
            MetaServerConfig(
                isPreAuth: true,
                userId: "1",
                serverConfig: ServerConfig(
                    date: Date(year: 2024, month: 2, day: 14, hour: 7, minute: 50, second: 0),
                    responseModel: ConfigResponseModel(
                        communication: nil,
                        environment: nil,
                        featureStates: [:],
                        gitHash: "75238191",
                        server: nil,
                        version: "2024.4.0",
                    ),
                ),
            ),
        )

        XCTAssertTrue(clientBuilder.clients.isEmpty)
    }

    /// `configPublisher` does not load flags into the SDK when the config sent doesn't have a user id.
    @MainActor
    func test_configPublisher_doesNotloadFlagsWhenUserIdIsNil() async throws {
        configService.configSubject.send(
            MetaServerConfig(
                isPreAuth: false,
                userId: nil,
                serverConfig: ServerConfig(
                    date: Date(year: 2024, month: 2, day: 14, hour: 7, minute: 50, second: 0),
                    responseModel: ConfigResponseModel(
                        communication: nil,
                        environment: nil,
                        featureStates: [:],
                        gitHash: "75238191",
                        server: nil,
                        version: "2024.4.0",
                    ),
                ),
            ),
        )

        XCTAssertTrue(clientBuilder.clients.isEmpty)
    }

    /// `configPublisher` does not load flags into the SDK when the config sent doesn't have a server config.
    @MainActor
    func test_configPublisher_doesNotloadFlagsWhenServerConfigIsNil() async throws {
        configService.configSubject.send(
            MetaServerConfig(
                isPreAuth: false,
                userId: "1",
                serverConfig: nil,
            ),
        )

        try await waitForAsync {
            !self.clientBuilder.clients.isEmpty
        }

        let client = try XCTUnwrap(clientBuilder.clients.first)
        XCTAssertNil(client.platformClient.loadFlagsReceivedFlags)
    }

    /// `crypto(for:)` returns a new `CryptoClientProtocol` for every user.
    func test_crypto() async throws {
        stateService.activeAccount = .fixture(profile: .fixture(userId: "1"))

        let crypto = try await subject.crypto()

        XCTAssertIdentical(crypto, clientBuilder.clients.first?.cryptoClient)
        let user2Crypto = try await subject.crypto(for: "2")
        XCTAssertNotIdentical(crypto, user2Crypto)
    }

    /// `cryptoSyncHandler(for:)` returns a new `CryptoSyncHandlerClientProtocol` for every user.
    func test_cryptoSyncHandler() async throws {
        stateService.activeAccount = .fixture(profile: .fixture(userId: "1"))

        let cryptoSyncHandler = try await subject.cryptoSyncHandler(for: nil)
        XCTAssertIdentical(cryptoSyncHandler, clientBuilder.clients.first?.cryptoSyncHandlerClient)

        let user2CryptoSyncHandler = try await subject.cryptoSyncHandler(for: "2")
        XCTAssertNotIdentical(cryptoSyncHandler, user2CryptoSyncHandler)
    }

    /// `exporters(for:)` returns a new `ExporterClientProtocol` for every user.
    func test_exporters() async throws {
        stateService.activeAccount = .fixture(profile: .fixture(userId: "1"))

        let exporters = try await subject.exporters()
        XCTAssertIdentical(exporters, clientBuilder.clients.first?.exporterClient)

        let user2Exporters = try await subject.exporters(for: "2")
        XCTAssertNotIdentical(exporters, user2Exporters)
    }

    /// `generators(for:)` returns a new `GeneratorClientsProtocol` for every user.
    func test_generators() async throws {
        stateService.activeAccount = .fixture(profile: .fixture(userId: "1"))

        let generators = try await subject.generators(isPreAuth: false)
        XCTAssertIdentical(generators, clientBuilder.clients.first?.generatorClient)

        let user2Generators = try await subject.generators(for: "2")
        XCTAssertNotIdentical(generators, user2Generators)
    }

    /// `platform(for:)` returns a new `PlatformClientProtocol` for every user.
    func test_platform() async throws {
        stateService.activeAccount = .fixture(profile: .fixture(userId: "1"))

        let platform = try await subject.platform()
        XCTAssertIdentical(platform, clientBuilder.clients.first?.platformClient)

        let user2Platform = try await subject.platform(for: "2")
        XCTAssertNotIdentical(platform, user2Platform)
    }

    /// `policies(for:)` returns a non-nil `PoliciesClientProtocol` for every user.
    func test_policies() async throws {
        stateService.activeAccount = .fixture(profile: .fixture(userId: "1"))

        let policies = try await subject.policies()
        XCTAssertIdentical(policies, clientBuilder.clients.first?.policiesClient)

        let user2Policies = try await subject.policies(for: "2")
        XCTAssertNotIdentical(policies, user2Policies)
    }

    /// `removeClient(for:)` removes a cached client for a user.
    func test_removeClient() async throws {
        stateService.activeAccount = .fixture(profile: .fixture(userId: "1"))

        let crypto = try await subject.crypto()
        let crypto2 = try await subject.crypto()
        // The same client should be returned for subsequent requests.
        XCTAssertIdentical(crypto, crypto2)

        try await subject.removeClient()
        // After removing the client, a new client should be returned for the user.
        let cryptoAfterRemoving = try await subject.crypto()

        XCTAssertNotIdentical(crypto, cryptoAfterRemoving)
    }

    /// `sends(for:)` returns a new `VaultClientProtocol` for every user.
    func test_sends() async throws {
        stateService.activeAccount = .fixture(profile: .fixture(userId: "1"))

        let sends = try await subject.sends()
        XCTAssertIdentical(sends, clientBuilder.clients.first?.sendClient)

        let user2Sends = try await subject.sends(for: "2")
        XCTAssertNotIdentical(sends, user2Sends)
    }

    /// `userCryptoManagement(for:)` returns a new `UserCryptoManagementClientService` for every user.
    func test_userCryptoManagement() async throws {
        stateService.activeAccount = .fixture(profile: .fixture(userId: "1"))

        let userCryptoManagement = try await subject.userCryptoManagement()
        XCTAssertIdentical(userCryptoManagement, clientBuilder.clients.first?.userCryptoManagementClient)

        let user2UserCryptoManagement = try await subject.userCryptoManagement(for: "2")
        XCTAssertNotIdentical(userCryptoManagement, user2UserCryptoManagement)
    }

    /// `vault(for:)` returns a new `VaultClientProtocol` for every user.
    func test_vault() async throws {
        stateService.activeAccount = .fixture(profile: .fixture(userId: "1"))

        let vault = try await subject.vault()
        XCTAssertIdentical(vault, clientBuilder.clients.first?.vaultClient)

        let user2Vault = try await subject.vault(for: "2")
        XCTAssertNotIdentical(vault, user2Vault)
    }
}
