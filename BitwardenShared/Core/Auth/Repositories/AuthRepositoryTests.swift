import BitwardenKit
import BitwardenKitMocks
import BitwardenSdk
import BitwardenSdkMocks
import SwiftUI
import TestHelpers
import XCTest

@testable import BitwardenShared
@testable import BitwardenSharedMocks

@MainActor
class AuthRepositoryTests: BitwardenTestCase { // swiftlint:disable:this type_body_length
    // MARK: Properties

    var accountAPIService: APIService!
    var appContextHelper: MockAppContextHelper!
    var appIDSettingsStore: MockAppIDSettingsStore!
    var authService: MockAuthService!
    var biometricsRepository: MockBiometricsRepository!
    var changeKdfService: MockChangeKdfService!
    var client: MockHTTPClient!
    var clientCertificateService: MockClientCertificateService!
    var clientRegistration: MockRegistrationClientProtocol!
    var clientService: MockClientService!
    var configService: MockConfigService!
    var environmentService: MockEnvironmentService!
    var environmentStateService: MockEnvironmentStateService!
    var errorReporter: MockErrorReporter!
    var fillAssistRepository: MockFillAssistRepository!
    var flightRecorder: MockFlightRecorder!
    var keyConnectorService: MockKeyConnectorService!
    var keychainService: MockKeychainRepository!
    var organizationService: MockOrganizationService!
    var policyService: MockPolicyService!
    var subject: DefaultAuthRepository!
    var stateService: MockStateService!
    var syncService: MockSyncService!
    var trustDeviceService: MockTrustDeviceService!
    var userSessionStateService: MockUserSessionStateService!
    var vaultTimeoutService: MockVaultTimeoutService!

    let anneAccount = Account
        .fixture(
            profile: .fixture(
                avatarColor: "175DDC",
                email: "Anne.Account@bitwarden.com",
                name: "Anne Account",
                userId: "1",
            ),
        )

    let beeAccount = Account
        .fixture(
            profile: .fixture(
                avatarColor: "175DDC",
                email: "bee.account@bitwarden.com",
                userId: "2",
            ),
        )

    let claimedAccount = Account
        .fixture(
            profile: .fixture(
                avatarColor: "175DDC",
                email: "claims@bitwarden.com",
                userId: "3",
            ),
        )

    let empty = Account
        .fixture(
            profile: .fixture(
                avatarColor: "175DDC",
                email: "",
                userId: "4",
            ),
        )

    let shortEmail = Account
        .fixture(
            profile: .fixture(
                avatarColor: "175DDC",
                email: "a@gmail.com",
                userId: "5",
            ),
        )

    let shortName = Account
        .fixture(
            profile: .fixture(
                avatarColor: "175DDC",
                email: "aj@gmail.com",
                name: "AJ",
                userId: "6",
            ),
        )

    // MARK: Setup & Teardown

    override func setUp() { // swiftlint:disable:this function_body_length
        super.setUp()

        appContextHelper = MockAppContextHelper()
        appIDSettingsStore = MockAppIDSettingsStore()
        client = MockHTTPClient()
        clientService = MockClientService()
        accountAPIService = APIService(client: client)
        authService = MockAuthService()
        biometricsRepository = MockBiometricsRepository()
        changeKdfService = MockChangeKdfService()
        clientCertificateService = MockClientCertificateService()
        clientRegistration = MockRegistrationClientProtocol()
        configService = MockConfigService()
        environmentService = MockEnvironmentService.withDefaults()
        environmentStateService = MockEnvironmentStateService()
        errorReporter = MockErrorReporter()
        fillAssistRepository = MockFillAssistRepository()
        flightRecorder = MockFlightRecorder()
        keyConnectorService = MockKeyConnectorService()
        keychainService = MockKeychainRepository()
        organizationService = MockOrganizationService()
        policyService = MockPolicyService()
        stateService = MockStateService()
        syncService = MockSyncService()
        trustDeviceService = MockTrustDeviceService()
        userSessionStateService = MockUserSessionStateService()
        vaultTimeoutService = MockVaultTimeoutService()

        biometricsRepository.getBiometricUnlockStatusReturnValue = .notAvailable
        biometricsRepository.getUserAuthKeyReturnValue = "UserAuthKey"
        clientService.mockAuth.hashPasswordReturnValue = "hash password"
        clientService.mockAuth.makeRegisterKeysReturnValue = RegisterKeyResponse(
            masterPasswordHash: "masterPasswordHash",
            encryptedUserKey: "encryptedUserKey",
            keys: RsaKeyPair(public: "public", private: "private"),
        )
        clientService.mockAuth.registrationReturnValue = clientRegistration
        clientRegistration.postKeysForJitPasswordRegistrationReturnValue = .fixture()
        configService.featureFlagsBool[.accountEncryptionV2JITPassword] = true
        // Default the user-session-key-sharing preference to opted-out so `unlockVault(...)`'s
        // capture gate reads a well-defined value in tests that don't otherwise care about it.
        keychainService.getUserAuthKeyValueReturnValue = "false"
        userSessionStateService.getVaultTimeoutReturnValue = .fifteenMinutes
        userSessionStateService.getUnsuccessfulUnlockAttemptsReturnValue = 0

        subject = DefaultAuthRepository(
            accountAPIService: accountAPIService,
            appContextHelper: appContextHelper,
            appIDService: AppIDService(appIDSettingsStore: appIDSettingsStore),
            authService: authService,
            biometricsRepository: biometricsRepository,
            changeKdfService: changeKdfService,
            clientCertificateService: clientCertificateService,
            clientService: clientService,
            configService: configService,
            environmentService: environmentService,
            environmentStateService: environmentStateService,
            errorReporter: errorReporter,
            fillAssistRepository: fillAssistRepository,
            flightRecorder: flightRecorder,
            keychainService: keychainService,
            keyConnectorService: keyConnectorService,
            organizationAPIService: APIService(client: client),
            organizationService: organizationService,
            organizationUserAPIService: APIService(client: client),
            policyService: policyService,
            stateService: stateService,
            syncService: syncService,
            trustDeviceService: trustDeviceService,
            userSessionStateService: userSessionStateService,
            vaultTimeoutService: vaultTimeoutService,
        )
    }

    override func tearDown() async throws {
        try await super.tearDown()

        accountAPIService = nil
        appContextHelper = nil
        appIDSettingsStore = nil
        authService = nil
        biometricsRepository = nil
        changeKdfService = nil
        client = nil
        clientCertificateService = nil
        clientRegistration = nil
        clientService = nil
        configService = nil
        environmentService = nil
        environmentStateService = nil
        errorReporter = nil
        fillAssistRepository = nil
        keychainService = nil
        organizationService = nil
        policyService = nil
        subject = nil
        stateService = nil
        syncService = nil
        vaultTimeoutService = nil
    }

    // MARK: Tests

    /// `.canBeLocked(userId:)` should return true when user has face ID.
    func test_canBeLocked_hasFaceId() async {
        stateService.userHasMasterPassword["1"] = false
        biometricsRepository.getBiometricUnlockStatusReturnValue = .available(.faceID, enabled: true)
        vaultTimeoutService.pinUnlockAvailabilityResult = .success([:])
        let result = await subject.canBeLocked(userId: "1")
        XCTAssertTrue(result)
    }

    /// `.canBeLocked(userId:)` should true when user has master password.
    func test_canBeLocked_hasMasterPassword() async {
        stateService.userHasMasterPassword["1"] = true
        biometricsRepository.getBiometricUnlockStatusReturnValue = .notAvailable
        vaultTimeoutService.pinUnlockAvailabilityResult = .success([:])
        let result = await subject.canBeLocked(userId: "1")
        XCTAssertTrue(result)
    }

    /// `.canBeLocked(userId:)` should true when user has PIN.
    func test_canBeLocked_hasPin() async {
        stateService.userHasMasterPassword["1"] = false
        biometricsRepository.getBiometricUnlockStatusReturnValue = .notAvailable
        vaultTimeoutService.pinUnlockAvailabilityResult = .success(["1": true])
        let result = await subject.canBeLocked(userId: "1")
        XCTAssertTrue(result)
    }

    /// `.canBeLocked(userId:)` should return false when user has no master password, no face ID, and no PIN.
    func test_canBeLocked_hasNothing() async {
        stateService.userHasMasterPassword["1"] = false
        stateService.pinProtectedUserKeyValue = [:]
        biometricsRepository.getBiometricUnlockStatusReturnValue = .notAvailable
        let result = await subject.canBeLocked(userId: "1")
        XCTAssertFalse(result)
    }

    /// `.canVerifyMasterPassword()`  true when user has master password.
    func test_canVerifyMasterPassword_hasMasterPassword() async throws {
        stateService.activeAccount = .fixture(profile: .fixture(userId: "1"))
        stateService.userHasMasterPassword["1"] = true

        let result = try await subject.canVerifyMasterPassword()
        XCTAssertTrue(result)
    }

    /// `.canVerifyMasterPassword()`  false when user doesn't have master password.
    func test_canVerifyMasterPassword_hasNotMasterPassword() async throws {
        stateService.activeAccount = .fixture(profile: .fixture(userId: "1"))
        stateService.userHasMasterPassword["1"] = false

        let result = try await subject.canVerifyMasterPassword()
        XCTAssertFalse(result)
    }

    /// `.clearPins()` clears the user's legacy pins when the `sdkManagedPinUnlock` feature flag
    /// is disabled.
    func test_clearPins() async throws {
        stateService.activeAccount = Account.fixture()
        let userId = Account.fixture().profile.userId

        stateService.pinProtectedUserKeyValue[userId] = "123"
        stateService.encryptedPinByUserId[userId] = "123"
        stateService.accountVolatileData[userId]?.pinProtectedUserKey = "123"

        try await subject.clearPins()
        XCTAssertNil(stateService.pinProtectedUserKeyValue[userId])
        XCTAssertNil(stateService.encryptedPinByUserId[userId])
        XCTAssertNil(stateService.accountVolatileData[userId]?.pinProtectedUserKey)
        XCTAssertFalse(clientService.mockUserCryptoManagement.mockPinSettings.unsetPinCalled)
    }

    /// `.clearPins()` clears the SDK-managed PIN state when the `sdkManagedPinUnlock` feature
    /// flag is enabled. The legacy PIN-protected user key is cleared by the SDK state bridge when
    /// the SDK clears the persistent PIN envelope, which isn't exercised with the mocked SDK.
    func test_clearPins_sdkManagedPinUnlock() async throws {
        configService.featureFlagsBool[.sdkManagedPinUnlock] = true
        stateService.activeAccount = Account.fixture()

        try await subject.clearPins()

        XCTAssertTrue(clientService.mockUserCryptoManagement.mockPinSettings.unsetPinCalled)
        XCTAssertNil(clientService.mockUserCryptoManagementUserId)
    }

    /// `convertNewUserToKeyConnector()` converts a new user to key connector and unlocks the vault.
    func test_convertNewUserToKeyConnector() async throws {
        stateService.activeAccount = .fixture()
        stateService.accountCryptographicStates["1"] = .fixtureV2()

        try await subject.convertNewUserToKeyConnector(
            keyConnectorURL: URL(string: "https://example.com")!,
            orgIdentifier: "org-id",
        )

        XCTAssertTrue(keyConnectorService.convertNewUserToKeyConnectorCalled)
        XCTAssertEqual(keyConnectorService.convertNewUserToKeyConnectorOrganizationId, "org-id")
        XCTAssertEqual(
            keyConnectorService.convertNewUserToKeyConnectorKeyConnectorUrl,
            URL(string: "https://example.com"),
        )
        XCTAssertEqual(
            clientService.mockCrypto.initializeUserCryptoReceivedReq,
            InitUserCryptoRequest(
                userId: "1",
                kdfParams: KdfConfig().sdkKdf,
                email: "user@bitwarden.com",
                accountCryptographicState: .fixtureV2(),
                method: .keyConnector(masterKey: "masterKey", userKey: "encryptedUserKey"),
                upgradeToken: nil,
            ),
        )
        XCTAssertTrue(vaultTimeoutService.unlockVaultHadUserInteraction)
    }

    /// `convertNewUserToKeyConnector()` throws if vault unlock fails after the conversion succeeds.
    func test_convertNewUserToKeyConnector_unlockVaultError() async {
        clientService.mockCrypto.initializeUserCryptoThrowableError = BitwardenTestError.example
        stateService.activeAccount = .fixture()
        stateService.accountCryptographicStates["1"] = .fixtureV2()

        await assertAsyncThrows(error: BitwardenTestError.example) {
            try await subject.convertNewUserToKeyConnector(
                keyConnectorURL: URL(string: "https://example.com")!,
                orgIdentifier: "org-id",
            )
        }
        XCTAssertTrue(keyConnectorService.convertNewUserToKeyConnectorCalled)
    }

    /// `createNewSsoUser()` creates a new account for sso JIT user and trust device.
    func test_createNewSsoUser_v1_remember() async throws {
        let registerTdeInput = RegisterTdeKeyResponse(
            privateKey: "privateKey",
            publicKey: "publicKey",
            adminReset: "adminReset",
            deviceKey: TrustDeviceResponse(
                deviceKey: "deviceKey",
                protectedUserKey: "protectedUserKey",
                protectedDevicePrivateKey: "protectedDevicePrivateKey",
                protectedDevicePublicKey: "protectedDevicePublicKey",
            ),
        )
        stateService.activeAccount = Account.fixture()
        client.results = [
            .httpSuccess(testData: .organizationAutoEnrollStatus),
            .httpSuccess(testData: .organizationKeys),
            .httpSuccess(testData: .setAccountKeys),
            .httpSuccess(testData: .emptyResponse),
        ]
        clientService.mockAuth.makeRegisterTdeKeysReturnValue = registerTdeInput
        trustDeviceService.trustDeviceWithExistingKeysResult = .success(())

        try await subject.createNewSsoUser(orgIdentifier: "Bitwarden", rememberDevice: true)

        XCTAssertEqual(trustDeviceService.trustDeviceWithExistingKeysValue, registerTdeInput.deviceKey)
        XCTAssertEqual(clientService.mockAuth.makeRegisterTdeKeysReceivedArguments?.email, "user@bitwarden.com")
        XCTAssertEqual(clientService.mockAuth.makeRegisterTdeKeysReceivedArguments?.orgPublicKey, "MIIBIjAN...2QIDAQAB")
        XCTAssertEqual(clientService.mockAuth.makeRegisterTdeKeysReceivedArguments?.rememberDevice, true)
        XCTAssertEqual(stateService.accountCryptographicStates["1"], .v1(privateKey: "privateKey"))
    }

    /// `createNewSsoUser()` creates a new account for sso JIT user and don't trust device.
    func test_createNewSsoUser_v1_notRemember() async throws {
        let registerTdeInput = RegisterTdeKeyResponse(
            privateKey: "privateKey",
            publicKey: "publicKey",
            adminReset: "adminReset",
            deviceKey: TrustDeviceResponse(
                deviceKey: "deviceKey",
                protectedUserKey: "protectedUserKey",
                protectedDevicePrivateKey: "protectedDevicePrivateKey",
                protectedDevicePublicKey: "protectedDevicePublicKey",
            ),
        )
        stateService.activeAccount = Account.fixture()
        client.results = [
            .httpSuccess(testData: .organizationAutoEnrollStatus),
            .httpSuccess(testData: .organizationKeys),
            .httpSuccess(testData: .setAccountKeys),
            .httpSuccess(testData: .emptyResponse),
        ]
        clientService.mockAuth.makeRegisterTdeKeysReturnValue = registerTdeInput

        try await subject.createNewSsoUser(orgIdentifier: "Bitwarden", rememberDevice: false)

        XCTAssertNil(trustDeviceService.trustDeviceWithExistingKeysValue)
        XCTAssertEqual(clientService.mockAuth.makeRegisterTdeKeysReceivedArguments?.orgPublicKey, "MIIBIjAN...2QIDAQAB")
        XCTAssertEqual(clientService.mockAuth.makeRegisterTdeKeysReceivedArguments?.rememberDevice, false)
        XCTAssertEqual(stateService.accountCryptographicStates["1"], .v1(privateKey: "privateKey"))
    }

    /// `createNewSsoUser()` stores the accountKeys from the setAccountKeys response.
    func test_createNewSsoUser_v1_withAccountKeys() async throws {
        let registerTdeInput = RegisterTdeKeyResponse(
            privateKey: "privateKey",
            publicKey: "publicKey",
            adminReset: "adminReset",
            deviceKey: TrustDeviceResponse(
                deviceKey: "deviceKey",
                protectedUserKey: "protectedUserKey",
                protectedDevicePrivateKey: "protectedDevicePrivateKey",
                protectedDevicePublicKey: "protectedDevicePublicKey",
            ),
        )
        stateService.activeAccount = Account.fixture()
        client.results = [
            .httpSuccess(testData: .organizationAutoEnrollStatus),
            .httpSuccess(testData: .organizationKeys),
            .httpSuccess(testData: .setAccountKeysWithAccountKeys),
            .httpSuccess(testData: .emptyResponse),
        ]
        clientService.mockAuth.makeRegisterTdeKeysReturnValue = registerTdeInput
        trustDeviceService.trustDeviceWithExistingKeysResult = .success(())

        try await subject.createNewSsoUser(orgIdentifier: "Bitwarden", rememberDevice: true)

        XCTAssertEqual(trustDeviceService.trustDeviceWithExistingKeysValue, registerTdeInput.deviceKey)
        XCTAssertEqual(stateService.accountCryptographicStates["1"], .v1(privateKey: "mockWrappedPrivateKey"))
    }

    /// `createNewSsoUser()` creates a new SSO JIT user account and trusts the device.
    func test_createNewSsoUser_remember() async throws {
        appIDSettingsStore.appID = "TEST_DEVICE_ID"
        client.results = [
            .httpSuccess(testData: .organizationAutoEnrollStatus),
            .httpSuccess(testData: .organizationKeys),
        ]
        configService.featureFlagsBool[.accountEncryptionV2TDE] = true
        stateService.activeAccount = Account.fixture()
        let mockRegistrationClient = MockRegistrationClientProtocol()
        mockRegistrationClient.postKeysForTdeRegistrationReturnValue = TdeRegistrationResponse(
            accountCryptographicState: .fixtureV2(),
            deviceKey: "DEVICE_KEY",
            userKey: "USER_KEY",
        )
        clientService.mockAuth.registrationReturnValue = mockRegistrationClient

        try await subject.createNewSsoUser(orgIdentifier: "Bitwarden", rememberDevice: true)

        let request = try XCTUnwrap(mockRegistrationClient.postKeysForTdeRegistrationReceivedRequest)
        XCTAssertEqual(request.orgId, "af0d946f-8a7c-41eb-af0e-4b2e4e9fb8f5")
        XCTAssertEqual(request.orgPublicKey, "MIIBIjAN...2QIDAQAB")
        XCTAssertEqual(request.userId, "1")
        XCTAssertEqual(request.deviceIdentifier, "TEST_DEVICE_ID")
        XCTAssertTrue(request.trustDevice)
        XCTAssertEqual(stateService.accountCryptographicStates["1"], .fixtureV2())
        XCTAssertEqual(keychainService.setDeviceKeyReceivedArguments?.value, "DEVICE_KEY")
        XCTAssertEqual(keychainService.setDeviceKeyReceivedArguments?.userId, "1")
        XCTAssertEqual(
            clientService.mockCrypto.initializeUserCryptoReceivedReq,
            InitUserCryptoRequest(
                userId: "1",
                kdfParams: Account.fixture().kdf.sdkKdf,
                email: "user@bitwarden.com",
                accountCryptographicState: .fixtureV2(),
                method: .decryptedKey(decryptedUserKey: "USER_KEY"),
                upgradeToken: nil,
            ),
        )
    }

    /// `createNewSsoUser()` creates a new SSO JIT user account without trusting the device.
    func test_createNewSsoUser_notRemember() async throws {
        appIDSettingsStore.appID = "TEST_DEVICE_ID"
        client.results = [
            .httpSuccess(testData: .organizationAutoEnrollStatus),
            .httpSuccess(testData: .organizationKeys),
        ]
        configService.featureFlagsBool[.accountEncryptionV2TDE] = true
        stateService.activeAccount = Account.fixture()
        let mockRegistrationClient = MockRegistrationClientProtocol()
        mockRegistrationClient.postKeysForTdeRegistrationReturnValue = TdeRegistrationResponse(
            accountCryptographicState: .fixtureV2(),
            deviceKey: "DEVICE_KEY",
            userKey: "USER_KEY",
        )
        clientService.mockAuth.registrationReturnValue = mockRegistrationClient

        try await subject.createNewSsoUser(orgIdentifier: "Bitwarden", rememberDevice: false)

        let request = try XCTUnwrap(mockRegistrationClient.postKeysForTdeRegistrationReceivedRequest)
        XCTAssertFalse(request.trustDevice)
        XCTAssertEqual(stateService.accountCryptographicStates["1"], .fixtureV2())
        XCTAssertFalse(keychainService.setDeviceKeyCalled)
        XCTAssertEqual(
            clientService.mockCrypto.initializeUserCryptoReceivedReq,
            InitUserCryptoRequest(
                userId: "1",
                kdfParams: Account.fixture().kdf.sdkKdf,
                email: "user@bitwarden.com",
                accountCryptographicState: .fixtureV2(),
                method: .decryptedKey(decryptedUserKey: "USER_KEY"),
                upgradeToken: nil,
            ),
        )
    }

    /// `createNewSsoUser()` rethrows an error from the SDK registration call without storing any keys.
    func test_createNewSsoUser_registrationError() async throws {
        client.results = [
            .httpSuccess(testData: .organizationAutoEnrollStatus),
            .httpSuccess(testData: .organizationKeys),
        ]
        configService.featureFlagsBool[.accountEncryptionV2TDE] = true
        stateService.activeAccount = Account.fixture()
        let mockRegistrationClient = MockRegistrationClientProtocol()
        mockRegistrationClient.postKeysForTdeRegistrationThrowableError = BitwardenTestError.example
        clientService.mockAuth.registrationReturnValue = mockRegistrationClient

        await assertAsyncThrows(error: BitwardenTestError.example) {
            try await subject.createNewSsoUser(orgIdentifier: "Bitwarden", rememberDevice: true)
        }

        XCTAssertNil(stateService.accountCryptographicStates["1"])
        XCTAssertFalse(keychainService.setDeviceKeyCalled)
        XCTAssertFalse(clientService.mockCrypto.initializeUserCryptoCalled)
    }

    /// `deleteAccount()` deletes the active account and removes it from the state.
    func test_deleteAccount() async throws {
        stateService.accounts = [anneAccount, beeAccount]
        stateService.activeAccount = anneAccount

        client.result = .httpSuccess(testData: APITestData(data: Data()))

        try await subject.deleteAccount(otp: nil, passwordText: "12345")
        let accounts = try await stateService.getAccounts()

        XCTAssertEqual(accounts.count, 1)
        XCTAssertEqual(accounts, [beeAccount])
        XCTAssertEqual(client.requests.count, 1)
        XCTAssertEqual(client.requests[0].url, URL(string: "https://example.com/api/accounts"))
        XCTAssertEqual(vaultTimeoutService.removedIds, [anneAccount.profile.userId])
    }

    /// `existingAccountUserId(email:)` returns the user ID of the existing account with the same
    /// email and base URLs.
    func test_existingAccountUserId() async throws {
        environmentService.baseURL = try XCTUnwrap(EnvironmentURLData.defaultUS.base)
        stateService.activeAccount = .fixture(profile: .fixture(email: "user@bitwarden.com", userId: "1"))
        let environmentURLsByUserId: [String: EnvironmentURLData] = ["1": .defaultUS]
        environmentStateService.getEnvironmentURLsClosure = { userId in
            guard let userId else { throw StateServiceError.noActiveAccount }
            return environmentURLsByUserId[userId]
        }
        stateService.isAuthenticated["1"] = true
        stateService.userIds = ["1"]

        let userId = await subject.existingAccountUserId(email: "user@bitwarden.com")

        XCTAssertEqual(userId, "1")
    }

    /// `existingAccountUserId(email:)` returns `nil` if getting the environment URLs throws an error.
    func test_existingAccountUserId_getEnvironmentURLsError() async throws {
        environmentService.baseURL = try XCTUnwrap(EnvironmentURLData.defaultUS.base)
        stateService.activeAccount = .fixture(profile: .fixture(email: "user@bitwarden.com", userId: "1"))
        environmentStateService.getEnvironmentURLsThrowableError = StateServiceError.noAccounts
        stateService.isAuthenticated["1"] = true
        stateService.userIds = ["1"]

        let userId = await subject.existingAccountUserId(email: "user@bitwarden.com")

        XCTAssertNil(userId)
    }

    /// `existingAccountUserId(email:)` logs an error if determining whether an account is authenticated fails.
    func test_existingAccountUserId_isAuthenticatedError() async throws {
        environmentService.baseURL = try XCTUnwrap(EnvironmentURLData.defaultUS.base)
        stateService.activeAccount = .fixture(profile: .fixture(email: "user@bitwarden.com", userId: "1"))
        let environmentURLsByUserId: [String: EnvironmentURLData] = ["1": .defaultUS]
        environmentStateService.getEnvironmentURLsClosure = { userId in
            guard let userId else { throw StateServiceError.noActiveAccount }
            return environmentURLsByUserId[userId]
        }
        stateService.isAuthenticatedError = BitwardenTestError.example
        stateService.userIds = ["1"]

        let userId = await subject.existingAccountUserId(email: "user@bitwarden.com")

        XCTAssertEqual(userId, "1")
        XCTAssertEqual(errorReporter.errors as? [BitwardenTestError], [.example])
    }

    /// `existingAccountUserId(email:)` returns `nil` if there's an existing account with the same
    /// email but the base URLs are different.
    func test_existingAccountUserId_matchingAccountDifferentBaseURL() async throws {
        environmentService.baseURL = try XCTUnwrap(EnvironmentURLData.defaultEU.base)
        stateService.activeAccount = .fixture(profile: .fixture(email: "user@bitwarden.com", userId: "1"))
        let environmentURLsByUserId: [String: EnvironmentURLData] = ["1": .defaultUS]
        environmentStateService.getEnvironmentURLsClosure = { userId in
            guard let userId else { throw StateServiceError.noActiveAccount }
            return environmentURLsByUserId[userId]
        }
        stateService.isAuthenticated["1"] = true
        stateService.userIds = ["1"]

        let userId = await subject.existingAccountUserId(email: "user@bitwarden.com")

        XCTAssertNil(userId)
    }

    /// `existingAccountUserId(email:)` returns the matching user ID with the same base URL, if
    /// there are multiple matches for the user's email.
    func test_existingAccountUserId_multipleMatching() async throws {
        stateService.activeAccount = .fixture(profile: .fixture(email: "user@bitwarden.com", userId: "1"))
        let environmentURLsByUserId: [String: EnvironmentURLData] = [
            "1": .defaultUS,
            "2": .defaultEU,
        ]
        environmentStateService.getEnvironmentURLsClosure = { userId in
            guard let userId else { throw StateServiceError.noActiveAccount }
            return environmentURLsByUserId[userId]
        }
        stateService.isAuthenticated["1"] = true
        stateService.isAuthenticated["2"] = true
        stateService.userIds = ["1", "2"]

        environmentService.baseURL = try XCTUnwrap(EnvironmentURLData.defaultUS.base)
        var userId = await subject.existingAccountUserId(email: "user@bitwarden.com")
        XCTAssertEqual(userId, "1")

        environmentService.baseURL = try XCTUnwrap(EnvironmentURLData.defaultEU.base)
        userId = await subject.existingAccountUserId(email: "user@bitwarden.com")
        XCTAssertEqual(userId, "2")
    }

    /// `existingAccountUserId(email:)` returns `nil` if there's an existing matching account, but
    /// the user isn't authenticated.
    func test_existingAccountUserId_notAuthenticated() async throws {
        environmentService.baseURL = try XCTUnwrap(EnvironmentURLData.defaultUS.base)
        stateService.activeAccount = .fixture(profile: .fixture(email: "user@bitwarden.com", userId: "1"))
        let environmentURLsByUserId: [String: EnvironmentURLData] = ["1": .defaultUS]
        environmentStateService.getEnvironmentURLsClosure = { userId in
            guard let userId else { throw StateServiceError.noActiveAccount }
            return environmentURLsByUserId[userId]
        }
        stateService.isAuthenticated["1"] = false
        stateService.userIds = ["1"]

        let userId = await subject.existingAccountUserId(email: "user@bitwarden.com")

        XCTAssertNil(userId)
    }

    /// `existingAccountUserId(email:)` returns `nil` if there isn't an account that matches the email.
    func test_existingAccountUserId_noMatchingAccount() async throws {
        let userId = await subject.existingAccountUserId(email: "user@bitwarden.com")

        XCTAssertNil(userId)
    }

    /// `allowBioMetricUnlock(:)` throws an error if required.
    func test_allowBioMetricUnlock_biometricsRepositoryError() async throws {
        clientService.mockCrypto.getUserEncryptionKeyReturnValue = "USER_ENCRYPTION_KEY"
        biometricsRepository.setBiometricUnlockKeyThrowableError = BiometricsServiceError.setAuthKeyFailed
        await assertAsyncThrows(error: BiometricsServiceError.setAuthKeyFailed) {
            try await subject.allowBioMetricUnlock(true)
        }
    }

    /// `allowBioMetricUnlock(:)` throws an error if required.
    func test_allowBioMetricUnlock_cryptoError() async throws {
        biometricsRepository.setBiometricUnlockKeyThrowableError = nil
        struct ClientError: Error, Equatable {}
        clientService.mockCrypto.getUserEncryptionKeyThrowableError = ClientError()
        await assertAsyncThrows(error: ClientError()) {
            try await subject.allowBioMetricUnlock(true)
        }
    }

    /// `allowBioMetricUnlock(:)` throws an error if required.
    func test_allowBioMetricUnlock_true_success() async throws {
        stateService.activeAccount = .fixture()
        biometricsRepository.setBiometricUnlockKeyThrowableError = nil
        let key = "userKey"
        clientService.mockCrypto.getUserEncryptionKeyReturnValue = key
        try await subject.allowBioMetricUnlock(true)
        XCTAssertEqual(biometricsRepository.setBiometricUnlockKeyReceivedArguments?.authKey, key)
    }

    /// `allowBioMetricUnlock(:)` throws an error if required.
    func test_allowBioMetricUnlock_false_success() async throws {
        stateService.activeAccount = .fixture()
        biometricsRepository.setBiometricUnlockKeyThrowableError = nil
        let key = "userKey"
        clientService.mockCrypto.getUserEncryptionKeyReturnValue = key
        try await subject.allowBioMetricUnlock(false)
        XCTAssertNil(biometricsRepository.setBiometricUnlockKeyReceivedArguments?.authKey)
    }

    /// `allowBioMetricUnlock(:)` throws an error if required.
    func test_allowBioMetricUnlock_false_success_biometricsRepositoryError() async throws {
        biometricsRepository.setBiometricUnlockKeyThrowableError = nil
        clientService.mockCrypto.getUserEncryptionKeyThrowableError = BiometricsServiceError.getAuthKeyFailed
        try await subject.allowBioMetricUnlock(false)
        XCTAssertNil(biometricsRepository.setBiometricUnlockKeyReceivedArguments?.authKey)
    }

    /// `checkSessionTimeout()` locks an account when the session timeout action is lock.
    func test_checkSessionTimeout_lockAccount() async {
        stateService.accounts = [anneAccount, beeAccount]
        stateService.activeAccount = beeAccount
        stateService.timeoutAction = [anneAccount.profile.userId: .lock]
        vaultTimeoutService.shouldSessionTimeout[anneAccount.profile.userId] = true
        stateService.isAuthenticated[anneAccount.profile.userId] = true
        await subject.checkSessionTimeouts(handleActiveUser: nil)
        XCTAssertTrue(vaultTimeoutService.isLocked(userId: anneAccount.profile.userId))
    }

    /// `checkSessionTimeout()` logs out an account when the session timeout action is logout.
    func test_checkSessionTimeout_logoutAccount() async {
        stateService.accounts = [anneAccount, beeAccount]
        stateService.activeAccount = beeAccount
        stateService.timeoutAction = [anneAccount.profile.userId: .logout]
        vaultTimeoutService.shouldSessionTimeout[anneAccount.profile.userId] = true
        vaultTimeoutService.sessionTimeoutAction[anneAccount.profile.userId] = .logout
        stateService.isAuthenticated[anneAccount.profile.userId] = true
        await subject.checkSessionTimeouts(handleActiveUser: nil)
        XCTAssertTrue(vaultTimeoutService.removedIds.contains(anneAccount.profile.userId))
        XCTAssertTrue(stateService.accountsLoggedOut.contains(anneAccount.profile.userId))
    }

    /// `checkSessionTimeout()` takes no action to an active account when the session timeout if the `handleActiveUser`
    /// closure is nil.
    func test_checkSessionTimeout_activeAccount() async {
        stateService.accounts = [anneAccount, beeAccount]
        stateService.activeAccount = beeAccount
        stateService.timeoutAction = [beeAccount.profile.userId: .lock]
        vaultTimeoutService.shouldSessionTimeout[beeAccount.profile.userId] = true
        await subject.checkSessionTimeouts(handleActiveUser: nil)
        XCTAssertFalse(vaultTimeoutService.isLocked(userId: anneAccount.profile.userId))
    }

    /// `checkSessionTimeout()` calls `handleActiveUser` closure when the active account is timed out.
    func test_checkSessionTimeout_timedOut_activeAccount_handleActiveUser() async {
        stateService.accounts = [anneAccount, beeAccount]
        stateService.activeAccount = beeAccount
        stateService.timeoutAction = [beeAccount.profile.userId: .lock]
        vaultTimeoutService.shouldSessionTimeout[beeAccount.profile.userId] = true
        stateService.isAuthenticated[beeAccount.profile.userId] = true
        var handleActiveUserCalled = false
        await subject.checkSessionTimeouts { [beeAccount] userId in
            XCTAssertEqual(userId, beeAccount.profile.userId)
            handleActiveUserCalled = true
        }
        XCTAssertTrue(handleActiveUserCalled)
    }

    /// `checkSessionTimeout()` takes no action to an active account is not timed out.
    func test_checkSessionTimeout_activeAccount_handleActiveUser() async {
        stateService.accounts = [anneAccount, beeAccount]
        stateService.activeAccount = beeAccount
        stateService.timeoutAction = [beeAccount.profile.userId: .lock]
        vaultTimeoutService.shouldSessionTimeout[beeAccount.profile.userId] = false
        await subject.checkSessionTimeouts { _ in
            XCTFail(
                "shouldn't be calling `handleActiveUser` closure if the active account is not timed out",
            )
        }
    }

    /// `checkSessionTimeout(handleActiveUser:)` logs an error if one occurs when checking timeouts.
    func test_checkSessionTimeout_error() async {
        let account = Account.fixture()
        stateService.activeAccount = account
        stateService.accounts = [account]
        vaultTimeoutService.shouldSessionTimeoutError = BitwardenTestError.example

        await subject.checkSessionTimeouts(handleActiveUser: nil)

        waitFor(!errorReporter.errors.isEmpty)
        XCTAssertEqual(errorReporter.errors as? [BitwardenTestError], [.example])
    }

    /// `checkSessionTimeout()` logs out an inactive account with no unlock method after app restart.
    func test_checkSessionTimeout_noUnlockMethod_logoutAccount() async {
        stateService.accounts = [anneAccount, beeAccount]
        stateService.activeAccount = beeAccount
        stateService.timeoutAction = [anneAccount.profile.userId: .logout]
        // Account is locked (simulating app restart)
        vaultTimeoutService.isClientLocked[anneAccount.profile.userId] = true
        // No time-based timeout
        vaultTimeoutService.shouldSessionTimeout[anneAccount.profile.userId] = false
        // No unlock methods available (no master password, PIN, or biometrics)
        stateService.userHasMasterPassword[anneAccount.profile.userId] = false
        stateService.pinProtectedUserKeyValue[anneAccount.profile.userId] = nil
        biometricsRepository.getBiometricUnlockStatusReturnValue =
            .available(.faceID, enabled: false)
        vaultTimeoutService.sessionTimeoutAction[anneAccount.profile.userId] = .logout
        // Account is authenticated (logged in)
        stateService.isAuthenticated[anneAccount.profile.userId] = true

        await subject.checkSessionTimeouts(handleActiveUser: nil)

        XCTAssertTrue(vaultTimeoutService.removedIds.contains(anneAccount.profile.userId))
        XCTAssertTrue(stateService.accountsLoggedOut.contains(anneAccount.profile.userId))
    }

    /// `checkSessionTimeout()` doesn't attempt to log out an account that is already logged out.
    func test_checkSessionTimeout_noUnlockMethod_alreadyLoggedOut() async {
        stateService.accounts = [anneAccount, beeAccount]
        stateService.activeAccount = beeAccount
        stateService.timeoutAction = [anneAccount.profile.userId: .logout]
        // Account is locked (simulating app restart)
        vaultTimeoutService.isClientLocked[anneAccount.profile.userId] = true
        // No time-based timeout
        vaultTimeoutService.shouldSessionTimeout[anneAccount.profile.userId] = false
        // No unlock methods available (no master password, PIN, or biometrics)
        stateService.userHasMasterPassword[anneAccount.profile.userId] = false
        stateService.pinProtectedUserKeyValue[anneAccount.profile.userId] = nil
        biometricsRepository.getBiometricUnlockStatusReturnValue =
            .available(.faceID, enabled: false)
        // Account is already logged out
        stateService.isAuthenticated[anneAccount.profile.userId] = false

        await subject.checkSessionTimeouts(handleActiveUser: nil)

        // Should NOT attempt to log out an already logged out account
        XCTAssertFalse(vaultTimeoutService.removedIds.contains(anneAccount.profile.userId))
        XCTAssertFalse(stateService.accountsLoggedOut.contains(anneAccount.profile.userId))
    }

    /// `checkSessionTimeouts()` does not invoke `handleActiveUser` for an active account that is
    /// already soft-logged-out, even when the time-based timeout condition is met.
    func test_checkSessionTimeout_timedOut_alreadyLoggedOut_activeAccount_skipsTimeout() async {
        stateService.accounts = [beeAccount]
        stateService.activeAccount = beeAccount
        stateService.timeoutAction = [beeAccount.profile.userId: .logout]
        // Simulate Immediate timeout condition (time elapsed >= 0 seconds).
        vaultTimeoutService.shouldSessionTimeout[beeAccount.profile.userId] = true
        // Account is already soft-logged-out (no access token in keychain).
        stateService.isAuthenticated[beeAccount.profile.userId] = false

        await subject.checkSessionTimeouts { _ in
            XCTFail("handleActiveUser must not be called for an already-logged-out account")
        }

        XCTAssertFalse(stateService.accountsLoggedOut.contains(beeAccount.profile.userId))
    }

    /// `checkSessionTimeout()` doesn't log out an inactive account that is unlocked.
    func test_checkSessionTimeout_noUnlockMethod_accountUnlocked() async {
        stateService.accounts = [anneAccount, beeAccount]
        stateService.activeAccount = beeAccount
        stateService.timeoutAction = [anneAccount.profile.userId: .logout]
        // Account is unlocked
        vaultTimeoutService.isClientLocked[anneAccount.profile.userId] = false
        // No time-based timeout
        vaultTimeoutService.shouldSessionTimeout[anneAccount.profile.userId] = false
        // No unlock methods available
        stateService.userHasMasterPassword[anneAccount.profile.userId] = false
        stateService.pinProtectedUserKeyValue[anneAccount.profile.userId] = nil
        biometricsRepository.getBiometricUnlockStatusReturnValue =
            .available(.faceID, enabled: false)

        await subject.checkSessionTimeouts(handleActiveUser: nil)

        XCTAssertFalse(vaultTimeoutService.removedIds.contains(anneAccount.profile.userId))
        XCTAssertFalse(stateService.accountsLoggedOut.contains(anneAccount.profile.userId))
    }

    /// `checkSessionTimeout()` doesn't log out an inactive locked account that has a master password.
    func test_checkSessionTimeout_noUnlockMethod_hasMasterPassword() async {
        stateService.accounts = [anneAccount, beeAccount]
        stateService.activeAccount = beeAccount
        stateService.timeoutAction = [anneAccount.profile.userId: .logout]
        // Account is locked
        vaultTimeoutService.isClientLocked[anneAccount.profile.userId] = true
        // No time-based timeout
        vaultTimeoutService.shouldSessionTimeout[anneAccount.profile.userId] = false
        // Has master password
        stateService.userHasMasterPassword[anneAccount.profile.userId] = true
        biometricsRepository.getBiometricUnlockStatusReturnValue =
            .available(.faceID, enabled: false)

        await subject.checkSessionTimeouts(handleActiveUser: nil)

        XCTAssertFalse(vaultTimeoutService.removedIds.contains(anneAccount.profile.userId))
        XCTAssertFalse(stateService.accountsLoggedOut.contains(anneAccount.profile.userId))
    }

    /// `checkSessionTimeout()` doesn't log out an inactive locked account that has PIN unlock available.
    func test_checkSessionTimeout_noUnlockMethod_hasPinUnlock() async {
        stateService.accounts = [anneAccount, beeAccount]
        stateService.activeAccount = beeAccount
        stateService.timeoutAction = [anneAccount.profile.userId: .logout]
        // Account is locked
        vaultTimeoutService.isClientLocked[anneAccount.profile.userId] = true
        // No time-based timeout
        vaultTimeoutService.shouldSessionTimeout[anneAccount.profile.userId] = false
        // Has PIN unlock
        stateService.userHasMasterPassword[anneAccount.profile.userId] = false
        stateService.pinProtectedUserKeyValue[anneAccount.profile.userId] = "encrypted-pin-key"
        biometricsRepository.getBiometricUnlockStatusReturnValue =
            .available(.faceID, enabled: false)

        await subject.checkSessionTimeouts(handleActiveUser: nil)

        XCTAssertFalse(vaultTimeoutService.removedIds.contains(anneAccount.profile.userId))
        XCTAssertFalse(stateService.accountsLoggedOut.contains(anneAccount.profile.userId))
    }

    /// `checkSessionTimeout()` doesn't log out an inactive locked account that has biometrics enabled.
    func test_checkSessionTimeout_noUnlockMethod_hasBiometrics() async {
        stateService.accounts = [anneAccount, beeAccount]
        stateService.activeAccount = beeAccount
        stateService.timeoutAction = [anneAccount.profile.userId: .logout]
        // Account is locked
        vaultTimeoutService.isClientLocked[anneAccount.profile.userId] = true
        // No time-based timeout
        vaultTimeoutService.shouldSessionTimeout[anneAccount.profile.userId] = false
        // Has biometrics enabled
        stateService.userHasMasterPassword[anneAccount.profile.userId] = false
        stateService.pinProtectedUserKeyValue[anneAccount.profile.userId] = nil
        biometricsRepository.getBiometricUnlockStatusReturnValue =
            .available(.faceID, enabled: true)

        await subject.checkSessionTimeouts(handleActiveUser: nil)

        XCTAssertFalse(vaultTimeoutService.removedIds.contains(anneAccount.profile.userId))
        XCTAssertFalse(stateService.accountsLoggedOut.contains(anneAccount.profile.userId))
    }

    /// `checkSessionTimeout()` calls handleActiveUser for active account with no unlock method.
    func test_checkSessionTimeout_noUnlockMethod_activeAccount_handleActiveUser() async {
        stateService.accounts = [anneAccount, beeAccount]
        stateService.activeAccount = beeAccount
        stateService.timeoutAction = [beeAccount.profile.userId: .logout]
        // Active account is locked
        vaultTimeoutService.isClientLocked[beeAccount.profile.userId] = true
        // No time-based timeout
        vaultTimeoutService.shouldSessionTimeout[beeAccount.profile.userId] = false
        // No unlock methods available
        stateService.userHasMasterPassword[beeAccount.profile.userId] = false
        stateService.pinProtectedUserKeyValue[beeAccount.profile.userId] = nil
        biometricsRepository.getBiometricUnlockStatusReturnValue =
            .available(.faceID, enabled: false)
        // Account is authenticated (logged in)
        stateService.isAuthenticated[beeAccount.profile.userId] = true

        var handledUserId: String?
        await subject.checkSessionTimeouts { userId in
            handledUserId = userId
        }

        XCTAssertEqual(handledUserId, beeAccount.profile.userId)
    }

    /// `checkSessionTimeout()` passes the `isAppRestart` flag to `VaultTimeoutService` when the
    /// app is restarting.
    func test_checkSessionTimeout_onAppRestart() async {
        stateService.accounts = [anneAccount]
        stateService.activeAccount = anneAccount
        stateService.timeoutAction = [anneAccount.profile.userId: .logout]
        userSessionStateService.getVaultTimeoutReturnValue = .onAppRestart
        vaultTimeoutService.shouldSessionTimeout[anneAccount.profile.userId] = true
        stateService.isAuthenticated[anneAccount.profile.userId] = true

        var handledUserId: String?
        await subject.checkSessionTimeouts(isAppRestart: true) { userId in
            handledUserId = userId
        }

        XCTAssertEqual(handledUserId, anneAccount.profile.userId)
        XCTAssertEqual(vaultTimeoutService.hasPassedSessionTimeoutIsAppRestart, true)
    }

    /// `checkSessionTimeout()` passes the `isAppRestart` flag to `VaultTimeoutService` when the
    /// app isn't restarting.
    func test_checkSessionTimeout_onAppRestart_notRestarting() async {
        stateService.accounts = [anneAccount]
        stateService.activeAccount = anneAccount
        stateService.timeoutAction = [anneAccount.profile.userId: .logout]
        userSessionStateService.getVaultTimeoutReturnValue = .onAppRestart
        vaultTimeoutService.shouldSessionTimeout[anneAccount.profile.userId] = false
        stateService.isAuthenticated[anneAccount.profile.userId] = true

        var handledUserId: String?
        await subject.checkSessionTimeouts(isAppRestart: false) { userId in
            handledUserId = userId
        }

        XCTAssertNil(handledUserId)
        XCTAssertEqual(vaultTimeoutService.hasPassedSessionTimeoutIsAppRestart, false)
    }

    /// `getProfilesState()` throws an error when the accounts are nil.
    func test_getProfilesState_empty() async {
        let state = await subject.getProfilesState(
            allowLockAndLogout: true,
            isVisible: false,
            shouldAlwaysHideAddAccount: false,
            showPlaceholderToolbarIcon: false,
        )
        XCTAssertEqual(state, .empty(shouldAlwaysHideAddAccount: false))
    }

    /// `getProfilesState()` returns all known accounts.
    func test_getProfilesState_valid() async { // swiftlint:disable:this function_body_length
        stateService.accounts = [
            anneAccount,
            beeAccount,
            claimedAccount,
            empty,
            shortEmail,
            shortName,
        ]
        stateService.isAuthenticated = [
            anneAccount.profile.userId: true,
            beeAccount.profile.userId: true,
            claimedAccount.profile.userId: true,
            empty.profile.userId: true,
            shortEmail.profile.userId: true,
            shortName.profile.userId: true,
        ]
        vaultTimeoutService.isClientLocked = [
            anneAccount.profile.userId: true,
            beeAccount.profile.userId: true,
            claimedAccount.profile.userId: true,
            empty.profile.userId: true,
            shortEmail.profile.userId: true,
            shortName.profile.userId: true,
        ]
        let accounts = await subject.getProfilesState(
            allowLockAndLogout: true,
            isVisible: true,
            shouldAlwaysHideAddAccount: false,
            showPlaceholderToolbarIcon: false,
        ).accounts
        XCTAssertEqual(
            accounts.first,
            ProfileSwitcherItem.fixture(
                color: Color(hex: anneAccount.profile.avatarColor ?? ""),
                email: anneAccount.profile.email,
                userId: anneAccount.profile.userId,
                userInitials: "AA",
            ),
        )
        XCTAssertEqual(
            accounts[1],
            ProfileSwitcherItem.fixture(
                color: Color(hex: beeAccount.profile.avatarColor ?? ""),
                email: beeAccount.profile.email,
                userId: beeAccount.profile.userId,
                userInitials: "BA",
            ),
        )
        XCTAssertEqual(
            accounts[2],
            ProfileSwitcherItem.fixture(
                color: Color(hex: claimedAccount.profile.avatarColor ?? ""),
                email: claimedAccount.profile.email,
                userId: claimedAccount.profile.userId,
                userInitials: "CL",
            ),
        )
        XCTAssertEqual(
            accounts[3],
            ProfileSwitcherItem.fixture(
                color: Color(hex: empty.profile.avatarColor ?? ""),
                email: "",
                userId: "4",
                userInitials: nil,
            ),
        )
        XCTAssertEqual(
            accounts[4],
            ProfileSwitcherItem.fixture(
                color: Color(hex: shortEmail.profile.avatarColor ?? ""),
                email: shortEmail.profile.email,
                userId: shortEmail.profile.userId,
                userInitials: "A",
            ),
        )
        XCTAssertEqual(
            accounts[5],
            ProfileSwitcherItem.fixture(
                color: Color(hex: shortName.profile.avatarColor ?? ""),
                email: shortName.profile.email,
                userId: shortName.profile.userId,
                userInitials: "AJ",
            ),
        )
    }

    /// `getProfilesState()` can return `canBeLocked` accounts correctly.
    func test_getProfilesState_canBeLocked() async { // swiftlint:disable:this function_body_length
        stateService.accounts = [
            anneAccount, // This account does not have a MasterPassword, Face ID, or PIN configured.
            beeAccount, // This account does not have a MasterPassword, Face ID configured, but has a PIN.
        ]

        stateService.isAuthenticated = [
            anneAccount.profile.userId: true,
            beeAccount.profile.userId: true,
        ]

        vaultTimeoutService.isClientLocked = [
            anneAccount.profile.userId: true,
            beeAccount.profile.userId: true,
        ]

        stateService.userHasMasterPassword = [
            anneAccount.profile.userId: false,
            beeAccount.profile.userId: false,
        ]

        vaultTimeoutService.pinUnlockAvailabilityResult = .success([beeAccount.profile.userId: true])

        let accounts = await subject.getProfilesState(
            allowLockAndLogout: true,
            isVisible: true,
            shouldAlwaysHideAddAccount: false,
            showPlaceholderToolbarIcon: false,
        ).accounts

        XCTAssertEqual(
            accounts.first,
            ProfileSwitcherItem.fixture(
                canBeLocked: false,
                color: Color(hex: anneAccount.profile.avatarColor ?? ""),
                email: anneAccount.profile.email,
                userId: anneAccount.profile.userId,
                userInitials: "AA",
            ),
        )
        XCTAssertEqual(
            accounts[1],
            ProfileSwitcherItem.fixture(
                color: Color(hex: beeAccount.profile.avatarColor ?? ""),
                email: beeAccount.profile.email,
                userId: beeAccount.profile.userId,
                userInitials: "BA",
            ),
        )

        // Test case for an account with no MasterPassword and PIN, but with Face ID enabled.
        stateService.accounts = [
            claimedAccount,
        ]

        stateService.isAuthenticated = [
            claimedAccount.profile.userId: true,
        ]
        vaultTimeoutService.isClientLocked = [
            claimedAccount.profile.userId: true,
        ]
        stateService.userHasMasterPassword = [
            claimedAccount.profile.userId: false,
        ]

        biometricsRepository.getBiometricUnlockStatusReturnValue =
            .available(.faceID, enabled: true)
        let accounts2 = await subject.getProfilesState(
            allowLockAndLogout: true,
            isVisible: true,
            shouldAlwaysHideAddAccount: false,
            showPlaceholderToolbarIcon: false,
        ).accounts
        XCTAssertEqual(
            accounts2.first,
            ProfileSwitcherItem.fixture(
                canBeLocked: true,
                color: Color(hex: claimedAccount.profile.avatarColor ?? ""),
                email: claimedAccount.profile.email,
                userId: claimedAccount.profile.userId,
                userInitials: "CL",
            ),
        )
    }

    /// `getProfilesState()` can return locked accounts correctly.
    func test_getProfilesState_locked() async {
        stateService.accounts = [
            anneAccount,
            beeAccount,
            empty,
            shortEmail,
            shortName,
        ]
        vaultTimeoutService.isClientLocked = [
            anneAccount.profile.userId: true,
            beeAccount.profile.userId: false,
            empty.profile.userId: true,
            shortEmail.profile.userId: true,
            shortName.profile.userId: false,
        ]
        let profiles = await subject.getProfilesState(
            allowLockAndLogout: true,
            isVisible: true,
            shouldAlwaysHideAddAccount: true,
            showPlaceholderToolbarIcon: true,
        ).accounts
        let lockedStatuses = profiles.map { profile in
            profile.isUnlocked
        }
        XCTAssertEqual(
            lockedStatuses,
            [
                false,
                true,
                false,
                false,
                true,
            ],
        )
    }

    /// `getProfilesState()` can return locked accounts correctly on timeout `.never`.
    func test_getProfilesState_lockedOnNeverLock() async { // swiftlint:disable:this function_body_length
        stateService.accounts = [
            anneAccount,
            beeAccount,
            empty,
            shortEmail,
            shortName,
        ]
        vaultTimeoutService.isClientLocked = [
            anneAccount.profile.userId: true,
            beeAccount.profile.userId: true,
            empty.profile.userId: false,
            shortEmail.profile.userId: false,
            shortName.profile.userId: true,
        ]
        userSessionStateService.getVaultTimeoutClosure = { [weak self] userId in
            guard let self else { return .fourHours }
            switch userId {
            case anneAccount.profile.userId: return .never
            case beeAccount.profile.userId: return .never
            case empty.profile.userId: return .never
            case shortEmail.profile.userId: return .never
            case shortName.profile.userId: return .fifteenMinutes
            default: return .fourHours
            }
        }
        stateService.manuallyLockedAccounts = [
            anneAccount.profile.userId: true,
            beeAccount.profile.userId: false,
            empty.profile.userId: true,
            shortEmail.profile.userId: false,
            shortName.profile.userId: true,
        ]
        let profiles = await subject.getProfilesState(
            allowLockAndLogout: true,
            isVisible: true,
            shouldAlwaysHideAddAccount: true,
            showPlaceholderToolbarIcon: true,
        ).accounts
        let unlockedStatuses = profiles.map { profile in
            profile.isUnlocked
        }
        XCTAssertEqual(
            unlockedStatuses,
            [
                false,
                true,
                true,
                true,
                false,
            ],
        )
    }

    /// `getProfilesState()` can return logged out accounts correctly.
    func test_getProfilesState_loggedOut() async {
        stateService.accounts = [
            anneAccount,
            beeAccount,
            empty,
            shortEmail,
            shortName,
        ]
        stateService.isAuthenticated = [
            anneAccount.profile.userId: true,
            beeAccount.profile.userId: false,
            empty.profile.userId: true,
            shortEmail.profile.userId: false,
            shortName.profile.userId: true,
        ]
        vaultTimeoutService.isClientLocked = [
            anneAccount.profile.userId: true,
            beeAccount.profile.userId: false,
            empty.profile.userId: false,
            shortEmail.profile.userId: false,
            shortName.profile.userId: true,
        ]
        let profiles = await subject.getProfilesState(
            allowLockAndLogout: true,
            isVisible: true,
            shouldAlwaysHideAddAccount: true,
            showPlaceholderToolbarIcon: true,
        ).accounts
        let loggedOutStatuses = profiles.map(\.isLoggedOut)
        XCTAssertEqual(
            loggedOutStatuses,
            [
                false,
                true,
                false,
                true,
                false,
            ],
        )
    }

    /// `getActiveAccount()` returns a profile switcher item.
    func test_getAccount_empty() async throws {
        stateService.accounts = [
            anneAccount,
        ]

        await assertAsyncThrows(error: StateServiceError.noActiveAccount) {
            _ = try await subject.getAccount()
        }
    }

    /// `getAccount()` returns an account when the active account is valid.
    func test_getAccount_valid() async throws {
        stateService.accounts = [
            anneAccount,
        ]
        stateService.activeAccount = anneAccount

        let active = try await subject.getAccount()
        XCTAssertEqual(
            active,
            anneAccount,
        )
    }

    /// `getAccount(for:)` returns an account when there is a match.
    func test_getAccountForProfile_match() async throws {
        stateService.accounts = [
            anneAccount,
        ]
        stateService.activeAccount = anneAccount
        let profile = ProfileSwitcherItem.fixture(
            email: anneAccount.profile.email,
            userId: anneAccount.profile.userId,
            userInitials: "AA",
        )

        let match = try await subject.getAccount(for: profile.userId)
        XCTAssertEqual(
            match,
            anneAccount,
        )
    }

    /// `getAccount(for:)` returns an error when there is no match.
    func test_getAccountForProfile_noMatch() async throws {
        stateService.accounts = [
            anneAccount,
        ]
        stateService.activeAccount = anneAccount
        let profile = ProfileSwitcherItem.fixture(
            email: beeAccount.profile.email,
            userId: beeAccount.profile.userId,
            userInitials: "BA",
        )
        await assertAsyncThrows(error: StateServiceError.noAccounts) {
            _ = try await subject.getAccount(for: profile.userId)
        }
    }

    /// `getFingerprintPhrase()` gets the account's fingerprint phrase.
    func test_getFingerprintPhrase() async throws {
        let account = Account.fixture()
        clientService.mockPlatform.userFingerprintReturnValue = "fingerprint"
        stateService.accounts = [account]
        _ = try await subject.setActiveAccount(userId: account.profile.userId)
        try await stateService.setAccountCryptographicState(.v1(privateKey: "PRIVATE_KEY"))

        let phrase = try await subject.getFingerprintPhrase()
        XCTAssertEqual(clientService.mockPlatform.userFingerprintReceivedFingerprintMaterial, account.profile.userId)
        XCTAssertEqual(phrase, "fingerprint")
    }

    /// `getFingerprintPhrase()` throws an error if there is no active account.
    func test_getFingerprintPhrase_throws() async throws {
        await assertAsyncThrows(error: StateServiceError.noActiveAccount) {
            _ = try await subject.getFingerprintPhrase()
        }
    }

    /// `getSingleSignOnOrganizationIdentifier(email:)` returns the organization identifier.
    func test_getSingleSignOnOrganizationIdentifier_success() async throws {
        client.result = .httpSuccess(testData: .singleSignOnDomainsVerified)
        let orgId = try await subject.getSingleSignOnOrganizationIdentifier(email: "foo@bar.com")
        XCTAssertEqual(orgId, "TestID")
    }

    /// `getSingleSignOnOrganizationIdentifier(email:)` returns the first organization identifier when
    /// there are multiple results in response.
    func test_getSingleSignOnOrganizationIdentifier_successInMultiple() async throws {
        client.result = .httpSuccess(testData: .singleSignOnDomainsVerifiedMultiple)
        let orgId = try await subject.getSingleSignOnOrganizationIdentifier(email: "foo@bar.com")
        XCTAssertEqual(orgId, "TestID")
    }

    /// `getSingleSignOnOrganizationIdentifier(email:)` returns `nil` when
    /// there is no data.
    func test_getSingleSignOnOrganizationIdentifier_noData() async throws {
        client.result = .httpSuccess(testData: .singleSignOnDomainsVerifiedNoData)
        let orgId = try await subject.getSingleSignOnOrganizationIdentifier(email: "foo@bar.com")
        XCTAssertNil(orgId)
    }

    /// `getSingleSignOnOrganizationIdentifier(email:)` returns `nil` when
    /// the data array is empty.
    func test_getSingleSignOnOrganizationIdentifier_emptyData() async throws {
        client.result = .httpSuccess(testData: .singleSignOnDomainsVerifiedEmptyData)
        let orgId = try await subject.getSingleSignOnOrganizationIdentifier(email: "foo@bar.com")
        XCTAssertNil(orgId)
    }

    /// `getSingleSignOnOrganizationIdentifier(email:)` returns `nil` when
    /// there is no organization identifier.
    func test_getSingleSignOnOrganizationIdentifier_noOrgId() async throws {
        client.result = .httpSuccess(testData: .singleSignOnDomainsVerifiedNoOrgId)
        let orgId = try await subject.getSingleSignOnOrganizationIdentifier(email: "foo@bar.com")
        XCTAssertNil(orgId)
    }

    /// `getSingleSignOnOrganizationIdentifier(email:)` returns `nil` when
    /// there is an empty organization identifier.
    func test_getSingleSignOnOrganizationIdentifier_emptyOrgId() async throws {
        client.result = .httpSuccess(testData: .singleSignOnDomainsVerifiedEmptyOrgId)
        let orgId = try await subject.getSingleSignOnOrganizationIdentifier(email: "foo@bar.com")
        XCTAssertNil(orgId)
    }

    /// `getSingleSignOnOrganizationIdentifier(email:)` throws when calling the API.
    func test_getSingleSignOnOrganizationIdentifier_throws() async throws {
        client.result = .httpFailure(BitwardenTestError.example)

        await assertAsyncThrows(error: BitwardenTestError.example) {
            _ = try await subject.getSingleSignOnOrganizationIdentifier(email: "foo@bar.com")
        }
    }

    /// `hasMasterPassword` returns if user has masterpassword.
    func test_hasMasterPassword_true_normal_user() async throws {
        stateService.activeAccount = Account.fixture()
        let result = try await subject.hasMasterPassword()
        XCTAssertTrue(result)
    }

    /// `hasMasterPassword` returns if user has masterpassword.
    func test_hasMasterPassword_tde_password() async throws {
        stateService.activeAccount = Account.fixtureWithTDE()
        let result = try await subject.hasMasterPassword()
        XCTAssertTrue(result)
    }

    /// `hasMasterPassword` returns if user has masterpassword.
    func test_hasMasterPassword_tde_no_password() async throws {
        stateService.activeAccount = Account.fixtureWithTdeNoPassword()
        let result = try await subject.hasMasterPassword()
        XCTAssertFalse(result)
    }

    /// `isLocked` returns the lock state of an active user.
    func test_isLocked_noUser() async {
        await assertAsyncThrows(error: StateServiceError.noActiveAccount) {
            _ = try await subject.isLocked()
        }
    }

    /// `isLocked` returns the lock state of an active user.
    func test_isLocked_noHistory() async throws {
        let account: BitwardenShared.Account = .fixture()
        stateService.activeAccount = account
        vaultTimeoutService.isClientLocked[account.profile.userId] = true
        let isLocked = try await subject.isLocked()
        XCTAssertTrue(isLocked)
    }

    /// `isLocked` returns the lock state of an active user.
    func test_isLocked_value() async throws {
        stateService.activeAccount = .fixture(profile: .fixture(userId: "1"))
        vaultTimeoutService.isClientLocked = [
            "1": false,
        ]

        let isLocked = try await subject.isLocked()
        XCTAssertFalse(isLocked)
    }

    /// `isPinUnlockAvailable` returns the pin unlock availability for the active user.
    func test_isPinUnlockAvailable_noUser() async {
        await assertAsyncThrows(error: StateServiceError.noActiveAccount) {
            _ = try await subject.isPinUnlockAvailable()
        }
    }

    /// `isPinUnlockAvailable` calls the VaultTimeoutService.
    func test_isPinUnlockAvailable() async throws {
        stateService.activeAccount = .fixture(profile: .fixture(userId: "1"))
        vaultTimeoutService.pinUnlockAvailabilityResult = .success(["1": false])
        var value = try await subject.isPinUnlockAvailable(userId: "1")
        XCTAssertFalse(value)

        vaultTimeoutService.pinUnlockAvailabilityResult = .success(["1": true])
        value = try await subject.isPinUnlockAvailable(userId: "1")
        XCTAssertTrue(value)
    }

    /// `isPinUnlockAvailable` throws errors.
    func test_isPinUnlockAvailable_error() async throws {
        stateService.activeAccount = .fixture(profile: .fixture(userId: "1"))
        vaultTimeoutService.pinUnlockAvailabilityResult = .failure(BitwardenTestError.example)

        await assertAsyncThrows(error: BitwardenTestError.example) {
            _ = try await subject.isPinUnlockAvailable(userId: "1")
        }
    }

    /// `isUserManagedByOrganization` returns false when the user isn't managed by an organization.
    func test_isUserManagedByOrganization_false() async throws {
        stateService.accounts = [.fixture(profile: .fixture(userId: "1"))]
        try await stateService.setActiveAccount(userId: "1")
        organizationService.fetchAllOrganizationsResult = .success([.fixture(id: "One")])

        let value = try await subject.isUserManagedByOrganization()
        XCTAssertFalse(value)
    }

    /// `isUserManagedByOrganization` returns false when the user doesn't belong to an organization.
    func test_isUserManagedByOrganization_noOrgs() async throws {
        stateService.accounts = [.fixture(profile: .fixture(userId: "1"))]
        try await stateService.setActiveAccount(userId: "1")
        organizationService.fetchAllOrganizationsResult = .success([])

        let value = try await subject.isUserManagedByOrganization()
        XCTAssertFalse(value)
    }

    /// `isUserManagedByOrganization` returns true if the user is managed by an organization.
    func test_isUserManagedByOrganization_true() async throws {
        stateService.accounts = [.fixture(profile: .fixture(userId: "1"))]
        try await stateService.setActiveAccount(userId: "1")
        organizationService.fetchAllOrganizationsResult =
            .success([.fixture(id: "One", userIsManagedByOrganization: true)])

        let value = try await subject.isUserManagedByOrganization()
        XCTAssertTrue(value)
    }

    /// `isUserManagedByOrganization` returns true if the user is managed by at least one organization.
    func test_isUserManagedByOrganization_true_multipleOrgs() async throws {
        stateService.accounts = [.fixture(profile: .fixture(userId: "1"))]
        try await stateService.setActiveAccount(userId: "1")
        organizationService.fetchAllOrganizationsResult =
            .success([
                .fixture(id: "One", userIsManagedByOrganization: true),
                .fixture(id: "Two"),
            ])

        let value = try await subject.isUserManagedByOrganization()
        XCTAssertTrue(value)
    }

    /// `migrateUserToKeyConnector()` migrates the user using the key connector service.
    func test_migrateUserToKeyConnector() async throws {
        keyConnectorService.migrateUserResult = .success(())

        await assertAsyncDoesNotThrow {
            try await subject.migrateUserToKeyConnector(password: "password")
        }
        XCTAssertEqual(keyConnectorService.migrateUserPassword, "password")
    }

    /// `migrateUserToKeyConnector()` throws an error if migrating the user fails.
    func test_migrateUserToKeyConnector_error() async throws {
        keyConnectorService.migrateUserResult = .failure(BitwardenTestError.example)

        await assertAsyncThrows(error: BitwardenTestError.example) {
            try await subject.migrateUserToKeyConnector(password: "password")
        }
        XCTAssertEqual(keyConnectorService.migrateUserPassword, "password")
    }

    /// `requestOtp()` makes an API request to request an OTP code for the user.
    func test_requestOtp() async throws {
        client.result = .httpSuccess(testData: .emptyResponse)

        try await subject.requestOtp()

        XCTAssertEqual(client.requests.count, 1)
        XCTAssertNil(client.requests[0].body)
        XCTAssertEqual(client.requests[0].method, .post)
        XCTAssertEqual(client.requests[0].url.absoluteString, "https://example.com/api/accounts/request-otp")
    }

    /// `revokeSelfFromOrganization(organizationId:)` makes an API request to revoke the user's access.
    func test_revokeSelfFromOrganization() async throws {
        client.result = .httpSuccess(testData: .emptyResponse)

        try await subject.revokeSelfFromOrganization(organizationId: "ORG_ID")

        XCTAssertEqual(client.requests.count, 1)
        XCTAssertNil(client.requests[0].body)
        XCTAssertEqual(client.requests[0].method, .put)
        XCTAssertEqual(
            client.requests[0].url.absoluteString,
            "https://example.com/api/organizations/ORG_ID/users/revoke-self",
        )
    }

    /// `setVaultTimeout` correctly configures the user's timeout value.
    func test_sessionTimeoutValue_active_noUser() async {
        vaultTimeoutService.sessionTimeoutValueError = StateServiceError.noActiveAccount
        await assertAsyncThrows(error: StateServiceError.noActiveAccount) {
            _ = try await subject.sessionTimeoutValue()
        }
    }

    /// `setVaultTimeout` correctly configures the user's timeout value.
    func test_sessionTimeouValue_active_success() async throws {
        let active = Account.fixture()
        stateService.activeAccount = active
        vaultTimeoutService.vaultTimeout = [
            "1": .fourHours,
        ]
        let value = try await subject.sessionTimeoutValue()
        XCTAssertEqual(value, .fourHours)
    }

    /// `setVaultTimeout` correctly configures the user's timeout value.
    func test_sessionTimeouValue_alt_success() async throws {
        vaultTimeoutService.vaultTimeout = [
            "1": .fourHours,
            "42": .never,
        ]
        let value = try await subject.sessionTimeoutValue(userId: "42")
        XCTAssertEqual(value, .never)
    }

    /// `setMasterPassword()` sets a JIT user's master password, saves their encryption keys and
    /// unlocks the vault.
    func test_setMasterPassword_JIT() async throws {
        let account = Account.fixture()
        client.result = .httpSuccess(testData: .organizationKeys)
        stateService.accountCryptographicStates["1"] = nil
        stateService.activeAccount = account

        try await subject.setMasterPassword(
            "NEW_PASSWORD",
            masterPasswordHint: "HINT",
            organizationId: "1234",
            organizationIdentifier: "ORG_ID",
            resetPasswordAutoEnroll: false,
        )

        XCTAssertEqual(
            clientRegistration.postKeysForJitPasswordRegistrationReceivedRequest,
            JitMasterPasswordRegistrationRequest(
                orgId: "1234",
                orgPublicKey: "MIIBIjAN...2QIDAQAB",
                organizationSsoIdentifier: "ORG_ID",
                userId: "1",
                salt: "user@bitwarden.com",
                masterPassword: "NEW_PASSWORD",
                masterPasswordHint: "HINT",
                resetPasswordEnroll: false,
            ),
        )

        XCTAssertEqual(stateService.accountCryptographicStates["1"], .fixtureV2())
        XCTAssertEqual(stateService.userHasMasterPassword["1"], true)

        XCTAssertEqual(
            clientService.mockCrypto.initializeUserCryptoReceivedReq,
            InitUserCryptoRequest(
                userId: "1",
                kdfParams: account.kdf.sdkKdf,
                email: account.profile.email,
                accountCryptographicState: .fixtureV2(),
                method: .decryptedKey(decryptedUserKey: "USER_KEY"),
                upgradeToken: nil,
            ),
        )

        // The SDK handles server-side calls; only the org public key GET should be made.
        let requests = client.requests
        XCTAssertEqual(requests.count, 1)
        XCTAssertEqual(requests[0].url.absoluteString, "https://example.com/api/organizations/1234/public-key")
        XCTAssertNil(clientService.mockAuth.makeRegisterKeysReceivedArguments?.email)
    }

    /// `setMasterPassword()` passes `resetPasswordEnroll: true` when enrollment is requested for a JIT user.
    func test_setMasterPassword_JIT_resetPasswordEnroll() async throws {
        let account = Account.fixture()
        client.result = .httpSuccess(testData: .organizationKeys)
        stateService.accountCryptographicStates["1"] = nil
        stateService.activeAccount = account

        try await subject.setMasterPassword(
            "NEW_PASSWORD",
            masterPasswordHint: "",
            organizationId: "1234",
            organizationIdentifier: "ORG_ID",
            resetPasswordAutoEnroll: true,
        )

        XCTAssertEqual(
            clientRegistration.postKeysForJitPasswordRegistrationReceivedRequest?.resetPasswordEnroll,
            true,
        )
        // Empty hint is converted to nil.
        XCTAssertNil(
            clientRegistration.postKeysForJitPasswordRegistrationReceivedRequest?.masterPasswordHint,
        )

        // SDK handles enrollment — no separate enrollment API call, only the org keys GET.
        let requests = client.requests
        XCTAssertEqual(requests.count, 1)
        XCTAssertEqual(requests[0].url.absoluteString, "https://example.com/api/organizations/1234/public-key")
    }

    /// `setMasterPassword()` sets the user's master password using the JIT v1 path, saves their
    /// encryption keys and unlocks the vault.
    func test_setMasterPassword_JIT_v1() async throws { // swiftlint:disable:this function_body_length
        let account = Account.fixture(profile: .fixture(
            userDecryptionOptions: UserDecryptionOptions(
                hasMasterPassword: true,
                masterPasswordUnlock: .fixture(),
                keyConnectorOption: nil,
                trustedDeviceOption: nil,
            ),
        ))
        client.result = .httpSuccess(testData: .emptyResponse)
        configService.featureFlagsBool[.accountEncryptionV2JITPassword] = false
        // Account encryption keys don't exist until after a MP has been set for non-TDE users.
        stateService.accountCryptographicStates["1"] = nil
        stateService.activeAccount = account

        try await subject.setMasterPassword(
            "NEW_PASSWORD",
            masterPasswordHint: "HINT",
            organizationId: "1234",
            organizationIdentifier: "ORG_ID",
            resetPasswordAutoEnroll: false,
        )

        XCTAssertEqual(clientService.mockAuth.makeRegisterKeysReceivedArguments?.kdf, account.kdf.sdkKdf)
        XCTAssertEqual(clientService.mockAuth.makeRegisterKeysReceivedArguments?.email, account.profile.email)
        XCTAssertEqual(clientService.mockAuth.makeRegisterKeysReceivedArguments?.password, "NEW_PASSWORD")

        XCTAssertEqual(clientService.mockAuth.hashPasswordReceivedArguments?.email, account.profile.email)
        XCTAssertEqual(clientService.mockAuth.hashPasswordReceivedArguments?.kdfParams, account.kdf.sdkKdf)
        XCTAssertEqual(clientService.mockAuth.hashPasswordReceivedArguments?.password, "NEW_PASSWORD")
        XCTAssertEqual(clientService.mockAuth.hashPasswordReceivedArguments?.purpose, .serverAuthorization)

        let requests = client.requests
        XCTAssertEqual(requests.count, 1)

        XCTAssertEqual(requests[0].url.absoluteString, "https://example.com/api/accounts/set-password")

        XCTAssertEqual(stateService.accountCryptographicStates["1"], .v1(privateKey: "private"))
        XCTAssertEqual(stateService.userHasMasterPassword["1"], true)
        XCTAssertEqual(
            stateService.masterPasswordUnlockByUserId["1"],
            MasterPasswordUnlockResponseModel(
                kdf: KdfConfig(kdfType: .pbkdf2sha256, iterations: Constants.pbkdf2Iterations),
                masterKeyEncryptedUserKey: "encryptedUserKey",
                salt: "user@bitwarden.com",
            ),
        )

        XCTAssertEqual(
            clientService.mockCrypto.initializeUserCryptoReceivedReq,
            InitUserCryptoRequest(
                userId: "1",
                kdfParams: account.kdf.sdkKdf,
                email: account.profile.email,
                accountCryptographicState: .v1(privateKey: "private"),
                method: .masterPasswordUnlock(
                    password: "NEW_PASSWORD",
                    masterPasswordUnlock: MasterPasswordUnlockData(
                        kdf: .pbkdf2(iterations: UInt32(Constants.pbkdf2Iterations)),
                        masterKeyWrappedUserKey: "MASTER_KEY_ENCRYPTED_USER_KEY",
                        salt: "SALT",
                    ),
                ),
                upgradeToken: nil,
            ),
        )
    }

    /// `setMasterPassword()` throws an error if one occurs for a TDE user.
    func test_setMasterPassword_TDE_error() async {
        clientService.mockCrypto.makeUpdatePasswordThrowableError = BitwardenTestError.example
        stateService.activeAccount = Account.fixtureWithTdeNoPassword()
        stateService.accountCryptographicStates["1"] = .v1(privateKey: "PRIVATE_KEY")

        await assertAsyncThrows(error: BitwardenTestError.example) {
            try await subject.setMasterPassword(
                "PASSWORD",
                masterPasswordHint: "HINT",
                organizationId: "1234",
                organizationIdentifier: "ORG_ID",
                resetPasswordAutoEnroll: false,
            )
        }
    }

    /// `purgeExpiredUserSessionKeys()` deletes the `.userSessionKey` for an account whose session
    /// has timed out.
    func test_purgeExpiredUserSessionKeys_deletesExpiredKey() async {
        stateService.accounts = [anneAccount]
        stateService.activeAccount = anneAccount
        stateService.isAuthenticated[anneAccount.profile.userId] = true
        vaultTimeoutService.vaultTimeout[anneAccount.profile.userId] = .fifteenMinutes
        vaultTimeoutService.shouldSessionTimeout[anneAccount.profile.userId] = true

        await subject.purgeExpiredUserSessionKeys()

        XCTAssertEqual(keychainService.deleteUserAuthKeyCallsCount, 1)
        XCTAssertEqual(
            keychainService.deleteUserAuthKeyReceivedItem,
            .userSessionKey(userId: anneAccount.profile.userId),
        )
        XCTAssertEqual(
            flightRecorder.logMessages,
            [
                "[SessionCleanup] Purged expired userSessionKey for \(anneAccount.profile.userId)",
                "[SessionCleanup] Finished, purged 1 expired userSessionKey item(s)",
            ],
        )
    }

    /// `purgeExpiredUserSessionKeys()` doesn't delete the `.userSessionKey` for an account whose
    /// session hasn't timed out.
    func test_purgeExpiredUserSessionKeys_skipsNotTimedOut() async {
        stateService.accounts = [anneAccount]
        stateService.activeAccount = anneAccount
        stateService.isAuthenticated[anneAccount.profile.userId] = true
        vaultTimeoutService.vaultTimeout[anneAccount.profile.userId] = .fifteenMinutes
        vaultTimeoutService.shouldSessionTimeout[anneAccount.profile.userId] = false

        await subject.purgeExpiredUserSessionKeys()

        XCTAssertEqual(keychainService.deleteUserAuthKeyCallsCount, 0)
        XCTAssertEqual(
            flightRecorder.logMessages,
            [
                "[SessionCleanup] Skipped \(anneAccount.profile.userId): session timeout not yet elapsed",
                "[SessionCleanup] Finished, purged 0 expired userSessionKey item(s)",
            ],
        )
    }

    /// `purgeExpiredUserSessionKeys()` skips accounts with a `.never` or `.onAppRestart` timeout
    /// value, even if `VaultTimeoutService` reports a time-based timeout.
    func test_purgeExpiredUserSessionKeys_skipsNeverAndOnAppRestart() async {
        stateService.accounts = [anneAccount, beeAccount]
        stateService.activeAccount = anneAccount
        stateService.isAuthenticated[anneAccount.profile.userId] = true
        stateService.isAuthenticated[beeAccount.profile.userId] = true
        vaultTimeoutService.vaultTimeout[anneAccount.profile.userId] = .never
        vaultTimeoutService.vaultTimeout[beeAccount.profile.userId] = .onAppRestart
        vaultTimeoutService.shouldSessionTimeout[anneAccount.profile.userId] = true
        vaultTimeoutService.shouldSessionTimeout[beeAccount.profile.userId] = true

        await subject.purgeExpiredUserSessionKeys()

        XCTAssertEqual(keychainService.deleteUserAuthKeyCallsCount, 0)
        XCTAssertEqual(
            flightRecorder.logMessages,
            [
                "[SessionCleanup] Skipped \(anneAccount.profile.userId): timeout value doesn't share the session key",
                "[SessionCleanup] Skipped \(beeAccount.profile.userId): timeout value doesn't share the session key",
                "[SessionCleanup] Finished, purged 0 expired userSessionKey item(s)",
            ],
        )
    }

    /// `purgeExpiredUserSessionKeys()` skips an account that's already (soft) logged out.
    func test_purgeExpiredUserSessionKeys_skipsLoggedOutAccount() async {
        stateService.accounts = [anneAccount]
        stateService.activeAccount = anneAccount
        stateService.isAuthenticated[anneAccount.profile.userId] = false
        vaultTimeoutService.vaultTimeout[anneAccount.profile.userId] = .fifteenMinutes
        vaultTimeoutService.shouldSessionTimeout[anneAccount.profile.userId] = true

        await subject.purgeExpiredUserSessionKeys()

        XCTAssertEqual(keychainService.deleteUserAuthKeyCallsCount, 0)
        XCTAssertEqual(
            flightRecorder.logMessages,
            [
                "[SessionCleanup] Skipped \(anneAccount.profile.userId): logged out",
                "[SessionCleanup] Finished, purged 0 expired userSessionKey item(s)",
            ],
        )
    }

    /// `purgeExpiredUserSessionKeys()` purges every timed-out account, not just the active one,
    /// and logs the total count purged.
    func test_purgeExpiredUserSessionKeys_multipleAccounts() async {
        stateService.accounts = [anneAccount, beeAccount]
        stateService.activeAccount = beeAccount
        stateService.isAuthenticated[anneAccount.profile.userId] = true
        stateService.isAuthenticated[beeAccount.profile.userId] = true
        vaultTimeoutService.vaultTimeout[anneAccount.profile.userId] = .fifteenMinutes
        vaultTimeoutService.vaultTimeout[beeAccount.profile.userId] = .fiveMinutes
        vaultTimeoutService.shouldSessionTimeout[anneAccount.profile.userId] = true
        vaultTimeoutService.shouldSessionTimeout[beeAccount.profile.userId] = true

        await subject.purgeExpiredUserSessionKeys()

        XCTAssertEqual(keychainService.deleteUserAuthKeyCallsCount, 2)
        XCTAssertEqual(
            flightRecorder.logMessages,
            [
                "[SessionCleanup] Purged expired userSessionKey for \(anneAccount.profile.userId)",
                "[SessionCleanup] Purged expired userSessionKey for \(beeAccount.profile.userId)",
                "[SessionCleanup] Finished, purged 2 expired userSessionKey item(s)",
            ],
        )
    }

    /// `purgeExpiredUserSessionKeys()` never locks or logs out an account, even when a non-active
    /// account times out — that side effect remains exclusive to `checkSessionTimeouts`.
    func test_purgeExpiredUserSessionKeys_neverLocksOrLogsOut() async {
        stateService.accounts = [anneAccount, beeAccount]
        stateService.activeAccount = beeAccount
        stateService.isAuthenticated[anneAccount.profile.userId] = true
        vaultTimeoutService.vaultTimeout[anneAccount.profile.userId] = .fifteenMinutes
        vaultTimeoutService.shouldSessionTimeout[anneAccount.profile.userId] = true
        vaultTimeoutService.sessionTimeoutAction[anneAccount.profile.userId] = .logout

        await subject.purgeExpiredUserSessionKeys()

        XCTAssertFalse(vaultTimeoutService.isLocked(userId: anneAccount.profile.userId))
        XCTAssertFalse(vaultTimeoutService.removedIds.contains(anneAccount.profile.userId))
        XCTAssertFalse(stateService.accountsLoggedOut.contains(anneAccount.profile.userId))
    }

    /// `purgeExpiredUserSessionKeys()` is a no-op when there are no accounts.
    func test_purgeExpiredUserSessionKeys_noAccounts() async {
        stateService.accounts = []

        await subject.purgeExpiredUserSessionKeys()

        XCTAssertEqual(keychainService.deleteUserAuthKeyCallsCount, 0)
        XCTAssertTrue(flightRecorder.logMessages.isEmpty)
    }

    /// `purgeExpiredUserSessionKeys()` logs an error if one occurs while checking timeouts.
    func test_purgeExpiredUserSessionKeys_error() async {
        stateService.accounts = [anneAccount]
        stateService.activeAccount = anneAccount
        stateService.isAuthenticated[anneAccount.profile.userId] = true
        vaultTimeoutService.sessionTimeoutValueError = BitwardenTestError.example

        await subject.purgeExpiredUserSessionKeys()

        waitFor(!errorReporter.errors.isEmpty)
        XCTAssertEqual(errorReporter.errors as? [BitwardenTestError], [.example])
    }

    /// `purgeExpiredUserSessionKeys()` keeps purging remaining accounts when one account fails,
    /// and only counts the accounts that were actually purged.
    func test_purgeExpiredUserSessionKeys_errorOnOneAccount_continuesWithOthers() async {
        stateService.accounts = [anneAccount, beeAccount]
        stateService.activeAccount = beeAccount
        stateService.isAuthenticated[anneAccount.profile.userId] = true
        stateService.isAuthenticated[beeAccount.profile.userId] = true
        vaultTimeoutService.vaultTimeout[anneAccount.profile.userId] = .fifteenMinutes
        vaultTimeoutService.vaultTimeout[beeAccount.profile.userId] = .fiveMinutes
        vaultTimeoutService.shouldSessionTimeout[anneAccount.profile.userId] = true
        vaultTimeoutService.shouldSessionTimeout[beeAccount.profile.userId] = true
        keychainService.deleteUserAuthKeyClosure = { item in
            if item == .userSessionKey(userId: self.anneAccount.profile.userId) {
                throw BitwardenTestError.example
            }
        }

        await subject.purgeExpiredUserSessionKeys()

        XCTAssertEqual(keychainService.deleteUserAuthKeyCallsCount, 2)
        XCTAssertEqual(errorReporter.errors as? [BitwardenTestError], [.example])
        XCTAssertEqual(
            flightRecorder.logMessages,
            [
                "[SessionCleanup] Purge failed for \(anneAccount.profile.userId): \(BitwardenTestError.example)",
                "[SessionCleanup] Purged expired userSessionKey for \(beeAccount.profile.userId)",
                "[SessionCleanup] Finished, purged 1 expired userSessionKey item(s)",
            ],
        )
    }

    // MARK: startObservingUserSessionKeyFeatureFlag

    /// `startObservingUserSessionKeyFeatureFlag()` ignores pre-auth config emissions.
    func test_startObservingUserSessionKeyFeatureFlag_preAuthConfig_ignored() async throws {
        subject.startObservingUserSessionKeyFeatureFlag()
        stateService.accounts = [anneAccount]
        stateService.environmentURLs[anneAccount.profile.userId] = .defaultUS

        configService.configSubject.send(MetaServerConfig(
            isPreAuth: true,
            userId: anneAccount.profile.userId,
            serverConfig: makeServerConfig(flagValue: false),
        ))
        try await Task.sleep(nanoseconds: 100_000_000)

        XCTAssertEqual(keychainService.deleteUserAuthKeyCallsCount, 0)
    }

    /// `startObservingUserSessionKeyFeatureFlag()` cleans up `.userSessionKey` items on the first
    /// emission when the flag is OFF — this handles the kill-and-relaunch scenario where the flag
    /// was ON during a previous session.
    func test_startObservingUserSessionKeyFeatureFlag_firstEmission_flagOff_cleansUp() async throws {
        subject.startObservingUserSessionKeyFeatureFlag()
        stateService.accounts = [anneAccount]
        stateService.environmentURLs[anneAccount.profile.userId] = anneAccount.settings.environmentUrls

        configService.configSubject.send(MetaServerConfig(
            isPreAuth: false,
            userId: anneAccount.profile.userId,
            serverConfig: makeServerConfig(flagValue: false),
        ))
        try await waitForAsync { self.keychainService.deleteUserAuthKeyCallsCount > 0 }

        XCTAssertEqual(keychainService.deleteUserAuthKeyCallsCount, 1)
        XCTAssertEqual(
            keychainService.deleteUserAuthKeyReceivedItem,
            .userSessionKey(userId: anneAccount.profile.userId),
        )
    }

    /// `startObservingUserSessionKeyFeatureFlag()` does not clean up on the first emission when
    /// the flag is ON.
    func test_startObservingUserSessionKeyFeatureFlag_firstEmission_flagOn_noCleanup() async throws {
        subject.startObservingUserSessionKeyFeatureFlag()
        stateService.accounts = [anneAccount]
        stateService.environmentURLs[anneAccount.profile.userId] = .defaultUS

        configService.configSubject.send(MetaServerConfig(
            isPreAuth: false,
            userId: anneAccount.profile.userId,
            serverConfig: makeServerConfig(flagValue: true),
        ))
        try await Task.sleep(nanoseconds: 100_000_000)

        XCTAssertEqual(keychainService.deleteUserAuthKeyCallsCount, 0)
    }

    /// `startObservingUserSessionKeyFeatureFlag()` deletes `.userSessionKey` items for all accounts
    /// on the same server when the flag flips from ON to OFF.
    func test_startObservingUserSessionKeyFeatureFlag_flagFlipsOff_deletesMatchingAccounts() async throws {
        subject.startObservingUserSessionKeyFeatureFlag()
        stateService.accounts = [anneAccount, beeAccount]
        stateService.environmentURLs[anneAccount.profile.userId] = anneAccount.settings.environmentUrls
        stateService.environmentURLs[beeAccount.profile.userId] = beeAccount.settings.environmentUrls

        // First emission: flag ON — records value, no cleanup.
        configService.configSubject.send(MetaServerConfig(
            isPreAuth: false,
            userId: anneAccount.profile.userId,
            serverConfig: makeServerConfig(flagValue: true),
        ))
        try await Task.sleep(nanoseconds: 100_000_000)
        XCTAssertEqual(keychainService.deleteUserAuthKeyCallsCount, 0)

        // Second emission: flag OFF — cleanup fires for both accounts on the same server.
        var deletedItems: [BitwardenKeychainItem] = []
        keychainService.deleteUserAuthKeyClosure = { deletedItems.append($0) }
        configService.configSubject.send(MetaServerConfig(
            isPreAuth: false,
            userId: anneAccount.profile.userId,
            serverConfig: makeServerConfig(flagValue: false),
        ))
        try await waitForAsync { deletedItems.count >= 2 }

        XCTAssertEqual(deletedItems.count, 2)
        XCTAssertTrue(deletedItems.contains(.userSessionKey(userId: anneAccount.profile.userId)))
        XCTAssertTrue(deletedItems.contains(.userSessionKey(userId: beeAccount.profile.userId)))
    }

    /// `startObservingUserSessionKeyFeatureFlag()` does not delete `.userSessionKey` for accounts
    /// on a different server when the flag flips OFF.
    func test_startObservingUserSessionKeyFeatureFlag_flagFlipsOff_skipsOtherServerAccounts() async throws {
        let beeOnDifferentServer = Account.fixture(
            profile: beeAccount.profile,
            settings: .fixture(environmentURLs: .defaultEU),
        )
        subject.startObservingUserSessionKeyFeatureFlag()
        stateService.accounts = [anneAccount, beeOnDifferentServer]
        stateService.environmentURLs[anneAccount.profile.userId] = anneAccount.settings.environmentUrls
        stateService.environmentURLs[beeAccount.profile.userId] = .defaultEU

        // First emission: flag ON for anneAccount's server.
        configService.configSubject.send(MetaServerConfig(
            isPreAuth: false,
            userId: anneAccount.profile.userId,
            serverConfig: makeServerConfig(flagValue: true),
        ))
        try await Task.sleep(nanoseconds: 100_000_000)

        // Flag flips OFF for anneAccount's server (US) — beeAccount is on EU, must be untouched.
        var deletedItems: [BitwardenKeychainItem] = []
        keychainService.deleteUserAuthKeyClosure = { deletedItems.append($0) }
        configService.configSubject.send(MetaServerConfig(
            isPreAuth: false,
            userId: anneAccount.profile.userId,
            serverConfig: makeServerConfig(flagValue: false),
        ))
        try await waitForAsync { deletedItems.count >= 1 }

        XCTAssertEqual(deletedItems.count, 1)
        XCTAssertTrue(deletedItems.contains(.userSessionKey(userId: anneAccount.profile.userId)))
        XCTAssertFalse(deletedItems.contains(.userSessionKey(userId: beeAccount.profile.userId)))
    }

    /// `startObservingUserSessionKeyFeatureFlag()` does not clean up when the flag flips from
    /// OFF to ON.
    func test_startObservingUserSessionKeyFeatureFlag_flagFlipsOn_noCleanup() async throws {
        subject.startObservingUserSessionKeyFeatureFlag()
        stateService.accounts = [anneAccount]
        stateService.environmentURLs[anneAccount.profile.userId] = .defaultUS

        // Record flag as OFF first.
        configService.configSubject.send(MetaServerConfig(
            isPreAuth: false,
            userId: anneAccount.profile.userId,
            serverConfig: makeServerConfig(flagValue: false),
        ))
        try await Task.sleep(nanoseconds: 100_000_000)
        keychainService.deleteUserAuthKeyCallsCount = 0

        // Flag flips ON — no cleanup expected.
        configService.configSubject.send(MetaServerConfig(
            isPreAuth: false,
            userId: anneAccount.profile.userId,
            serverConfig: makeServerConfig(flagValue: true),
        ))
        try await Task.sleep(nanoseconds: 100_000_000)

        XCTAssertEqual(keychainService.deleteUserAuthKeyCallsCount, 0)
    }

    /// `startObservingUserSessionKeyFeatureFlag()` does not trigger a second cleanup when the
    /// flag stays OFF across two consecutive emissions.
    func test_startObservingUserSessionKeyFeatureFlag_flagStaysFalse_noRepeatCleanup() async throws {
        subject.startObservingUserSessionKeyFeatureFlag()
        stateService.accounts = [anneAccount]
        stateService.environmentURLs[anneAccount.profile.userId] = anneAccount.settings.environmentUrls

        // First emission: flag OFF — cleanup fires once.
        configService.configSubject.send(MetaServerConfig(
            isPreAuth: false,
            userId: anneAccount.profile.userId,
            serverConfig: makeServerConfig(flagValue: false),
        ))
        try await waitForAsync { self.keychainService.deleteUserAuthKeyCallsCount > 0 }
        XCTAssertEqual(keychainService.deleteUserAuthKeyCallsCount, 1)

        // Second emission: flag still OFF — no additional cleanup.
        configService.configSubject.send(MetaServerConfig(
            isPreAuth: false,
            userId: anneAccount.profile.userId,
            serverConfig: makeServerConfig(flagValue: false),
        ))
        try await Task.sleep(nanoseconds: 100_000_000)

        XCTAssertEqual(keychainService.deleteUserAuthKeyCallsCount, 1)
    }

    /// `setMasterPassword()` sets a TDE user's master password, saves their encryption keys, enrolls
    /// the user in password reset and unlocks the vault.
    func test_setMasterPassword_TDE_resetPasswordEnrollment() async throws {
        client.results = [
            .httpSuccess(testData: .emptyResponse),
            .httpSuccess(testData: .organizationKeys),
            .httpSuccess(testData: .emptyResponse),
        ]
        clientService.mockCrypto.enrollAdminPasswordResetReturnValue = "RESET_PASSWORD_KEY"
        clientService.mockCrypto.makeUpdatePasswordReturnValue = UpdatePasswordResponse(
            passwordHash: "NEW_PASSWORD_HASH",
            newKey: "NEW_KEY",
        )
        stateService.accountCryptographicStates["1"] = .v1(privateKey: "PRIVATE_KEY")
        stateService.activeAccount = Account.fixtureWithTDE()

        try await subject.setMasterPassword(
            "NEW_PASSWORD",
            masterPasswordHint: "HINT",
            organizationId: "1234",
            organizationIdentifier: "ORG_ID",
            resetPasswordAutoEnroll: true,
        )

        XCTAssertEqual(clientService.mockCrypto.makeUpdatePasswordReceivedNewPassword, "NEW_PASSWORD")
        XCTAssertEqual(
            stateService.accountCryptographicStates["1"],
            .v1(privateKey: "PRIVATE_KEY"),
        )
        XCTAssertEqual(stateService.userHasMasterPassword["1"], true)
        XCTAssertEqual(
            stateService.masterPasswordUnlockByUserId["1"],
            MasterPasswordUnlockResponseModel(
                kdf: KdfConfig(kdfType: .pbkdf2sha256, iterations: Constants.pbkdf2Iterations),
                masterKeyEncryptedUserKey: "NEW_KEY",
                salt: "user@bitwarden.com",
            ),
        )

        XCTAssertEqual(clientService.mockCrypto.enrollAdminPasswordResetReceivedPublicKey, "MIIBIjAN...2QIDAQAB")

        let requests = client.requests
        XCTAssertEqual(requests.count, 3)

        XCTAssertEqual(
            requests[0].url.absoluteString,
            "https://example.com/api/accounts/set-password",
        )
        XCTAssertEqual(
            requests[1].url.absoluteString,
            "https://example.com/api/organizations/1234/public-key",
        )
        XCTAssertEqual(
            requests[2].url.absoluteString,
            "https://example.com/api/organizations/1234/users/1/reset-password-enrollment",
        )
    }

    /// `setMasterPassword()` sets a TDE user's master password, saves their encryption keys and
    /// unlocks the vault.
    func test_setMasterPassword_TDE() async throws {
        var account = Account.fixtureWithTDE()
        account.profile.userDecryptionOptions?.masterPasswordUnlock = .fixture()
        client.result = .httpSuccess(testData: .emptyResponse)
        clientService.mockCrypto.makeUpdatePasswordReturnValue = UpdatePasswordResponse(
            passwordHash: "NEW_PASSWORD_HASH",
            newKey: "NEW_KEY",
        )
        stateService.accountCryptographicStates["1"] = .fixtureV2()
        stateService.activeAccount = account

        try await subject.setMasterPassword(
            "NEW_PASSWORD",
            masterPasswordHint: "HINT",
            organizationId: "1234",
            organizationIdentifier: "ORG_ID",
            resetPasswordAutoEnroll: false,
        )

        XCTAssertEqual(clientService.mockCrypto.makeUpdatePasswordReceivedNewPassword, "NEW_PASSWORD")

        let requests = client.requests
        XCTAssertEqual(requests.count, 1)

        XCTAssertEqual(requests[0].url.absoluteString, "https://example.com/api/accounts/set-password")

        XCTAssertEqual(stateService.accountCryptographicStates["1"], .fixtureV2())
        XCTAssertEqual(stateService.userHasMasterPassword["1"], true)
        XCTAssertEqual(
            stateService.masterPasswordUnlockByUserId["1"],
            MasterPasswordUnlockResponseModel(
                kdf: KdfConfig(kdfType: .pbkdf2sha256, iterations: Constants.pbkdf2Iterations),
                masterKeyEncryptedUserKey: "NEW_KEY",
                salt: "user@bitwarden.com",
            ),
        )

        XCTAssertEqual(
            clientService.mockCrypto.initializeUserCryptoReceivedReq,
            InitUserCryptoRequest(
                userId: "1",
                kdfParams: account.kdf.sdkKdf,
                email: account.profile.email,
                accountCryptographicState: .fixtureV2(),
                method: .masterPasswordUnlock(
                    password: "NEW_PASSWORD",
                    masterPasswordUnlock: MasterPasswordUnlockData(
                        kdf: .pbkdf2(iterations: UInt32(Constants.pbkdf2Iterations)),
                        masterKeyWrappedUserKey: "MASTER_KEY_ENCRYPTED_USER_KEY",
                        salt: "SALT",
                    ),
                ),
                upgradeToken: nil,
            ),
        )
    }

    /// `setLastActiveAccountTime` throws when there is no active account.
    func test_setLastActiveAccountTime_noUser() async {
        await assertAsyncThrows(error: StateServiceError.noActiveAccount) {
            try await subject.setLastActiveAccountTime()
        }
    }

    /// `setLastActiveAccountTime` records the current time for the active account.
    func test_setLastActiveAccountTime_success() async throws {
        let active = Account.fixture()
        stateService.activeAccount = active
        try await subject.setLastActiveAccountTime()
        XCTAssertNotNil(vaultTimeoutService.lastActiveTime[active.profile.userId])
    }

    /// `setVaultTimeout` correctly configures the user's timeout value.
    func test_setVaultTimeout_noUser() async {
        await assertAsyncThrows(error: StateServiceError.noActiveAccount) {
            try await subject.setVaultTimeout(value: .fourHours)
        }
    }

    /// `setVaultTimeout` correctly configures the user's timeout value.
    func test_setVaultTimeout_success() async throws {
        let active = Account.fixture()
        stateService.activeAccount = active
        try await subject.setVaultTimeout(value: .fourHours)
        XCTAssertEqual(vaultTimeoutService.vaultTimeout[active.profile.userId], .fourHours)
    }

    /// `setVaultTimeout` correctly configures the user's timeout value.
    func test_setVaultTimeout_never_cryptoError() async throws {
        let active = Account.fixture()
        stateService.activeAccount = active
        clientService.mockCrypto.getUserEncryptionKeyThrowableError = BitwardenTestError.example
        await assertAsyncThrows(error: BitwardenTestError.example) {
            try await subject.setVaultTimeout(value: .never)
        }
    }

    /// `setVaultTimeout` correctly configures the user's timeout value.
    func test_setVaultTimeout_deleteNeverlock_error() async throws {
        let active = Account.fixture()
        stateService.activeAccount = active
        vaultTimeoutService.vaultTimeout = [
            active.profile.userId: .never,
        ]
        keychainService.deleteUserAuthKeyThrowableError = BitwardenTestError.example
        try await subject.setVaultTimeout(value: .fiveMinutes)
        XCTAssertEqual(vaultTimeoutService.vaultTimeout["1"], .fiveMinutes)
    }

    /// `setVaultTimeout` correctly configures the user's timeout value.
    func test_setVaultTimeout_deleteNeverlock_success() async throws {
        let active = Account.fixture()
        stateService.activeAccount = active
        vaultTimeoutService.vaultTimeout = [
            active.profile.userId: .never,
        ]
        try await subject.setVaultTimeout(value: .fiveMinutes)
        XCTAssertTrue(keychainService.deleteUserAuthKeyCalled)
    }

    /// `setVaultTimeout` correctly configures the user's timeout value.
    func test_setVaultTimeout_never_success() async throws {
        let active = Account.fixture()
        stateService.activeAccount = active
        clientService.mockCrypto.getUserEncryptionKeyReturnValue = "pasta"
        try await subject.setVaultTimeout(value: .never)
        XCTAssertEqual(vaultTimeoutService.vaultTimeout[active.profile.userId], .never)
        XCTAssertEqual(keychainService.setUserAuthKeyReceivedArguments?.value, "pasta")
        XCTAssertEqual(
            keychainService.setUserAuthKeyReceivedArguments?.item,
            BitwardenKeychainItem.neverLock(userId: active.profile.userId),
        )
    }

    // MARK: setVaultTimeout — userSessionKey

    /// `setVaultTimeout` deletes the `.userSessionKey` item when the new timeout value does not
    /// allow user session key sharing.
    func test_setVaultTimeout_userSessionKey_deletesWhenTimeoutExcludesSharing() async throws {
        let active = Account.fixture()
        stateService.activeAccount = active

        try await subject.setVaultTimeout(value: .onAppRestart)

        XCTAssertEqual(
            keychainService.deleteUserAuthKeyReceivedItem,
            .userSessionKey(userId: active.profile.userId),
        )
    }

    /// `setVaultTimeout` does not write the `.userSessionKey` item when switching from a timeout
    /// that excludes sharing to one that allows it while `enableUserSessionKeySharing` is OFF.
    func test_setVaultTimeout_userSessionKey_featureFlagOff_doesNotWrite() async throws {
        let active = Account.fixture()
        stateService.activeAccount = active
        vaultTimeoutService.vaultTimeout[active.profile.userId] = .onAppRestart
        configService.featureFlagsBool[.enableUserSessionKeySharing] = false

        try await subject.setVaultTimeout(value: .fifteenMinutes)

        XCTAssertFalse(keychainService.setUserAuthKeyCalled)
    }

    /// `setVaultTimeout` does not write the `.userSessionKey` item when switching from a timeout
    /// that excludes sharing to one that allows it while the vault is locked.
    func test_setVaultTimeout_userSessionKey_vaultLocked_doesNotWrite() async throws {
        let active = Account.fixture()
        stateService.activeAccount = active
        vaultTimeoutService.vaultTimeout[active.profile.userId] = .onAppRestart
        configService.featureFlagsBool[.enableUserSessionKeySharing] = true
        vaultTimeoutService.isClientLocked[active.profile.userId] = true

        try await subject.setVaultTimeout(value: .fifteenMinutes)

        XCTAssertFalse(keychainService.setUserAuthKeyCalled)
    }

    /// `setVaultTimeout` does not re-write the `.userSessionKey` item when switching between two
    /// sharing-eligible timeouts, since the key is already on the keychain.
    func test_setVaultTimeout_userSessionKey_currentValueAlreadyAllowsSharing_doesNotWrite() async throws {
        let active = Account.fixture()
        stateService.activeAccount = active
        vaultTimeoutService.vaultTimeout[active.profile.userId] = .fiveMinutes
        configService.featureFlagsBool[.enableUserSessionKeySharing] = true
        vaultTimeoutService.isClientLocked[active.profile.userId] = false

        try await subject.setVaultTimeout(value: .fifteenMinutes)

        XCTAssertFalse(keychainService.setUserAuthKeyCalled)
    }

    /// `setVaultTimeout` writes the `.userSessionKey` item when switching from a timeout that
    /// excludes sharing to one that allows it while `enableUserSessionKeySharing` is ON, the user
    /// has opted in, and the vault is unlocked.
    func test_setVaultTimeout_userSessionKey_featureFlagOn_vaultUnlocked_writes() async throws {
        let active = Account.fixture()
        stateService.activeAccount = active
        vaultTimeoutService.vaultTimeout[active.profile.userId] = .onAppRestart
        configService.featureFlagsBool[.enableUserSessionKeySharing] = true
        vaultTimeoutService.isClientLocked[active.profile.userId] = false
        keychainService.getUserAuthKeyValueReturnValue = "true"
        clientService.mockCrypto.getUserEncryptionKeyReturnValue = "SESSION_KEY"

        try await subject.setVaultTimeout(value: .fifteenMinutes)

        XCTAssertTrue(keychainService.setUserAuthKeyCalled)
        XCTAssertEqual(
            keychainService.setUserAuthKeyReceivedArguments?.item,
            .userSessionKey(userId: active.profile.userId),
        )
        XCTAssertEqual(keychainService.setUserAuthKeyReceivedArguments?.value, "SESSION_KEY")
    }

    /// `setVaultTimeout` does not write the `.userSessionKey` item when switching from a timeout
    /// that excludes sharing to one that allows it while the feature flag and timeout both allow
    /// sharing, but the user has not opted in via `setUserSessionKeySharingEnabled(_:userId:)`.
    func test_setVaultTimeout_userSessionKey_preferenceDisabled_doesNotWrite() async throws {
        let active = Account.fixture()
        stateService.activeAccount = active
        vaultTimeoutService.vaultTimeout[active.profile.userId] = .onAppRestart
        configService.featureFlagsBool[.enableUserSessionKeySharing] = true
        vaultTimeoutService.isClientLocked[active.profile.userId] = false
        keychainService.getUserAuthKeyValueReturnValue = "false"
        clientService.mockCrypto.getUserEncryptionKeyReturnValue = "SESSION_KEY"

        try await subject.setVaultTimeout(value: .fifteenMinutes)

        XCTAssertFalse(keychainService.setUserAuthKeyCalled)
    }

    /// `setVaultTimeout` logs the error and still applies the new timeout value when deleting the
    /// `.userSessionKey` item fails.
    func test_setVaultTimeout_userSessionKey_deleteError_logsError() async throws {
        let active = Account.fixture()
        stateService.activeAccount = active
        keychainService.deleteUserAuthKeyThrowableError = BitwardenTestError.example

        try await subject.setVaultTimeout(value: .onAppRestart)

        XCTAssertEqual(errorReporter.errors as? [BitwardenTestError], [.example])
        XCTAssertEqual(vaultTimeoutService.vaultTimeout[active.profile.userId], .onAppRestart)
    }

    /// `setVaultTimeout` logs the error and still applies the new timeout value when writing the
    /// `.userSessionKey` item fails.
    func test_setVaultTimeout_userSessionKey_writeError_logsError() async throws {
        let active = Account.fixture()
        stateService.activeAccount = active
        vaultTimeoutService.vaultTimeout[active.profile.userId] = .onAppRestart
        configService.featureFlagsBool[.enableUserSessionKeySharing] = true
        vaultTimeoutService.isClientLocked[active.profile.userId] = false
        keychainService.getUserAuthKeyValueReturnValue = "true"
        clientService.mockCrypto.getUserEncryptionKeyThrowableError = BitwardenTestError.example

        try await subject.setVaultTimeout(value: .fifteenMinutes)

        XCTAssertEqual(errorReporter.errors as? [BitwardenTestError], [.example])
        XCTAssertEqual(vaultTimeoutService.vaultTimeout[active.profile.userId], .fifteenMinutes)
    }

    // MARK: unlockVault — userSessionKey feature flag gate

    /// `unlockVaultWithPassword` does not write `.userSessionKey` when `enableUserSessionKeySharing`
    /// is OFF, even when the vault timeout permits it.
    func test_unlockVault_userSessionKey_featureFlagOff_doesNotWrite() async throws {
        let account = Account.fixture(profile: .fixture(
            userDecryptionOptions: UserDecryptionOptions(
                hasMasterPassword: true,
                masterPasswordUnlock: .fixture(),
                keyConnectorOption: nil,
                trustedDeviceOption: nil,
            ),
        ))
        stateService.activeAccount = account
        stateService.accountCryptographicStates = [
            account.profile.userId: .fixtureV2(),
        ]
        vaultTimeoutService.vaultTimeout[account.profile.userId] = .fifteenMinutes
        configService.featureFlagsBool[.enableUserSessionKeySharing] = false

        await assertAsyncDoesNotThrow {
            try await subject.unlockVaultWithPassword(password: "password")
        }

        XCTAssertFalse(keychainService.setUserAuthKeyCalled)
    }

    /// `unlockVaultWithPassword` writes `.userSessionKey` when `enableUserSessionKeySharing` is ON,
    /// the user has opted in, and the vault timeout permits it.
    func test_unlockVault_userSessionKey_featureFlagOn_timeoutAllows_writes() async throws {
        let account = Account.fixture(profile: .fixture(
            userDecryptionOptions: UserDecryptionOptions(
                hasMasterPassword: true,
                masterPasswordUnlock: .fixture(),
                keyConnectorOption: nil,
                trustedDeviceOption: nil,
            ),
        ))
        stateService.activeAccount = account
        stateService.accountCryptographicStates = [
            account.profile.userId: .fixtureV2(),
        ]
        vaultTimeoutService.vaultTimeout[account.profile.userId] = .fifteenMinutes
        configService.featureFlagsBool[.enableUserSessionKeySharing] = true
        keychainService.getUserAuthKeyValueReturnValue = "true"
        clientService.mockCrypto.getUserEncryptionKeyReturnValue = "SESSION_KEY"

        await assertAsyncDoesNotThrow {
            try await subject.unlockVaultWithPassword(password: "password")
        }

        XCTAssertTrue(keychainService.setUserAuthKeyCalled)
        XCTAssertEqual(
            keychainService.setUserAuthKeyReceivedArguments?.item,
            .userSessionKey(userId: account.profile.userId),
        )
        XCTAssertEqual(keychainService.setUserAuthKeyReceivedArguments?.value, "SESSION_KEY")
    }

    /// `unlockVaultWithPassword` does not write `.userSessionKey` when `enableUserSessionKeySharing`
    /// and the vault timeout both allow it, but the user has not opted in to session key sharing.
    func test_unlockVault_doesNotStoreSessionKey_whenPreferenceDisabled_evenIfFlagAndTimeoutAllow() async throws {
        let account = Account.fixture(profile: .fixture(
            userDecryptionOptions: UserDecryptionOptions(
                hasMasterPassword: true,
                masterPasswordUnlock: .fixture(),
                keyConnectorOption: nil,
                trustedDeviceOption: nil,
            ),
        ))
        stateService.activeAccount = account
        stateService.accountCryptographicStates = [
            account.profile.userId: .fixtureV2(),
        ]
        vaultTimeoutService.vaultTimeout[account.profile.userId] = .fifteenMinutes
        configService.featureFlagsBool[.enableUserSessionKeySharing] = true
        keychainService.getUserAuthKeyValueReturnValue = "false"
        clientService.mockCrypto.getUserEncryptionKeyReturnValue = "SESSION_KEY"

        await assertAsyncDoesNotThrow {
            try await subject.unlockVaultWithPassword(password: "password")
        }

        XCTAssertFalse(keychainService.setUserAuthKeyCalled)
    }

    /// `unlockVaultWithPassword` does not write `.userSessionKey` when `enableUserSessionKeySharing`
    /// is ON but the vault timeout does not permit sharing (`.never`).
    func test_unlockVault_userSessionKey_featureFlagOn_timeoutDenies_doesNotWrite() async throws {
        let account = Account.fixture(profile: .fixture(
            userDecryptionOptions: UserDecryptionOptions(
                hasMasterPassword: true,
                masterPasswordUnlock: .fixture(),
                keyConnectorOption: nil,
                trustedDeviceOption: nil,
            ),
        ))
        stateService.activeAccount = account
        stateService.accountCryptographicStates = [
            account.profile.userId: .fixtureV2(),
        ]
        vaultTimeoutService.vaultTimeout[account.profile.userId] = .never
        configService.featureFlagsBool[.enableUserSessionKeySharing] = true

        await assertAsyncDoesNotThrow {
            try await subject.unlockVaultWithPassword(password: "password")
        }

        XCTAssertFalse(keychainService.setUserAuthKeyCalled)
    }

    // MARK: isUserSessionKeySharingEnabled / setUserSessionKeySharingEnabled

    /// `isUserSessionKeySharingEnabled(userId:)` returns `true` when the stored preference is `"true"`.
    func test_isUserSessionKeySharingEnabled_true() async throws {
        let account = Account.fixture()
        stateService.activeAccount = account
        keychainService.getUserAuthKeyValueReturnValue = "true"

        let result = try await subject.isUserSessionKeySharingEnabled()

        XCTAssertTrue(result)
        XCTAssertEqual(
            keychainService.getUserAuthKeyValueReceivedItem,
            .userSessionKeySharingEnabled(userId: account.profile.userId),
        )
    }

    /// `isUserSessionKeySharingEnabled(userId:)` returns `false` when the stored preference is `"false"`.
    func test_isUserSessionKeySharingEnabled_false() async throws {
        stateService.activeAccount = .fixture()
        keychainService.getUserAuthKeyValueReturnValue = "false"

        let result = try await subject.isUserSessionKeySharingEnabled()

        XCTAssertFalse(result)
    }

    /// `isUserSessionKeySharingEnabled(userId:)` defaults to `false` when no preference has been stored.
    func test_isUserSessionKeySharingEnabled_defaultsFalseWhenNotFound() async throws {
        let account = Account.fixture()
        stateService.activeAccount = account
        keychainService.getUserAuthKeyValueThrowableError = KeychainServiceError.keyNotFound(
            BitwardenKeychainItem.userSessionKeySharingEnabled(userId: account.profile.userId),
        )

        let result = try await subject.isUserSessionKeySharingEnabled()

        XCTAssertFalse(result)
    }

    /// `setUserSessionKeySharingEnabled(_:userId:)` persists the preference and captures the
    /// session key when the feature flag and timeout both allow it.
    func test_setUserSessionKeySharingEnabled_true_capturesSessionKey_whenAllowed() async throws {
        let account = Account.fixture()
        stateService.activeAccount = account
        vaultTimeoutService.vaultTimeout[account.profile.userId] = .fifteenMinutes
        configService.featureFlagsBool[.enableUserSessionKeySharing] = true
        clientService.mockCrypto.getUserEncryptionKeyReturnValue = "SESSION_KEY"

        var setInvocations: [(item: BitwardenKeychainItem, value: String)] = []
        keychainService.setUserAuthKeyClosure = { item, value in
            setInvocations.append((item: item, value: value))
        }

        try await subject.setUserSessionKeySharingEnabled(true)

        XCTAssertEqual(setInvocations.map(\.item), [
            .userSessionKey(userId: account.profile.userId),
            .userSessionKeySharingEnabled(userId: account.profile.userId),
        ])
        XCTAssertEqual(setInvocations.map(\.value), ["SESSION_KEY", "true"])
    }

    /// `setUserSessionKeySharingEnabled(_:userId:)` persists the preference but does not capture
    /// the session key when the server feature flag is off.
    func test_setUserSessionKeySharingEnabled_true_doesNotCaptureSessionKey_whenFeatureFlagOff() async throws {
        let account = Account.fixture()
        stateService.activeAccount = account
        vaultTimeoutService.vaultTimeout[account.profile.userId] = .fifteenMinutes
        configService.featureFlagsBool[.enableUserSessionKeySharing] = false

        var setInvocations: [(item: BitwardenKeychainItem, value: String)] = []
        keychainService.setUserAuthKeyClosure = { item, value in
            setInvocations.append((item: item, value: value))
        }

        try await subject.setUserSessionKeySharingEnabled(true)

        XCTAssertEqual(setInvocations.map(\.item), [.userSessionKeySharingEnabled(userId: account.profile.userId)])
    }

    /// `setUserSessionKeySharingEnabled(_:userId:)` persists the preference but does not capture
    /// the session key when the current vault timeout disallows sharing.
    func test_setUserSessionKeySharingEnabled_true_doesNotCaptureSessionKey_whenTimeoutDisallows() async throws {
        let account = Account.fixture()
        stateService.activeAccount = account
        vaultTimeoutService.vaultTimeout[account.profile.userId] = .never
        configService.featureFlagsBool[.enableUserSessionKeySharing] = true

        var setInvocations: [(item: BitwardenKeychainItem, value: String)] = []
        keychainService.setUserAuthKeyClosure = { item, value in
            setInvocations.append((item: item, value: value))
        }

        try await subject.setUserSessionKeySharingEnabled(true)

        XCTAssertEqual(setInvocations.map(\.item), [.userSessionKeySharingEnabled(userId: account.profile.userId)])
    }

    /// `setUserSessionKeySharingEnabled(_:userId:)` does not persist the opt-in preference when
    /// capturing the session key fails, so a failed enable attempt never leaves the preference
    /// recorded as enabled.
    func test_setUserSessionKeySharingEnabled_true_doesNotPersistPreference_whenCaptureThrows() async throws {
        let account = Account.fixture()
        stateService.activeAccount = account
        vaultTimeoutService.vaultTimeout[account.profile.userId] = .fifteenMinutes
        configService.featureFlagsBool[.enableUserSessionKeySharing] = true
        clientService.mockCrypto.getUserEncryptionKeyThrowableError = BitwardenTestError.example

        await assertAsyncThrows(error: BitwardenTestError.example) {
            try await subject.setUserSessionKeySharingEnabled(true)
        }

        XCTAssertFalse(keychainService.setUserAuthKeyCalled)
    }

    /// `setUserSessionKeySharingEnabled(_:userId:)` persists the preference and purges the
    /// active user's `.userSessionKey` when disabled.
    func test_setUserSessionKeySharingEnabled_false_purgesUserSessionKey() async throws {
        let account = Account.fixture()
        stateService.activeAccount = account

        try await subject.setUserSessionKeySharingEnabled(false)

        XCTAssertEqual(
            keychainService.setUserAuthKeyReceivedArguments?.item,
            .userSessionKeySharingEnabled(userId: account.profile.userId),
        )
        XCTAssertEqual(keychainService.setUserAuthKeyReceivedArguments?.value, "false")
        XCTAssertTrue(keychainService.deleteUserAuthKeyCalled)
        XCTAssertEqual(
            keychainService.deleteUserAuthKeyReceivedItem,
            .userSessionKey(userId: account.profile.userId),
        )
    }

    /// `setUserSessionKeySharingEnabled(_:userId:)` doesn't persist the opt-out preference when
    /// deleting the `.userSessionKey` fails, so the preference never reads off while the shared
    /// key is still stored.
    func test_setUserSessionKeySharingEnabled_false_doesNotPersistPreference_whenDeleteThrows() async throws {
        stateService.activeAccount = Account.fixture()
        keychainService.deleteUserAuthKeyThrowableError = BitwardenTestError.example

        await assertAsyncThrows(error: BitwardenTestError.example) {
            try await subject.setUserSessionKeySharingEnabled(false)
        }

        XCTAssertFalse(keychainService.setUserAuthKeyCalled)
    }

    /// `unlockVaultWithSessionKey()` unlocks the vault using the `.userSessionKey` Keychain item
    /// but does not write the key back to the Keychain. Re-writing an unchanged value would
    /// trigger a redundant Face ID/Touch ID prompt, since `.userSessionKey` requires user presence
    /// for both reads and writes.
    func test_unlockVaultWithSessionKey_doesNotRecaptureSessionKey() async throws {
        let account = Account.fixture()
        stateService.activeAccount = account
        stateService.accountCryptographicStates = [
            account.profile.userId: .v1(privateKey: "secret"),
        ]
        keychainService.getUserAuthKeyValueReturnValue = "session-key"
        configService.featureFlagsBool[.enableUserSessionKeySharing] = true
        vaultTimeoutService.vaultTimeout[account.profile.userId] = .fifteenMinutes

        let result = try await subject.unlockVaultWithSessionKey()

        XCTAssertTrue(result)
        XCTAssertFalse(keychainService.setUserAuthKeyCalled)
    }

    /// `unlockVaultWithSessionKey()` deletes the `.userSessionKey` Keychain item and rethrows if
    /// unlocking with the retrieved key fails.
    func test_unlockVaultWithSessionKey_unlockFails_deletesKey() async throws {
        let account = Account.fixture()
        stateService.activeAccount = account
        keychainService.getUserAuthKeyValueReturnValue = "session-key"
        configService.featureFlagsBool[.enableUserSessionKeySharing] = true
        vaultTimeoutService.vaultTimeout[account.profile.userId] = .fifteenMinutes

        await assertAsyncThrows(error: StateServiceError.noActiveAccount) {
            _ = try await subject.unlockVaultWithSessionKey()
        }

        XCTAssertTrue(keychainService.deleteUserAuthKeyCalled)
        XCTAssertEqual(
            keychainService.deleteUserAuthKeyReceivedItem,
            .userSessionKey(userId: account.profile.userId),
        )
    }

    /// `unlockVaultWithSessionKey()` returns `false` when there's no `.userSessionKey` stored for
    /// the active user.
    func test_unlockVaultWithSessionKey_noKeyStored_returnsFalse() async throws {
        let account = Account.fixture()
        stateService.activeAccount = account
        keychainService.getUserAuthKeyValueThrowableError = KeychainServiceError.keyNotFound(
            BitwardenKeychainItem.userSessionKey(userId: account.profile.userId),
        )

        let result = try await subject.unlockVaultWithSessionKey()

        XCTAssertFalse(result)
    }

    /// `unlockVaultWithNeverlockKey` attempts to unlock the vault using an auth key from the keychain.
    func test_unlockVaultWithNeverlockKey_error() async throws {
        let active = Account.fixture()
        keychainService.getUserAuthKeyValueReturnValue = "pasta"
        stateService.accountCryptographicStates = [
            active.profile.userId: .v1(privateKey: "secret"),
        ]
        clientService.mockCrypto.getUserEncryptionKeyReturnValue = "sauce"
        await assertAsyncThrows(error: StateServiceError.noActiveAccount) {
            try await subject.unlockVaultWithNeverlockKey()
        }
    }

    /// `unlockVaultWithNeverlockKey` attempts to unlock the vault using an auth key from the keychain.
    func test_unlockVaultWithNeverlockKey_success() async throws {
        let active = Account.fixture()
        stateService.activeAccount = active
        keychainService.getUserAuthKeyValueReturnValue = "pasta"
        stateService.accountCryptographicStates = [
            active.profile.userId: .v1(privateKey: "secret"),
        ]
        clientService.mockCrypto.getUserEncryptionKeyReturnValue = "sauce"
        await assertAsyncDoesNotThrow {
            try await subject.unlockVaultWithNeverlockKey()
        }
        XCTAssertFalse(vaultTimeoutService.unlockVaultHadUserInteraction)
        XCTAssertEqual(stateService.manuallyLockedAccounts["1"], false)
    }

    /// `test_unlockVaultWithDeviceKey` attempts to unlock the vault using the device key from the keychain.
    func test_unlockVaultWithDeviceKey_success() async throws {
        let active = Account.fixtureWithTDE()
        stateService.activeAccount = active
        keychainService.getDeviceKeyReturnValue = "pasta"
        stateService.accountCryptographicStates = [
            active.profile.userId: .v1(privateKey: "secret"),
        ]
        clientService.mockCrypto.getUserEncryptionKeyReturnValue = "sauce"
        await assertAsyncDoesNotThrow {
            try await subject.unlockVaultWithDeviceKey()
        }
        XCTAssertTrue(vaultTimeoutService.unlockVaultHadUserInteraction)
        XCTAssertEqual(stateService.manuallyLockedAccounts["1"], false)
    }

    /// `test_unlockVaultWithDeviceKey` attempts to unlock the vault using the device key from the keychain.
    func test_unlockVaultWithDeviceKey_error() async throws {
        let active = Account.fixture()
        stateService.activeAccount = active
        keychainService.getDeviceKeyReturnValue = "pasta"
        stateService.accountCryptographicStates = [
            active.profile.userId: .v1(privateKey: "secret"),
        ]
        clientService.mockCrypto.getUserEncryptionKeyReturnValue = "sauce"
        await assertAsyncThrows(error: AuthError.missingUserDecryptionOptions) {
            try await subject.unlockVaultWithDeviceKey()
        }
    }

    /// `unlockVaultWithSessionKey()` unlocks the vault using the session key from the keychain,
    /// returns `true`, and does not treat the unlock as user interaction.
    func test_unlockVaultWithSessionKey_success() async throws {
        configService.featureFlagsBool[.enableUserSessionKeySharing] = true
        let active = Account.fixture()
        stateService.activeAccount = active
        stateService.accountCryptographicStates[active.profile.userId] = .fixtureV2()
        keychainService.getUserAuthKeyValueReturnValue = "SESSION_KEY"
        clientService.mockCrypto.getUserEncryptionKeyReturnValue = "USER_ENCRYPTION_KEY"

        let result = try await subject.unlockVaultWithSessionKey()

        XCTAssertTrue(result)
        XCTAssertEqual(
            keychainService.getUserAuthKeyValueReceivedItem,
            .userSessionKey(userId: active.profile.userId),
        )
        XCTAssertEqual(
            clientService.mockCrypto.initializeUserCryptoReceivedReq?.method,
            .decryptedKey(decryptedUserKey: "SESSION_KEY"),
        )
        XCTAssertFalse(vaultTimeoutService.unlockVaultHadUserInteraction)
    }

    /// `unlockVaultWithSessionKey()` doesn't re-write the `.userSessionKey` item after unlocking,
    /// since it already holds the same key.
    func test_unlockVaultWithSessionKey_doesNotStoreSessionKey() async throws {
        configService.featureFlagsBool[.enableUserSessionKeySharing] = true
        let active = Account.fixture()
        stateService.activeAccount = active
        stateService.accountCryptographicStates[active.profile.userId] = .fixtureV2()
        vaultTimeoutService.vaultTimeout[active.profile.userId] = .fifteenMinutes
        keychainService.getUserAuthKeyValueReturnValue = "SESSION_KEY"
        clientService.mockCrypto.getUserEncryptionKeyReturnValue = "SESSION_KEY"

        let result = try await subject.unlockVaultWithSessionKey()

        XCTAssertTrue(result)
        XCTAssertFalse(keychainService.setUserAuthKeyCalled)
    }

    /// `unlockVaultWithSessionKey()` returns `false` without throwing when the keychain reports
    /// the OS status for an item that isn't found.
    func test_unlockVaultWithSessionKey_osStatusItemNotFound_returnsFalse() async throws {
        configService.featureFlagsBool[.enableUserSessionKeySharing] = true
        stateService.activeAccount = .fixture()
        keychainService.getUserAuthKeyValueThrowableError = KeychainServiceError.osStatusError(errSecItemNotFound)

        let result = try await subject.unlockVaultWithSessionKey()

        XCTAssertFalse(result)
        XCTAssertFalse(keychainService.deleteUserAuthKeyCalled)
    }

    /// `unlockVaultWithSessionKey()` returns `false` without throwing when the keychain doesn't
    /// have a session key stored.
    func test_unlockVaultWithSessionKey_keyNotFound_returnsFalse() async throws {
        configService.featureFlagsBool[.enableUserSessionKeySharing] = true
        let active = Account.fixture()
        stateService.activeAccount = active
        keychainService.getUserAuthKeyValueThrowableError = KeychainServiceError.keyNotFound(
            BitwardenKeychainItem.userSessionKey(userId: active.profile.userId),
        )

        let result = try await subject.unlockVaultWithSessionKey()

        XCTAssertFalse(result)
        XCTAssertFalse(keychainService.deleteUserAuthKeyCalled)
    }

    /// `unlockVaultWithSessionKey()` deletes the session key from the keychain and rethrows the
    /// error when unlocking the vault fails.
    func test_unlockVaultWithSessionKey_unlockVaultError_deletesKeyAndRethrows() async throws {
        configService.featureFlagsBool[.enableUserSessionKeySharing] = true
        let active = Account.fixture()
        stateService.activeAccount = active
        stateService.accountCryptographicStates[active.profile.userId] = .fixtureV2()
        keychainService.getUserAuthKeyValueReturnValue = "SESSION_KEY"
        clientService.mockCrypto.initializeUserCryptoThrowableError = BitwardenTestError.example

        await assertAsyncThrows(error: BitwardenTestError.example) {
            _ = try await subject.unlockVaultWithSessionKey()
        }

        XCTAssertTrue(keychainService.deleteUserAuthKeyCalled)
        XCTAssertEqual(
            keychainService.deleteUserAuthKeyReceivedItem,
            .userSessionKey(userId: active.profile.userId),
        )
    }

    /// `unlockVaultWithSessionKey()` returns `false` without reading the keychain when
    /// `enableUserSessionKeySharing` is OFF.
    func test_unlockVaultWithSessionKey_featureFlagDisabled_returnsFalse() async throws {
        configService.featureFlagsBool[.enableUserSessionKeySharing] = false
        stateService.activeAccount = .fixture()
        keychainService.getUserAuthKeyValueReturnValue = "SESSION_KEY"

        let result = try await subject.unlockVaultWithSessionKey()

        XCTAssertFalse(result)
        XCTAssertFalse(keychainService.getUserAuthKeyValueCalled)
    }

    /// `unlockVaultWithSessionKey()` returns `false`, doesn't unlock the vault and deletes the
    /// session key when the account's session timeout has already elapsed.
    func test_unlockVaultWithSessionKey_sessionTimedOut_deletesKeyAndReturnsFalse() async throws {
        configService.featureFlagsBool[.enableUserSessionKeySharing] = true
        let active = Account.fixture()
        stateService.activeAccount = active
        stateService.accountCryptographicStates[active.profile.userId] = .fixtureV2()
        vaultTimeoutService.vaultTimeout[active.profile.userId] = .fifteenMinutes
        vaultTimeoutService.shouldSessionTimeout[active.profile.userId] = true
        keychainService.getUserAuthKeyValueReturnValue = "SESSION_KEY"
        clientService.mockCrypto.getUserEncryptionKeyReturnValue = "USER_ENCRYPTION_KEY"

        let result = try await subject.unlockVaultWithSessionKey()

        XCTAssertFalse(result)
        XCTAssertNil(clientService.mockCrypto.initializeUserCryptoReceivedReq)
        XCTAssertEqual(
            keychainService.deleteUserAuthKeyReceivedItem,
            .userSessionKey(userId: active.profile.userId),
        )
    }

    /// `unlockVaultWithSessionKey()` returns `false`, doesn't unlock the vault and deletes the
    /// session key when the account's timeout value no longer allows session key sharing
    /// (e.g. lowered by a policy).
    func test_unlockVaultWithSessionKey_timeoutDisallowsSharing_deletesKeyAndReturnsFalse() async throws {
        configService.featureFlagsBool[.enableUserSessionKeySharing] = true
        let active = Account.fixture()
        stateService.activeAccount = active
        stateService.accountCryptographicStates[active.profile.userId] = .fixtureV2()
        vaultTimeoutService.vaultTimeout[active.profile.userId] = .immediately
        keychainService.getUserAuthKeyValueReturnValue = "SESSION_KEY"
        clientService.mockCrypto.getUserEncryptionKeyReturnValue = "USER_ENCRYPTION_KEY"

        let result = try await subject.unlockVaultWithSessionKey()

        XCTAssertFalse(result)
        XCTAssertNil(clientService.mockCrypto.initializeUserCryptoReceivedReq)
        XCTAssertEqual(
            keychainService.deleteUserAuthKeyReceivedItem,
            .userSessionKey(userId: active.profile.userId),
        )
    }

    /// `lockAllVaults(isManuallyLocking:)` locks all available vaults.
    func test_lockAllVaults() async throws {
        stateService.accounts = [
            .fixture(profile: .fixture(userId: "1")),
            .fixture(profile: .fixture(userId: "2")),
            .fixture(profile: .fixture(userId: "3")),
        ]

        try await subject.lockAllVaults(isManuallyLocking: false)

        XCTAssertTrue(vaultTimeoutService.isLocked(userId: "1"))
        XCTAssertTrue(vaultTimeoutService.isLocked(userId: "2"))
        XCTAssertTrue(vaultTimeoutService.isLocked(userId: "3"))
        XCTAssertTrue(stateService.manuallyLockedAccounts.isEmpty)
    }

    /// `lockAllVaults(isManuallyLocking:)` manually locks all available vaults.
    func test_lockAllVaults_manuallyLocking() async throws {
        stateService.accounts = [
            .fixture(profile: .fixture(userId: "1")),
            .fixture(profile: .fixture(userId: "2")),
            .fixture(profile: .fixture(userId: "3")),
        ]

        try await subject.lockAllVaults(isManuallyLocking: true)

        XCTAssertTrue(vaultTimeoutService.isLocked(userId: "1"))
        XCTAssertTrue(vaultTimeoutService.isLocked(userId: "2"))
        XCTAssertTrue(vaultTimeoutService.isLocked(userId: "3"))
        XCTAssertEqual(stateService.manuallyLockedAccounts["1"], true)
        XCTAssertEqual(stateService.manuallyLockedAccounts["2"], true)
        XCTAssertEqual(stateService.manuallyLockedAccounts["3"], true)
    }

    /// `lockAllVaults(isManuallyLocking:)` does nothing when there are no accounts.
    func test_lockAllVaults_noAccounts() async throws {
        stateService.accounts = []

        try await subject.lockAllVaults(isManuallyLocking: false)

        XCTAssertTrue(vaultTimeoutService.isClientLocked.isEmpty)
        XCTAssertTrue(stateService.manuallyLockedAccounts.isEmpty)
        XCTAssertTrue(stateService.pendingAppIntentActions.isEmptyOrNil)
    }

    /// `lockAllVaults(isManuallyLocking:)` throws when accounts has no value.
    func test_lockAllVaults_throwsNilAccounts() async throws {
        stateService.accounts = nil

        await assertAsyncThrows(error: StateServiceError.noAccounts) {
            try await subject.lockAllVaults(isManuallyLocking: false)
        }
    }

    /// `lockAllVaults(isManuallyLocking:)` locks all accounts but logs error because it throws at the moment
    /// of updating that the account has been manually locked.
    func test_lockAllVaults_succeedsButLogsErrorWhenUpdatingManuallyLockAccount() async throws {
        stateService.accounts = [
            .fixture(profile: .fixture(userId: "1")),
            .fixture(profile: .fixture(userId: "2")),
            .fixture(profile: .fixture(userId: "3")),
        ]
        stateService.setManuallyLockedAccountError = BitwardenTestError.example

        try await subject.lockAllVaults(isManuallyLocking: true)

        XCTAssertTrue(vaultTimeoutService.isLocked(userId: "1"))
        XCTAssertTrue(vaultTimeoutService.isLocked(userId: "2"))
        XCTAssertTrue(vaultTimeoutService.isLocked(userId: "3"))
        XCTAssertTrue(stateService.manuallyLockedAccounts.isEmpty)
        XCTAssertEqual(errorReporter.errors as? [BitwardenTestError], [.example, .example, .example])
    }

    /// `lockVault(userId:)` manually locks the vault for the specified user id.
    func test_lockVault_manuallyLocking() async {
        await subject.lockVault(userId: "10", isManuallyLocking: true)
        XCTAssertTrue(vaultTimeoutService.isLocked(userId: "10"))
        XCTAssertEqual(stateService.manuallyLockedAccounts["10"], true)
    }

    /// `lockVault(userId:)` logs error when manually locks the vault for the specified user id.
    func test_lockVault_throwsManuallyLocking() async {
        stateService.activeAccount = nil
        await subject.lockVault(userId: nil, isManuallyLocking: true)
        XCTAssertTrue(stateService.manuallyLockedAccounts.isEmpty)
        XCTAssertEqual(errorReporter.errors.last as? StateServiceError, .noActiveAccount)
    }

    /// `lockVault(userId:)` locks the vault for the specified user id but doesn't update the pending actions
    /// when context is not `.appIntent`.
    func test_lockVault_appContextNotAppIntent() async throws {
        appContextHelper.appContext = .mainApp
        await subject.lockVault(userId: "10")
        XCTAssertTrue(vaultTimeoutService.isLocked(userId: "10"))
        XCTAssertTrue(stateService.pendingAppIntentActions.isEmptyOrNil)
    }

    /// `passwordStrength(email:password)` returns the calculated password strength.
    func test_passwordStrength() async throws {
        clientService.mockAuth.passwordStrengthReturnValue = 0
        let weakPasswordStrength = try await subject.passwordStrength(
            email: "user@bitwarden.com",
            password: "password",
            isPreAuth: false,
        )
        XCTAssertEqual(weakPasswordStrength, 0)
        XCTAssertEqual(clientService.mockAuth.passwordStrengthReceivedArguments?.email, "user@bitwarden.com")
        XCTAssertEqual(clientService.mockAuth.passwordStrengthReceivedArguments?.password, "password")
        XCTAssertFalse(clientService.mockAuthIsPreAuth)

        clientService.mockAuth.passwordStrengthReturnValue = 4
        let strongPasswordStrength = try await subject.passwordStrength(
            email: "user@bitwarden.com",
            password: "ghu65zQ0*TjP@ij74g*&FykWss#Kgv8L8j8XmC03",
            isPreAuth: true,
        )
        XCTAssertEqual(strongPasswordStrength, 4)
        XCTAssertEqual(clientService.mockAuth.passwordStrengthReceivedArguments?.email, "user@bitwarden.com")
        XCTAssertEqual(
            clientService.mockAuth.passwordStrengthReceivedArguments?.password,
            "ghu65zQ0*TjP@ij74g*&FykWss#Kgv8L8j8XmC03",
        )

        XCTAssertTrue(clientService.mockAuthIsPreAuth)
        XCTAssertNil(clientService.mockAuthUserId)
    }

    /// `sessionTimeoutAction()` uses the VaultTimeoutService.
    func test_sessionTimeoutAction() async throws {
        stateService.activeAccount = .fixture(profile: .fixture(userId: "1"))
        stateService.accounts = [.fixture(profile: .fixture(userId: "2"))]
        vaultTimeoutService.sessionTimeoutAction["1"] = .lock
        vaultTimeoutService.sessionTimeoutAction["2"] = .logout

        var timeoutAction = try await subject.sessionTimeoutAction()
        XCTAssertEqual(timeoutAction, .lock)

        timeoutAction = try await subject.sessionTimeoutAction(userId: "2")
        XCTAssertEqual(timeoutAction, .logout)
    }

    /// `sessionTimeoutAction()` throws errors.
    func test_sessionTimeoutAction_error() async throws {
        vaultTimeoutService.sessionTimeoutActionError = BitwardenTestError.example

        await assertAsyncThrows(error: BitwardenTestError.example) {
            _ = try await subject.sessionTimeoutAction(userId: "1")
        }
    }

    /// `setActiveAccount(userId: )` loads the environment URLs for the active account.
    func test_setActiveAccount_loadsEnvironmentURLs() async throws {
        let urls = EnvironmentURLData(base: .example)
        let account = Account.fixture(settings: .fixture(environmentURLs: urls))
        stateService.accounts = [account]
        _ = try await subject.setActiveAccount(userId: account.profile.userId)
        XCTAssertTrue(environmentService.loadURLsForActiveAccountCalled)
    }

    /// `setActiveAccount(userId: )` succeeds when there is a match.
    func test_setActiveAccount_match_active() async throws {
        stateService.accounts = [
            anneAccount,
        ]
        stateService.activeAccount = anneAccount
        _ = try await subject.setActiveAccount(userId: anneAccount.profile.userId)
        XCTAssertEqual(stateService.activeAccount, anneAccount)
    }

    /// `setActiveAccount(userId: )` succeeds when there is a match.
    func test_setActiveAccount_match_inactive() async throws {
        stateService.accounts = [
            anneAccount,
            beeAccount,
        ]
        stateService.activeAccount = anneAccount
        _ = try await subject.setActiveAccount(userId: beeAccount.profile.userId)
        XCTAssertEqual(stateService.activeAccount, beeAccount)
    }

    /// `setActiveAccount(userId: )` returns an error when there is no match.
    func test_setActiveAccount_noMatch_incorrectId() async throws {
        stateService.accounts = [
            anneAccount,
        ]
        stateService.activeAccount = anneAccount
        await assertAsyncThrows(error: StateServiceError.noAccounts) {
            _ = try await subject.setActiveAccount(userId: "1234")
        }
    }

    /// `setActiveAccount(userId: )` returns an error when there is no match.
    func test_setActiveAccount_noMatch_noAccounts() async throws {
        stateService.accounts = []
        stateService.activeAccount = nil
        await assertAsyncThrows(error: StateServiceError.noAccounts) {
            _ = try await subject.setActiveAccount(userId: anneAccount.profile.userId)
        }
    }

    /// `setPins(_:requirePasswordAfterRestart:)` sets the user's legacy pins when the
    /// `sdkManagedPinUnlock` feature flag is disabled.
    func test_setPins() async throws {
        let account = Account.fixture()
        stateService.activeAccount = account
        clientService.mockCrypto.enrollPinReturnValue = EnrollPinResponse(
            pinProtectedUserKeyEnvelope: "pinProtectedUserKeyEnvelope",
            userKeyEncryptedPin: "userKeyEncryptedPin",
        )

        try await subject.setPins("123", requirePasswordAfterRestart: true)

        let userId = account.profile.userId
        XCTAssertEqual(stateService.accountVolatileData[
            userId,
            default: AccountVolatileData(),
        ].pinProtectedUserKey, "pinProtectedUserKeyEnvelope")
        XCTAssertEqual(stateService.encryptedPinByUserId[userId], "userKeyEncryptedPin")
        XCTAssertEqual(stateService.pinProtectedUserKeyEnvelopeValue[userId], "pinProtectedUserKeyEnvelope")
        XCTAssertNil(stateService.pinProtectedUserKeyValue[userId])
        XCTAssertFalse(clientService.mockUserCryptoManagement.mockPinSettings.setPinCalled)
    }

    /// `setPins(_:requirePasswordAfterRestart:)` throws an error if one occurs.
    func test_setPins_error() async throws {
        clientService.mockCrypto.enrollPinThrowableError = BitwardenTestError.example

        await assertAsyncThrows(error: BitwardenTestError.example) {
            try await subject.setPins("123", requirePasswordAfterRestart: true)
        }
    }

    /// `setPins(_:requirePasswordAfterRestart:)` sets the SDK-managed PIN with a
    /// `.afterFirstUnlock` lock type when the `sdkManagedPinUnlock` feature flag is enabled and
    /// master password is required after restart, without touching legacy PIN state.
    func test_setPins_sdkManagedPinUnlock() async throws {
        configService.featureFlagsBool[.sdkManagedPinUnlock] = true
        let account = Account.fixture()
        stateService.activeAccount = account

        try await subject.setPins("123", requirePasswordAfterRestart: true)

        let setPinArguments = clientService.mockUserCryptoManagement.mockPinSettings.setPinReceivedArguments
        XCTAssertEqual(setPinArguments?.pin, "123")
        XCTAssertEqual(setPinArguments?.lockType, .afterFirstUnlock)
        XCTAssertFalse(clientService.mockCrypto.enrollPinCalled)
        XCTAssertNil(stateService.pinProtectedUserKeyEnvelopeValue[account.profile.userId])
    }

    /// `setPins(_:requirePasswordAfterRestart:)` sets the SDK-managed PIN lock type to
    /// `.beforeFirstUnlock` when master password isn't required after restart.
    func test_setPins_sdkManagedPinUnlock_beforeFirstUnlock() async throws {
        configService.featureFlagsBool[.sdkManagedPinUnlock] = true
        stateService.activeAccount = .fixture()

        try await subject.setPins("123", requirePasswordAfterRestart: false)

        let setPinArguments = clientService.mockUserCryptoManagement.mockPinSettings.setPinReceivedArguments
        XCTAssertEqual(setPinArguments?.pin, "123")
        XCTAssertEqual(setPinArguments?.lockType, .beforeFirstUnlock)
    }

    /// `setPins(_:requirePasswordAfterRestart:)` throws an error from the SDK-managed PIN
    /// enrollment call when the `sdkManagedPinUnlock` feature flag is enabled.
    func test_setPins_sdkManagedPinUnlock_error() async throws {
        configService.featureFlagsBool[.sdkManagedPinUnlock] = true
        clientService.mockUserCryptoManagement.mockPinSettings.setPinThrowableError = BitwardenTestError.example

        await assertAsyncThrows(error: BitwardenTestError.example) {
            try await subject.setPins("123", requirePasswordAfterRestart: true)
        }
    }

    /// `.shouldPerformMasterPasswordReprompt(reprompt:)`  when reprompt password
    /// and master password hash exists.
    func test_shouldPerformMasterPasswordReprompt_true() async throws {
        stateService.activeAccount = .fixture(profile: .fixture(userId: "1"))
        stateService.userHasMasterPassword["1"] = true

        let result = try await subject.shouldPerformMasterPasswordReprompt(reprompt: .password)
        XCTAssertTrue(result)
    }

    /// `.shouldPerformMasterPasswordReprompt(reprompt:)`  when reprompt password
    /// and master password hash does not exist.
    func test_shouldPerformMasterPasswordReprompt_false_reprompt_password() async throws {
        stateService.activeAccount = .fixture(profile: .fixture(userId: "1"))
        stateService.userHasMasterPassword["1"] = false

        let result = try await subject.shouldPerformMasterPasswordReprompt(reprompt: .password)
        XCTAssertFalse(result)
    }

    /// `.shouldPerformMasterPasswordReprompt(reprompt:)`  when reprompt none
    func test_shouldPerformMasterPasswordReprompt_false_reprompt_none() async throws {
        stateService.activeAccount = .fixture()
        stateService.masterPasswordHashes["1"] = "MASTER_PASSWORD_HASH"

        let result = try await subject.shouldPerformMasterPasswordReprompt(reprompt: .none)
        XCTAssertFalse(result)
    }

    /// `unlockVaultWithPassword(password:)` unlocks the vault with the user's password.
    func test_unlockVault() async throws {
        clientService.mockCrypto.enrollPinWithEncryptedPinReturnValue = EnrollPinResponse(
            pinProtectedUserKeyEnvelope: "pinProtectedUserKeyEnvelope",
            userKeyEncryptedPin: "userKeyEncryptedPin",
        )
        stateService.activeAccount = .fixture(profile: .fixture(
            userDecryptionOptions: UserDecryptionOptions(
                hasMasterPassword: true,
                masterPasswordUnlock: .fixture(),
                keyConnectorOption: nil,
                trustedDeviceOption: nil,
            ),
        ))
        stateService.accountCryptographicStates = [
            "1": .fixtureV2(),
        ]
        stateService.encryptedPinByUserId["1"] = "ENCRYPTED_PIN"
        stateService.pinUnlockRequiresPasswordAfterRestartValue = true

        await assertAsyncDoesNotThrow {
            try await subject.unlockVaultWithPassword(password: "password")
        }

        XCTAssertEqual(
            clientService.mockCrypto.initializeUserCryptoReceivedReq,
            InitUserCryptoRequest(
                userId: "1",
                kdfParams: .pbkdf2(iterations: UInt32(Constants.pbkdf2Iterations)),
                email: "user@bitwarden.com",
                accountCryptographicState: .fixtureV2(),
                method: .masterPasswordUnlock(
                    password: "password",
                    masterPasswordUnlock: MasterPasswordUnlockData(
                        kdf: .pbkdf2(iterations: UInt32(Constants.pbkdf2Iterations)),
                        masterKeyWrappedUserKey: "MASTER_KEY_ENCRYPTED_USER_KEY",
                        salt: "SALT",
                    ),
                ),
                upgradeToken: nil,
            ),
        )
        XCTAssertFalse(vaultTimeoutService.isLocked(userId: "1"))
        XCTAssertTrue(organizationService.initializeOrganizationCryptoCalled)
        XCTAssertEqual(authService.hashPasswordPassword, "password")
        XCTAssertEqual(stateService.accountVolatileData["1"]?.pinProtectedUserKey, "pinProtectedUserKeyEnvelope")
        XCTAssertEqual(stateService.masterPasswordHashes["1"], "hashed")
        XCTAssertTrue(vaultTimeoutService.unlockVaultHadUserInteraction)
        XCTAssertEqual(stateService.manuallyLockedAccounts["1"], false)
    }

    /// `unlockVaultWithPassword(password:)` triggers a force sync when `masterPasswordUnlock` is nil.
    func test_unlockVaultWithPassword_syncTriggeredWhenMasterPasswordUnlockNil() async throws {
        stateService.activeAccount = .fixture(profile: .fixture(
            userDecryptionOptions: UserDecryptionOptions(
                hasMasterPassword: true,
                masterPasswordUnlock: nil,
                keyConnectorOption: nil,
                trustedDeviceOption: nil,
            ),
        ))

        await assertAsyncThrows(error: AuthError.missingMasterPasswordUnlockData) {
            try await subject.unlockVaultWithPassword(password: "password")
        }

        XCTAssertEqual(syncService.fetchSyncForceSync, true)
        XCTAssertEqual(syncService.fetchSyncIsPeriodic, false)
    }

    /// `unlockVaultWithPassword(password:)` recovers when sync populates `masterPasswordUnlock`.
    func test_unlockVaultWithPassword_recoversAfterSync() async throws {
        let accountWithoutUnlock = Account.fixture(profile: .fixture(
            userDecryptionOptions: UserDecryptionOptions(
                hasMasterPassword: true,
                masterPasswordUnlock: nil,
                keyConnectorOption: nil,
                trustedDeviceOption: nil,
            ),
        ))
        let accountWithUnlock = Account.fixture(profile: .fixture(
            userDecryptionOptions: UserDecryptionOptions(
                hasMasterPassword: true,
                masterPasswordUnlock: .fixture(),
                keyConnectorOption: nil,
                trustedDeviceOption: nil,
            ),
        ))
        stateService.activeAccount = accountWithoutUnlock
        stateService.accountCryptographicStates = [
            "1": .fixtureV2(),
        ]
        syncService.fetchSyncHandler = {
            self.stateService.activeAccount = accountWithUnlock
        }

        await assertAsyncDoesNotThrow {
            try await subject.unlockVaultWithPassword(password: "password")
        }

        XCTAssertEqual(syncService.fetchSyncForceSync, true)
    }

    /// `unlockVaultWithPassword(password:)` rethrows the sync error when sync fails,
    /// so the caller can surface it to the user.
    func test_unlockVaultWithPassword_syncError_rethrows() async throws {
        stateService.activeAccount = .fixture(profile: .fixture(
            userDecryptionOptions: UserDecryptionOptions(
                hasMasterPassword: true,
                masterPasswordUnlock: nil,
                keyConnectorOption: nil,
                trustedDeviceOption: nil,
            ),
        ))
        syncService.fetchSyncResult = .failure(BitwardenTestError.example)

        await assertAsyncThrows(error: BitwardenTestError.example) {
            try await subject.unlockVaultWithPassword(password: "password")
        }

        XCTAssertTrue(syncService.didFetchSync)
    }

    /// `unlockVaultWithBiometrics()` throws an error if the vault is unable to be unlocked.
    func test_unlockVaultWithBiometrics_error_cryptoFail() async {
        stateService.accountCryptographicStates = [
            "1": .v1(privateKey: "private"),
        ]
        stateService.activeAccount = .fixture()
        struct CryptoError: Error, Equatable {}
        clientService.mockCrypto.initializeUserCryptoThrowableError = CryptoError()
        await assertAsyncThrows(error: CryptoError()) {
            _ = try await subject.unlockVaultWithBiometrics()
        }
    }

    /// `unlockVaultWithBiometrics()` throws an error if the vault is unable to be unlocked.
    func test_unlockVaultWithBiometrics_error_noAccount() async {
        stateService.activeAccount = nil
        await assertAsyncThrows(error: StateServiceError.noActiveAccount) {
            _ = try await subject.unlockVaultWithBiometrics()
        }
    }

    /// `unlockVaultWithBiometrics()` throws an error if the vault is unable to be unlocked.
    func test_unlockVaultWithBiometrics_error_biometricsRepository_noKeys() async {
        stateService.activeAccount = .fixture()
        struct KeyError: Error, Equatable {}
        biometricsRepository.getUserAuthKeyThrowableError = KeyError()
        await assertAsyncThrows(error: KeyError()) {
            _ = try await subject.unlockVaultWithBiometrics()
        }
    }

    /// `unlockVaultWithBiometrics()` throws an error if the vault is unable to be unlocked.
    func test_unlockVaultWithBiometrics_error_stateService_noKey() async {
        stateService.activeAccount = .fixture()
        stateService.accountCryptographicStates = [:]
        biometricsRepository.getUserAuthKeyReturnValue = "UserKey"
        organizationService.initializeOrganizationCryptoError = nil
        await assertAsyncThrows(error: StateServiceError.noActiveAccount) {
            _ = try await subject.unlockVaultWithBiometrics()
        }
    }

    /// `unlockVaultWithBiometrics()` throws an error if the vault is unable to be unlocked.
    func test_unlockVaultWithBiometrics_error_orgCryptoFail() async {
        stateService.activeAccount = .fixture()
        stateService.accountCryptographicStates = [
            "1": .fixtureV2(),
        ]
        biometricsRepository.getUserAuthKeyReturnValue = "UserKey"
        struct OrgError: Error, Equatable {}
        organizationService.initializeOrganizationCryptoError = OrgError()
        await assertAsyncThrows(error: OrgError()) {
            _ = try await subject.unlockVaultWithBiometrics()
        }
    }

    /// `unlockVaultWithBiometrics()` throws no error if the user key is empty
    func test_unlockVaultWithBiometrics_emptyKey() async {
        stateService.accountCryptographicStates = [
            "1": .fixtureV2(),
        ]
        stateService.activeAccount = .fixture()
        biometricsRepository.getUserAuthKeyReturnValue = ""
        await assertAsyncDoesNotThrow {
            try await subject.unlockVaultWithBiometrics()
        }
    }

    /// `unlockVaultWithBiometrics()` throws no error if the vault is able to be unlocked.
    func test_unlockVaultWithBiometrics_success() async {
        clientService.mockCrypto.enrollPinWithEncryptedPinReturnValue = EnrollPinResponse(
            pinProtectedUserKeyEnvelope: "pinProtectedUserKeyEnvelope",
            userKeyEncryptedPin: "userKeyEncryptedPin",
        )
        stateService.accountCryptographicStates = [
            "1": .fixtureV2(),
        ]
        stateService.activeAccount = .fixture()
        stateService.encryptedPinByUserId["1"] = "ENCRYPTED_PIN"
        stateService.pinUnlockRequiresPasswordAfterRestartValue = true

        await assertAsyncDoesNotThrow {
            try await subject.unlockVaultWithBiometrics()
        }

        XCTAssertEqual(stateService.accountVolatileData["1"]?.pinProtectedUserKey, "pinProtectedUserKeyEnvelope")
        XCTAssertTrue(vaultTimeoutService.unlockVaultHadUserInteraction)
        XCTAssertEqual(stateService.manuallyLockedAccounts["1"], false)
    }

    /// `unlockVaultWithBiometrics` does not call restoreBiometricUnlockKey — the key was just
    /// retrieved to unlock, so writing it again would trigger a second Face ID prompt.
    func test_unlockVaultWithBiometrics_doesNotRestoreKeyWhenKeyAlreadyExists() async throws {
        stateService.activeAccount = .fixture()
        stateService.accountCryptographicStates = [
            "1": .fixtureV2(),
        ]
        biometricsRepository.getBiometricUnlockStatusReturnValue = .available(.faceID, enabled: true)
        biometricsRepository.hasBiometricUnlockKeyReturnValue = true

        try await subject.unlockVaultWithBiometrics()

        XCTAssertFalse(biometricsRepository.restoreBiometricUnlockKeyCalled)
        XCTAssertFalse(clientService.mockCrypto.getUserEncryptionKeyCalled)
    }

    /// `unlockVaultWithBiometrics()` clears the PIN if enrolling the PIN fails.
    func test_unlockVaultWithBiometrics_enrollPinWithEncryptedPinError() async throws {
        let account = Account.fixture()
        clientService.mockCrypto.enrollPinWithEncryptedPinThrowableError = BitwardenTestError.example
        stateService.activeAccount = account
        stateService.accountCryptographicStates = [
            "1": .fixtureV2(),
        ]
        stateService.encryptedPinByUserId[account.profile.userId] = "encryptedPin"
        stateService.pinProtectedUserKeyEnvelopeValue[account.profile.userId] = "pinProtectedUserKeyEnvelope"
        biometricsRepository.getUserAuthKeyReturnValue = "DECRYPTED_USER_KEY"

        try await subject.unlockVaultWithBiometrics()

        XCTAssertEqual(
            clientService.mockCrypto.initializeUserCryptoReceivedReq,
            InitUserCryptoRequest(
                userId: "1",
                kdfParams: KdfConfig().sdkKdf,
                email: "user@bitwarden.com",
                accountCryptographicState: .fixtureV2(),
                method: .decryptedKey(decryptedUserKey: "DECRYPTED_USER_KEY"),
                upgradeToken: nil,
            ),
        )
        XCTAssertFalse(vaultTimeoutService.isLocked(userId: "1"))
        XCTAssertTrue(vaultTimeoutService.unlockVaultHadUserInteraction)
        XCTAssertEqual(stateService.manuallyLockedAccounts["1"], false)

        // Existing PIN is cleared if enrolling the PIN fails.
        XCTAssertEqual(clientService.mockCrypto.enrollPinWithEncryptedPinReceivedEncryptedPin, "encryptedPin")
        XCTAssertNil(stateService.accountVolatileData["1"]?.pinProtectedUserKey)
        XCTAssertNil(stateService.encryptedPinByUserId["1"])
        XCTAssertNil(stateService.pinProtectedUserKeyValue["1"])
        XCTAssertEqual(flightRecorder.logMessages, [
            "[Auth] Vault unlocked, method: Decrypted Key (Never Lock/Biometrics)",
            "[Auth] enrollPinWithEncryptedPin failed: example, clearing existing PIN keys",
        ])
    }

    /// `unlockVaultWithBiometrics()` unsets the SDK-managed PIN if enrolling the PIN fails when
    /// the `sdkManagedPinUnlock` feature flag is enabled.
    func test_unlockVaultWithBiometrics_sdkManagedPinUnlock_enrollPinError() async throws {
        configService.featureFlagsBool[.sdkManagedPinUnlock] = true
        let account = Account.fixture()
        clientService.mockCrypto.enrollPinWithEncryptedPinThrowableError = BitwardenTestError.example
        stateService.activeAccount = account
        stateService.accountCryptographicStates = [
            "1": .fixtureV2(),
        ]
        stateService.encryptedPinByUserId[account.profile.userId] = "encryptedPin"
        biometricsRepository.getUserAuthKeyReturnValue = "DECRYPTED_USER_KEY"

        try await subject.unlockVaultWithBiometrics()

        XCTAssertFalse(vaultTimeoutService.isLocked(userId: "1"))
        XCTAssertEqual(clientService.mockCrypto.enrollPinWithEncryptedPinReceivedEncryptedPin, "encryptedPin")
        XCTAssertTrue(clientService.mockUserCryptoManagement.mockPinSettings.unsetPinCalled)
        XCTAssertTrue(errorReporter.errors.isEmpty)
    }

    /// `unlockVaultWithBiometrics()` logs the error and still unlocks the vault if unsetting the
    /// SDK-managed PIN fails after PIN enrollment fails when the `sdkManagedPinUnlock` feature
    /// flag is enabled.
    func test_unlockVaultWithBiometrics_sdkManagedPinUnlock_unsetPinError() async throws {
        configService.featureFlagsBool[.sdkManagedPinUnlock] = true
        let account = Account.fixture()
        clientService.mockCrypto.enrollPinWithEncryptedPinThrowableError = BitwardenTestError.example
        clientService.userCryptoManagementError = BitwardenTestError.example
        stateService.activeAccount = account
        stateService.accountCryptographicStates = [
            "1": .fixtureV2(),
        ]
        stateService.encryptedPinByUserId[account.profile.userId] = "encryptedPin"
        biometricsRepository.getUserAuthKeyReturnValue = "DECRYPTED_USER_KEY"

        try await subject.unlockVaultWithBiometrics()

        XCTAssertFalse(vaultTimeoutService.isLocked(userId: "1"))
        XCTAssertFalse(clientService.mockUserCryptoManagement.mockPinSettings.unsetPinCalled)
        XCTAssertEqual(errorReporter.errors as? [BitwardenTestError], [.example])
    }

    /// `unlockVaultWithKeyConnectorKey()` unlocks the user's vault with their key connector key.
    func test_unlockVaultWithKeyConnectorKey() async {
        stateService.accountCryptographicStates = [
            "1": .v1(privateKey: "private"),
        ]
        stateService.activeAccount = .fixture()

        await assertAsyncDoesNotThrow {
            try await subject.unlockVaultWithKeyConnectorKey(
                keyConnectorKeyWrappedUserKey: "user",
                keyConnectorURL: URL(string: "https://example.com")!,
            )
        }

        XCTAssertEqual(
            clientService.mockCrypto.initializeUserCryptoReceivedReq,
            InitUserCryptoRequest(
                userId: "1",
                kdfParams: KdfConfig().sdkKdf,
                email: "user@bitwarden.com",
                accountCryptographicState: .v1(privateKey: "private"),
                method: .keyConnectorUrl(url: "https://example.com", keyConnectorKeyWrappedUserKey: "user"),
                upgradeToken: nil,
            ),
        )
        XCTAssertFalse(keyConnectorService.convertNewUserToKeyConnectorCalled)
        XCTAssertTrue(vaultTimeoutService.unlockVaultHadUserInteraction)
        XCTAssertEqual(stateService.manuallyLockedAccounts["1"], false)
    }

    /// `unlockVaultWithKeyConnectorKey()` throws an error if the account has no cryptographic state
    /// (e.g. a new user who hasn't been migrated to key connector yet).
    func test_unlockVaultWithKeyConnectorKey_noAccountCryptographicState() async {
        stateService.activeAccount = .fixture()
        stateService.getAccountCryptographicStateError = StateServiceError.noAccountCryptographicState

        await assertAsyncThrows(error: StateServiceError.noAccountCryptographicState) {
            try await subject.unlockVaultWithKeyConnectorKey(
                keyConnectorKeyWrappedUserKey: "user",
                keyConnectorURL: URL(string: "https://example.com")!,
            )
        }
    }

    /// `unlockVaultWithKeyConnectorKey()` throws an error if there's no active account.
    func test_unlockVaultWithKeyConnectorKey_noActiveAccount() async {
        await assertAsyncThrows(error: StateServiceError.noActiveAccount) {
            try await subject.unlockVaultWithKeyConnectorKey(
                keyConnectorKeyWrappedUserKey: "user",
                keyConnectorURL: URL(string: "https://example.com")!,
            )
        }
    }

    // `unlockVaultWithPassword(_:)` unlocks the vault with the user's password and checks if the
    // user's KDF settings need to be updated.
    func test_unlockVaultWithPassword_checksForKdfUpdate() async throws {
        let account = Account.fixture(profile: .fixture(
            kdfIterations: 100_000,
            userDecryptionOptions: UserDecryptionOptions(
                hasMasterPassword: true,
                masterPasswordUnlock: .fixture(iterations: 100_000),
                keyConnectorOption: nil,
                trustedDeviceOption: nil,
            ),
        ))
        changeKdfService.needsKdfUpdateToMinimumsResult = true
        stateService.activeAccount = account
        stateService.accountCryptographicStates = [
            "1": .fixtureV2(),
        ]

        try await subject.unlockVaultWithPassword(password: "password")

        XCTAssertEqual(
            clientService.mockCrypto.initializeUserCryptoReceivedReq,
            InitUserCryptoRequest(
                userId: "1",
                kdfParams: .pbkdf2(iterations: UInt32(100_000)),
                email: "user@bitwarden.com",
                accountCryptographicState: .fixtureV2(),
                method: .masterPasswordUnlock(
                    password: "password",
                    masterPasswordUnlock: MasterPasswordUnlockData(
                        kdf: .pbkdf2(iterations: 100_000),
                        masterKeyWrappedUserKey: "MASTER_KEY_ENCRYPTED_USER_KEY",
                        salt: "SALT",
                    ),
                ),
                upgradeToken: nil,
            ),
        )
        XCTAssertFalse(vaultTimeoutService.isLocked(userId: "1"))
        XCTAssertTrue(vaultTimeoutService.unlockVaultHadUserInteraction)
        XCTAssertEqual(stateService.manuallyLockedAccounts["1"], false)

        XCTAssertTrue(changeKdfService.needsKdfUpdateToMinimumsCalled)
        XCTAssertTrue(changeKdfService.updateKdfToMinimumsCalled)
        XCTAssertEqual(changeKdfService.updateKdfToMinimumsPassword, "password")
    }

    // `unlockVaultWithPassword(_:)` unlocks the vault with the user's password and checks if the
    // user's KDF settings need to be updated. If updating the user's KDF fails, an error is logged
    // but vault unlock still succeeds.
    func test_unlockVaultWithPassword_checksForKdfUpdate_error() async throws {
        let account = Account.fixture(profile: .fixture(
            kdfIterations: 100_000,
            userDecryptionOptions: UserDecryptionOptions(
                hasMasterPassword: true,
                masterPasswordUnlock: .fixture(iterations: 100_000),
                keyConnectorOption: nil,
                trustedDeviceOption: nil,
            ),
        ))
        changeKdfService.needsKdfUpdateToMinimumsResult = true
        changeKdfService.updateKdfToMinimumsResult = .failure(BitwardenTestError.example)
        stateService.activeAccount = account
        stateService.accountCryptographicStates = [
            "1": .fixtureV2(),
        ]

        await assertAsyncDoesNotThrow {
            try await subject.unlockVaultWithPassword(password: "password")
        }

        XCTAssertEqual(
            clientService.mockCrypto.initializeUserCryptoReceivedReq,
            InitUserCryptoRequest(
                userId: "1",
                kdfParams: .pbkdf2(iterations: UInt32(100_000)),
                email: "user@bitwarden.com",
                accountCryptographicState: .fixtureV2(),
                method: .masterPasswordUnlock(
                    password: "password",
                    masterPasswordUnlock: MasterPasswordUnlockData(
                        kdf: .pbkdf2(iterations: 100_000),
                        masterKeyWrappedUserKey: "MASTER_KEY_ENCRYPTED_USER_KEY",
                        salt: "SALT",
                    ),
                ),
                upgradeToken: nil,
            ),
        )
        XCTAssertFalse(vaultTimeoutService.isLocked(userId: "1"))
        XCTAssertTrue(vaultTimeoutService.unlockVaultHadUserInteraction)
        XCTAssertEqual(stateService.manuallyLockedAccounts["1"], false)

        XCTAssertTrue(changeKdfService.needsKdfUpdateToMinimumsCalled)
        XCTAssertTrue(changeKdfService.updateKdfToMinimumsCalled)
        XCTAssertEqual(errorReporter.errors as? [BitwardenTestError], [.example])
    }

    // `unlockVaultWithPassword(_:)` unlocks the vault with the user's password using the master
    // password unlock data.
    func test_unlockVaultWithPassword_masterPasswordUnlockData() async throws {
        let account = Account.fixture(profile: .fixture(
            userDecryptionOptions: UserDecryptionOptions(
                hasMasterPassword: true,
                masterPasswordUnlock: .fixture(),
                keyConnectorOption: nil,
                trustedDeviceOption: nil,
            ),
        ))
        stateService.activeAccount = account
        stateService.accountCryptographicStates = [
            "1": .fixtureV2(),
        ]

        await assertAsyncDoesNotThrow {
            try await subject.unlockVaultWithPassword(password: "password")
        }

        XCTAssertEqual(
            clientService.mockCrypto.initializeUserCryptoReceivedReq,
            InitUserCryptoRequest(
                userId: "1",
                kdfParams: .pbkdf2(iterations: UInt32(600_000)),
                email: "user@bitwarden.com",
                accountCryptographicState: .fixtureV2(),
                method: .masterPasswordUnlock(
                    password: "password",
                    masterPasswordUnlock: MasterPasswordUnlockData(
                        kdf: .pbkdf2(iterations: UInt32(Constants.pbkdf2Iterations)),
                        masterKeyWrappedUserKey: "MASTER_KEY_ENCRYPTED_USER_KEY",
                        salt: "SALT",
                    ),
                ),
                upgradeToken: nil,
            ),
        )
        XCTAssertFalse(vaultTimeoutService.isLocked(userId: "1"))
        XCTAssertTrue(vaultTimeoutService.unlockVaultHadUserInteraction)
        XCTAssertEqual(stateService.manuallyLockedAccounts["1"], false)
        XCTAssertEqual(stateService.masterPasswordHashes["1"], "hashed")

        XCTAssertTrue(changeKdfService.needsKdfUpdateToMinimumsCalled)
        XCTAssertFalse(changeKdfService.updateKdfToMinimumsCalled)
        XCTAssertTrue(errorReporter.errors.isEmpty)
    }

    /// `unlockVaultWithPassword(password:)` checks the entered master password against any
    /// active organization Master Password policy after a successful unlock.
    func test_unlockVaultWithPassword_checksMasterPasswordPolicy() async throws {
        let account = Account.fixture(profile: .fixture(
            userDecryptionOptions: UserDecryptionOptions(
                hasMasterPassword: true,
                masterPasswordUnlock: .fixture(),
                keyConnectorOption: nil,
                trustedDeviceOption: nil,
            ),
        ))
        stateService.activeAccount = account
        stateService.accountCryptographicStates["1"] = .fixtureV2()

        try await subject.unlockVaultWithPassword(password: "password")

        XCTAssertEqual(authService.checkMasterPasswordPolicyAfterUnlockEmail, "user@bitwarden.com")
        XCTAssertEqual(authService.checkMasterPasswordPolicyAfterUnlockMasterPassword, "password")
        XCTAssertTrue(errorReporter.errors.isEmpty)
    }

    /// `unlockVaultWithPassword(password:)` does not let a failure in the Master Password policy
    /// check propagate out or block an unlock that already succeeded — it logs the error instead.
    func test_unlockVaultWithPassword_masterPasswordPolicyCheckError_doesNotThrow() async throws {
        let account = Account.fixture(profile: .fixture(
            userDecryptionOptions: UserDecryptionOptions(
                hasMasterPassword: true,
                masterPasswordUnlock: .fixture(),
                keyConnectorOption: nil,
                trustedDeviceOption: nil,
            ),
        ))
        stateService.activeAccount = account
        stateService.accountCryptographicStates["1"] = .fixtureV2()
        authService.checkMasterPasswordPolicyAfterUnlockResult = .failure(BitwardenTestError.example)

        await assertAsyncDoesNotThrow {
            try await subject.unlockVaultWithPassword(password: "password")
        }

        XCTAssertFalse(vaultTimeoutService.isLocked(userId: "1"))
        XCTAssertEqual(stateService.masterPasswordHashes["1"], "hashed")
        XCTAssertEqual(errorReporter.errors.last as? BitwardenTestError, .example)
    }

    /// `logout` throws an error with no accounts.
    func test_logout_noAccounts() async {
        stateService.accounts = []
        stateService.activeAccount = nil
        await assertAsyncThrows(error: StateServiceError.noActiveAccount) {
            _ = try await subject.logout(userInitiated: true)
        }
    }

    /// `logout` throws an error with no active account.
    func test_logout_noActiveAccount() async {
        let account = Account.fixtureAccountLogin()
        stateService.accounts = [account]
        stateService.activeAccount = nil
        await assertAsyncThrows(error: StateServiceError.noActiveAccount) {
            _ = try await subject.logout(userInitiated: true)
        }
    }

    /// `logout` successfully logs out a user when the logout isn't user initiated.
    func test_logout_notUserInitiated() async throws {
        let account = Account.fixture()
        stateService.activeAccount = account

        try await subject.logout(userInitiated: false)

        XCTAssertEqual([account.profile.userId], stateService.accountsLoggedOut)
        XCTAssertFalse(stateService.logoutAccountUserInitiated)
        XCTAssertEqual(vaultTimeoutService.removedIds, [anneAccount.profile.userId])
    }

    /// `logout` successfully logs out a user.
    func test_logout_success() async throws {
        let account = Account.fixture()
        stateService.accounts = [account]
        stateService.activeAccount = account
        vaultTimeoutService.isClientLocked[account.profile.userId] = false
        stateService.pinProtectedUserKeyValue["1"] = "1"
        stateService.encryptedPinByUserId["1"] = "1"
        stateService.syncToAuthenticatorByUserId["1"] = true

        try await subject.logout(userInitiated: true)

        XCTAssertEqual([account.profile.userId], stateService.accountsLoggedOut)
        XCTAssertFalse(biometricsRepository.setBiometricUnlockKeyCalled)
        XCTAssertEqual(keychainService.deleteItemsCallsCount, 1)
        XCTAssertEqual(keychainService.deleteItemsReceivedUserId, "1")
        XCTAssertEqual(clientCertificateService.removeCertificateUserIdReceivedUserId, account.profile.userId)
        XCTAssertTrue(fillAssistRepository.clearRulesCalled)
        XCTAssertEqual(fillAssistRepository.clearRulesReceivedUserId, account.profile.userId)
        XCTAssertTrue(stateService.logoutAccountUserInitiated)
        XCTAssertEqual(vaultTimeoutService.removedIds, [anneAccount.profile.userId])
        XCTAssertEqual(stateService.pinProtectedUserKeyValue["1"], "1")
        XCTAssertEqual(stateService.encryptedPinByUserId["1"], "1")
        XCTAssertEqual(stateService.syncToAuthenticatorByUserId["1"], false)
    }

    /// Regression test for PM-17704: biometric unlock setting is lost after logout and re-login.
    /// The preference flag must survive logout so the key can be silently restored on next password unlock.
    func test_logout_thenUnlockWithPassword_preservesBiometricPreferenceAndRestoresKey() async throws {
        let account = Account.fixture(profile: .fixture(
            userDecryptionOptions: UserDecryptionOptions(
                hasMasterPassword: true,
                masterPasswordUnlock: .fixture(),
                keyConnectorOption: nil,
                trustedDeviceOption: nil,
            ),
        ))
        stateService.accounts = [account]
        stateService.activeAccount = account
        stateService.accountCryptographicStates = [
            "1": .fixtureV2(),
        ]
        biometricsRepository.getBiometricUnlockStatusReturnValue = .available(.faceID, enabled: true)
        biometricsRepository.hasBiometricUnlockKeyReturnValue = false
        let restoredKey = "RESTORED_ENCRYPTION_KEY"
        clientService.mockCrypto.getUserEncryptionKeyReturnValue = restoredKey

        // Step 1: logout — must NOT call setBiometricUnlockKey, which was clearing the preference.
        try await subject.logout(userInitiated: true)

        XCTAssertFalse(
            biometricsRepository.setBiometricUnlockKeyCalled,
            "logout must not clear the biometric preference",
        )

        // Step 2: re-login with master password — must silently restore the biometric key.
        try await subject.unlockVaultWithPassword(password: "password")

        XCTAssertTrue(
            biometricsRepository.restoreBiometricUnlockKeyCalled,
            "unlockVaultWithPassword must restore the biometric key after logout",
        )
        XCTAssertEqual(biometricsRepository.restoreBiometricUnlockKeyReceivedArguments?.authKey, restoredKey)
    }

    /// `logout` successfully logs out a user clearing pins because of policy Remove unlock with pin being enabled.
    func test_logout_successWhenClearingPins() async throws {
        let account = Account.fixture()
        stateService.accounts = [account]
        stateService.activeAccount = account
        vaultTimeoutService.isClientLocked[account.profile.userId] = false
        stateService.pinProtectedUserKeyValue["1"] = "1"
        stateService.encryptedPinByUserId["1"] = "1"
        policyService.policyAppliesToUserResult[.removeUnlockWithPin] = true

        try await subject.logout(userInitiated: true)

        XCTAssertEqual([account.profile.userId], stateService.accountsLoggedOut)
        XCTAssertFalse(biometricsRepository.setBiometricUnlockKeyCalled)
        XCTAssertEqual(keychainService.deleteItemsCallsCount, 1)
        XCTAssertEqual(keychainService.deleteItemsReceivedUserId, "1")
        XCTAssertTrue(stateService.logoutAccountUserInitiated)
        XCTAssertEqual(vaultTimeoutService.removedIds, [anneAccount.profile.userId])
        XCTAssertNil(stateService.pinProtectedUserKeyValue["1"])
        XCTAssertNil(stateService.encryptedPinByUserId["1"])
        XCTAssertEqual(policyService.policyAppliesToUserUserIds, ["1"])
    }

    /// `logout(userId:userInitiated:)` for an inactive user clears only that user's pins when the
    /// Remove unlock with pin policy applies to that user.
    func test_logout_inactiveUser_clearsInactiveUserPins() async throws {
        stateService.accounts = [anneAccount, beeAccount]
        stateService.activeAccount = anneAccount
        stateService.pinProtectedUserKeyValue = ["1": "1", "2": "2"]
        stateService.encryptedPinByUserId = ["1": "1", "2": "2"]
        policyService.policyAppliesToUserResult[.removeUnlockWithPin] = true

        try await subject.logout(userId: "2", userInitiated: false)

        XCTAssertEqual(stateService.accountsLoggedOut, ["2"])
        XCTAssertEqual(policyService.policyAppliesToUserUserIds, ["2"])
        XCTAssertNil(stateService.pinProtectedUserKeyValue["2"])
        XCTAssertNil(stateService.encryptedPinByUserId["2"])
        XCTAssertEqual(stateService.pinProtectedUserKeyValue["1"], "1")
        XCTAssertEqual(stateService.encryptedPinByUserId["1"], "1")
    }

    /// `logout(userId:userInitiated:)` for an inactive user doesn't clear any pins when the Remove
    /// unlock with pin policy doesn't apply to that user.
    func test_logout_inactiveUser_policyDoesNotApply() async throws {
        stateService.accounts = [anneAccount, beeAccount]
        stateService.activeAccount = anneAccount
        stateService.pinProtectedUserKeyValue = ["1": "1", "2": "2"]
        stateService.encryptedPinByUserId = ["1": "1", "2": "2"]
        policyService.policyAppliesToUserResult[.removeUnlockWithPin] = false

        try await subject.logout(userId: "2", userInitiated: false)

        XCTAssertEqual(stateService.accountsLoggedOut, ["2"])
        XCTAssertEqual(policyService.policyAppliesToUserUserIds, ["2"])
        XCTAssertEqual(stateService.pinProtectedUserKeyValue, ["1": "1", "2": "2"])
        XCTAssertEqual(stateService.encryptedPinByUserId, ["1": "1", "2": "2"])
    }

    /// `logout(userId:userInitiated:)` for an inactive user unsets that user's SDK-managed PIN when
    /// the Remove unlock with pin policy applies to that user and the `sdkManagedPinUnlock` feature
    /// flag is enabled.
    func test_logout_inactiveUser_sdkManagedPinUnlock_clearsInactiveUserPins() async throws {
        configService.featureFlagsBool[.sdkManagedPinUnlock] = true
        stateService.accounts = [anneAccount, beeAccount]
        stateService.activeAccount = anneAccount
        policyService.policyAppliesToUserResult[.removeUnlockWithPin] = true

        try await subject.logout(userId: "2", userInitiated: false)

        XCTAssertEqual(stateService.accountsLoggedOut, ["2"])
        XCTAssertEqual(policyService.policyAppliesToUserUserIds, ["2"])
        XCTAssertTrue(clientService.mockUserCryptoManagement.mockPinSettings.unsetPinCalled)
        XCTAssertEqual(clientService.mockUserCryptoManagementUserId, "2")
    }

    /// `logout` throws when clearing pins and policy Remove unlock with pin being enabled.
    func test_logout_throwsWhenClearingPins() async throws {
        let account = Account.fixture()
        stateService.accounts = [account]
        stateService.activeAccount = nil
        vaultTimeoutService.isClientLocked[account.profile.userId] = false
        biometricsRepository.setBiometricUnlockKeyThrowableError = nil
        stateService.pinProtectedUserKeyValue["1"] = "1"
        stateService.encryptedPinByUserId["1"] = "1"
        policyService.policyAppliesToUserResult[.removeUnlockWithPin] = true

        await assertAsyncThrows(error: StateServiceError.noActiveAccount) {
            try await subject.logout(userInitiated: true)
        }

        XCTAssertEqual([], stateService.accountsLoggedOut)
        XCTAssertFalse(biometricsRepository.setBiometricUnlockKeyCalled)
        XCTAssertEqual(keychainService.deleteItemsCallsCount, 0)
        XCTAssertFalse(stateService.logoutAccountUserInitiated)
        XCTAssertEqual(vaultTimeoutService.removedIds, [])
        XCTAssertEqual(stateService.pinProtectedUserKeyValue["1"], "1")
        XCTAssertEqual(stateService.encryptedPinByUserId["1"], "1")
    }

    /// `unlockVault(password:)` throws an error if the vault is unable to be unlocked.
    func test_unlockVault_error() async {
        await assertAsyncThrows(error: StateServiceError.noActiveAccount) {
            try await subject.unlockVaultWithPassword(password: "")
        }
    }

    /// `unlockVaultWithPassword(password:)` passes along the stored V2 upgrade token, if one exists,
    /// when unlocking the vault.
    func test_unlockVault_withV2UpgradeToken() async throws {
        clientService.mockCrypto.enrollPinWithEncryptedPinReturnValue = EnrollPinResponse(
            pinProtectedUserKeyEnvelope: "pinProtectedUserKeyEnvelope",
            userKeyEncryptedPin: "userKeyEncryptedPin",
        )
        stateService.activeAccount = .fixture(profile: .fixture(
            userDecryptionOptions: UserDecryptionOptions(
                hasMasterPassword: true,
                masterPasswordUnlock: .fixture(),
                keyConnectorOption: nil,
                trustedDeviceOption: nil,
            ),
        ))
        stateService.accountCryptographicStates["1"] = .fixtureV2()
        stateService.encryptedPinByUserId["1"] = "ENCRYPTED_PIN"
        stateService.pinUnlockRequiresPasswordAfterRestartValue = true
        stateService.v2UpgradeTokens["1"] = V2UpgradeToken(
            wrappedUserKey1: "WRAPPED_USER_KEY_1",
            wrappedUserKey2: "WRAPPED_USER_KEY_2",
        )

        await assertAsyncDoesNotThrow {
            try await subject.unlockVaultWithPassword(password: "password")
        }

        XCTAssertEqual(
            clientService.mockCrypto.initializeUserCryptoReceivedReq?.upgradeToken,
            V2UpgradeToken(wrappedUserKey1: "WRAPPED_USER_KEY_1", wrappedUserKey2: "WRAPPED_USER_KEY_2"),
        )
    }

    /// `unlockVaultFromLoginWithDevice()` unlocks the vault using the key returned by an approved auth request.
    func test_unlockVaultFromLoginWithDevice() async throws {
        stateService.activeAccount = Account.fixture()
        stateService.accountCryptographicStates = [
            "1": .fixtureV2(),
        ]

        try await subject.unlockVaultFromLoginWithDevice(
            privateKey: "AUTH_REQUEST_PRIVATE_KEY",
            key: "KEY",
        )

        XCTAssertEqual(
            clientService.mockCrypto.initializeUserCryptoReceivedReq,
            InitUserCryptoRequest(
                userId: "1",
                kdfParams: .pbkdf2(iterations: UInt32(Constants.pbkdf2Iterations)),
                email: "user@bitwarden.com",
                accountCryptographicState: .fixtureV2(),
                method: .authRequest(
                    requestPrivateKey: "AUTH_REQUEST_PRIVATE_KEY",
                    method: .userKey(protectedUserKey: "KEY"),
                ),
                upgradeToken: nil,
            ),
        )
        XCTAssertTrue(vaultTimeoutService.unlockVaultHadUserInteraction)
        XCTAssertEqual(stateService.manuallyLockedAccounts["1"], false)
    }

    /// `unlockVaultFromLoginWithDevice` restores the biometric key when biometrics was previously enabled.
    func test_unlockVaultFromLoginWithDevice_restoresBiometricKeyWhenEnabled() async throws {
        stateService.activeAccount = Account.fixture()
        stateService.accountCryptographicStates = [
            "1": .fixtureV2(),
        ]
        biometricsRepository.getBiometricUnlockStatusReturnValue = .available(.faceID, enabled: true)
        biometricsRepository.hasBiometricUnlockKeyReturnValue = false
        clientService.mockCrypto.getUserEncryptionKeyReturnValue = "ENC_KEY"

        try await subject.unlockVaultFromLoginWithDevice(
            privateKey: "AUTH_REQUEST_PRIVATE_KEY",
            key: "KEY",
        )

        XCTAssertTrue(biometricsRepository.restoreBiometricUnlockKeyCalled)
        XCTAssertEqual(biometricsRepository.restoreBiometricUnlockKeyReceivedArguments?.authKey, "ENC_KEY")
    }

    // `unlockVaultWithPassword(_:)` unlocks the vault with the user's password and clears an
    // existing PIN if `enrollPinWithEncryptedPin(encryptedPin:)` fails.
    func test_unlockVaultWithPassword_enrollPinWithEncryptedPinError() async throws {
        let account = Account.fixture(profile: .fixture(
            userDecryptionOptions: UserDecryptionOptions(
                hasMasterPassword: true,
                masterPasswordUnlock: .fixture(),
                keyConnectorOption: nil,
                trustedDeviceOption: nil,
            ),
        ))
        clientService.mockCrypto.enrollPinWithEncryptedPinThrowableError = BitwardenTestError.example
        stateService.activeAccount = account
        stateService.accountCryptographicStates = [
            "1": .fixtureV2(),
        ]
        stateService.encryptedPinByUserId[account.profile.userId] = "encryptedPin"
        stateService.pinProtectedUserKeyEnvelopeValue[account.profile.userId] = "pinProtectedUserKeyEnvelope"

        try await subject.unlockVaultWithPassword(password: "password")

        XCTAssertEqual(
            clientService.mockCrypto.initializeUserCryptoReceivedReq,
            InitUserCryptoRequest(
                userId: "1",
                kdfParams: .pbkdf2(iterations: UInt32(Constants.pbkdf2Iterations)),
                email: "user@bitwarden.com",
                accountCryptographicState: .fixtureV2(),
                method: .masterPasswordUnlock(
                    password: "password",
                    masterPasswordUnlock: MasterPasswordUnlockData(
                        kdf: .pbkdf2(iterations: UInt32(Constants.pbkdf2Iterations)),
                        masterKeyWrappedUserKey: "MASTER_KEY_ENCRYPTED_USER_KEY",
                        salt: "SALT",
                    ),
                ),
                upgradeToken: nil,
            ),
        )
        XCTAssertFalse(vaultTimeoutService.isLocked(userId: "1"))
        XCTAssertTrue(vaultTimeoutService.unlockVaultHadUserInteraction)
        XCTAssertEqual(stateService.manuallyLockedAccounts["1"], false)

        // Existing PIN is cleared if enrolling the PIN fails.
        XCTAssertEqual(clientService.mockCrypto.enrollPinWithEncryptedPinReceivedEncryptedPin, "encryptedPin")
        XCTAssertNil(stateService.accountVolatileData["1"]?.pinProtectedUserKey)
        XCTAssertNil(stateService.encryptedPinByUserId["1"])
        XCTAssertNil(stateService.pinProtectedUserKeyValue["1"])
        XCTAssertEqual(flightRecorder.logMessages, [
            "[Auth] Vault unlocked, method: Master Password Unlock",
            "[Auth] enrollPinWithEncryptedPin failed: example, clearing existing PIN keys",
        ])
    }

    // `unlockVaultWithPassword(_:)` unlocks the vault with the user's password and migrates the
    // legacy pin keys.
    func test_unlockVaultWithPassword_migratesPinProtectedUserKey() async throws {
        let account = Account.fixture(profile: .fixture(
            userDecryptionOptions: UserDecryptionOptions(
                hasMasterPassword: true,
                masterPasswordUnlock: .fixture(),
                keyConnectorOption: nil,
                trustedDeviceOption: nil,
            ),
        ))
        clientService.mockCrypto.enrollPinWithEncryptedPinReturnValue = EnrollPinResponse(
            pinProtectedUserKeyEnvelope: "pinProtectedUserKeyEnvelope",
            userKeyEncryptedPin: "userKeyEncryptedPin",
        )
        stateService.activeAccount = account
        stateService.accountCryptographicStates = [
            "1": .fixtureV2(),
        ]
        stateService.encryptedPinByUserId[account.profile.userId] = "encryptedPin"
        stateService.pinProtectedUserKeyValue[account.profile.userId] = "pinProtectedUserKey"

        try await subject.unlockVaultWithPassword(password: "password")

        XCTAssertEqual(
            clientService.mockCrypto.initializeUserCryptoReceivedReq,
            InitUserCryptoRequest(
                userId: "1",
                kdfParams: .pbkdf2(iterations: UInt32(Constants.pbkdf2Iterations)),
                email: "user@bitwarden.com",
                accountCryptographicState: .fixtureV2(),
                method: .masterPasswordUnlock(
                    password: "password",
                    masterPasswordUnlock: MasterPasswordUnlockData(
                        kdf: .pbkdf2(iterations: UInt32(Constants.pbkdf2Iterations)),
                        masterKeyWrappedUserKey: "MASTER_KEY_ENCRYPTED_USER_KEY",
                        salt: "SALT",
                    ),
                ),
                upgradeToken: nil,
            ),
        )
        XCTAssertFalse(vaultTimeoutService.isLocked(userId: "1"))
        XCTAssertTrue(vaultTimeoutService.unlockVaultHadUserInteraction)
        XCTAssertEqual(stateService.manuallyLockedAccounts["1"], false)

        // Existing pin is migrated to pin protected key envelope.
        XCTAssertEqual(clientService.mockCrypto.enrollPinWithEncryptedPinReceivedEncryptedPin, "encryptedPin")
        XCTAssertNil(stateService.accountVolatileData["1"]?.pinProtectedUserKey)
        XCTAssertEqual(stateService.encryptedPinByUserId["1"], "userKeyEncryptedPin")
        XCTAssertEqual(stateService.pinProtectedUserKeyEnvelopeValue["1"], "pinProtectedUserKeyEnvelope")
        XCTAssertEqual(flightRecorder.logMessages, [
            "[Auth] Vault unlocked, method: Master Password Unlock",
            "[Auth] Migrated from legacy PIN to PIN-protected user key envelope",
        ])
    }

    // `unlockVaultWithPassword(_:)` unlocks the vault with the user's password and sets the
    // PIN-protected user key in memory.
    func test_unlockVaultWithPassword_setsPinProtectedUserKeyInMemory() async throws {
        let account = Account.fixture(profile: .fixture(
            userDecryptionOptions: UserDecryptionOptions(
                hasMasterPassword: true,
                masterPasswordUnlock: .fixture(),
                keyConnectorOption: nil,
                trustedDeviceOption: nil,
            ),
        ))
        clientService.mockCrypto.enrollPinWithEncryptedPinReturnValue = EnrollPinResponse(
            pinProtectedUserKeyEnvelope: "pinProtectedUserKeyEnvelope",
            userKeyEncryptedPin: "userKeyEncryptedPin",
        )
        stateService.activeAccount = account
        stateService.accountCryptographicStates = [
            "1": .fixtureV2(),
        ]
        stateService.encryptedPinByUserId[account.profile.userId] = "encryptedPin"
        stateService.pinUnlockRequiresPasswordAfterRestartValue = true

        try await subject.unlockVaultWithPassword(password: "password")

        XCTAssertEqual(
            clientService.mockCrypto.initializeUserCryptoReceivedReq,
            InitUserCryptoRequest(
                userId: "1",
                kdfParams: .pbkdf2(iterations: UInt32(Constants.pbkdf2Iterations)),
                email: "user@bitwarden.com",
                accountCryptographicState: .fixtureV2(),
                method: .masterPasswordUnlock(
                    password: "password",
                    masterPasswordUnlock: MasterPasswordUnlockData(
                        kdf: .pbkdf2(iterations: UInt32(Constants.pbkdf2Iterations)),
                        masterKeyWrappedUserKey: "MASTER_KEY_ENCRYPTED_USER_KEY",
                        salt: "SALT",
                    ),
                ),
                upgradeToken: nil,
            ),
        )
        XCTAssertFalse(vaultTimeoutService.isLocked(userId: "1"))
        XCTAssertTrue(vaultTimeoutService.unlockVaultHadUserInteraction)
        XCTAssertEqual(stateService.manuallyLockedAccounts["1"], false)

        XCTAssertEqual(clientService.mockCrypto.enrollPinWithEncryptedPinReceivedEncryptedPin, "encryptedPin")
        XCTAssertEqual(stateService.accountVolatileData["1"]?.pinProtectedUserKey, "pinProtectedUserKeyEnvelope")
        XCTAssertEqual(stateService.encryptedPinByUserId["1"], "encryptedPin")
        XCTAssertNil(stateService.pinProtectedUserKeyEnvelopeValue["1"])
        XCTAssertEqual(flightRecorder.logMessages, [
            "[Auth] Vault unlocked, method: Master Password Unlock",
            "[Auth] Set PIN-protected user key in memory",
        ])
    }

    /// `unlockVaultWithPIN(_:)` unlocks the vault with the user's PIN and migrates the legacy pin keys.
    func test_unlockVaultWithPIN_pinProtectedUserKey_migratesPinProtectedUserKey() async throws {
        let account = Account.fixture()
        clientService.mockCrypto.enrollPinWithEncryptedPinReturnValue = EnrollPinResponse(
            pinProtectedUserKeyEnvelope: "pinProtectedUserKeyEnvelope",
            userKeyEncryptedPin: "userKeyEncryptedPin",
        )
        stateService.activeAccount = account
        stateService.accountCryptographicStates = [
            "1": .fixtureV2(),
        ]
        stateService.encryptedPinByUserId[account.profile.userId] = "encryptedPin"
        stateService.pinProtectedUserKeyValue[account.profile.userId] = "pinProtectedUserKey"

        try await subject.unlockVaultWithPIN(pin: "123")

        XCTAssertEqual(
            clientService.mockCrypto.initializeUserCryptoReceivedReq,
            InitUserCryptoRequest(
                userId: "1",
                kdfParams: .pbkdf2(iterations: UInt32(Constants.pbkdf2Iterations)),
                email: "user@bitwarden.com",
                accountCryptographicState: .fixtureV2(),
                method: .pin(pin: "123", pinProtectedUserKey: "pinProtectedUserKey"),
                upgradeToken: nil,
            ),
        )
        XCTAssertFalse(vaultTimeoutService.isLocked(userId: "1"))
        XCTAssertTrue(vaultTimeoutService.unlockVaultHadUserInteraction)
        XCTAssertEqual(stateService.manuallyLockedAccounts["1"], false)

        // Existing pin is migrated to pin protected key envelope.
        XCTAssertEqual(clientService.mockCrypto.enrollPinWithEncryptedPinReceivedEncryptedPin, "encryptedPin")
        XCTAssertEqual(stateService.pinProtectedUserKeyEnvelopeValue["1"], "pinProtectedUserKeyEnvelope")
        XCTAssertEqual(stateService.encryptedPinByUserId["1"], "userKeyEncryptedPin")
        XCTAssertEqual(flightRecorder.logMessages, [
            "[Auth] Vault unlocked, method: PIN",
            "[Auth] Migrated from legacy PIN to PIN-protected user key envelope",
        ])
    }

    /// `unlockVaultWithPIN(_:)` unlocks the vault with the user's PIN using the pin protected user key envelope.
    func test_unlockVaultWithPIN_pinProtectedUserKeyEnvelope() async throws {
        let account = Account.fixture()
        stateService.activeAccount = account
        stateService.accountCryptographicStates = [
            "1": .fixtureV2(),
        ]
        stateService.pinProtectedUserKeyEnvelopeValue[account.profile.userId] = "pinProtectedUserKeyEnvelope"

        try await subject.unlockVaultWithPIN(pin: "123")

        XCTAssertEqual(
            clientService.mockCrypto.initializeUserCryptoReceivedReq,
            InitUserCryptoRequest(
                userId: "1",
                kdfParams: .pbkdf2(iterations: UInt32(Constants.pbkdf2Iterations)),
                email: "user@bitwarden.com",
                accountCryptographicState: .fixtureV2(),
                method: .pinEnvelope(pin: "123", pinProtectedUserKeyEnvelope: "pinProtectedUserKeyEnvelope"),
                upgradeToken: nil,
            ),
        )
        XCTAssertFalse(vaultTimeoutService.isLocked(userId: "1"))
        XCTAssertTrue(vaultTimeoutService.unlockVaultHadUserInteraction)
        XCTAssertEqual(stateService.manuallyLockedAccounts["1"], false)
    }

    /// `unlockVaultWithPIN(_:)` unlocks the vault via the SDK-managed PIN state when the
    /// `sdkManagedPinUnlock` feature flag is enabled and a pin protected user key envelope exists.
    func test_unlockVaultWithPIN_sdkManagedPinUnlock() async throws {
        configService.featureFlagsBool[.sdkManagedPinUnlock] = true
        let account = Account.fixture()
        stateService.activeAccount = account
        stateService.accountCryptographicStates = ["1": .fixtureV2()]
        stateService.pinProtectedUserKeyEnvelopeValue[account.profile.userId] = "pinProtectedUserKeyEnvelope"

        try await subject.unlockVaultWithPIN(pin: "123")

        XCTAssertEqual(
            clientService.mockCrypto.initializeUserCryptoReceivedReq,
            InitUserCryptoRequest(
                userId: "1",
                kdfParams: .pbkdf2(iterations: UInt32(Constants.pbkdf2Iterations)),
                email: "user@bitwarden.com",
                accountCryptographicState: .fixtureV2(),
                method: .pinState(pin: "123"),
                upgradeToken: nil,
            ),
        )
        XCTAssertFalse(vaultTimeoutService.isLocked(userId: "1"))
        XCTAssertTrue(vaultTimeoutService.unlockVaultHadUserInteraction)
        XCTAssertEqual(stateService.manuallyLockedAccounts["1"], false)
    }

    /// `unlockVaultWithPIN(_:)` still unlocks via the legacy pin protected user key (and migrates
    /// it to an envelope) when the `sdkManagedPinUnlock` feature flag is enabled but the user
    /// hasn't yet been migrated to a pin protected user key envelope. The SDK state bridge never
    /// exposes the legacy key, so `.pinState` would fail for these users if it were used instead.
    func test_unlockVaultWithPIN_sdkManagedPinUnlock_migratesLegacyPinProtectedUserKey() async throws {
        configService.featureFlagsBool[.sdkManagedPinUnlock] = true
        let account = Account.fixture()
        clientService.mockCrypto.enrollPinWithEncryptedPinReturnValue = EnrollPinResponse(
            pinProtectedUserKeyEnvelope: "pinProtectedUserKeyEnvelope",
            userKeyEncryptedPin: "userKeyEncryptedPin",
        )
        stateService.activeAccount = account
        stateService.accountCryptographicStates = [
            "1": .fixtureV2(),
        ]
        stateService.encryptedPinByUserId[account.profile.userId] = "encryptedPin"
        stateService.pinProtectedUserKeyValue[account.profile.userId] = "pinProtectedUserKey"

        try await subject.unlockVaultWithPIN(pin: "123")

        XCTAssertEqual(
            clientService.mockCrypto.initializeUserCryptoReceivedReq,
            InitUserCryptoRequest(
                userId: "1",
                kdfParams: .pbkdf2(iterations: UInt32(Constants.pbkdf2Iterations)),
                email: "user@bitwarden.com",
                accountCryptographicState: .fixtureV2(),
                method: .pin(pin: "123", pinProtectedUserKey: "pinProtectedUserKey"),
                upgradeToken: nil,
            ),
        )
        XCTAssertFalse(vaultTimeoutService.isLocked(userId: "1"))
        XCTAssertTrue(vaultTimeoutService.unlockVaultHadUserInteraction)
        XCTAssertEqual(stateService.manuallyLockedAccounts["1"], false)

        // Existing pin is migrated to pin protected key envelope, bringing the SDK-managed
        // state bridge in sync for subsequent unlocks.
        XCTAssertEqual(clientService.mockCrypto.enrollPinWithEncryptedPinReceivedEncryptedPin, "encryptedPin")
        XCTAssertEqual(stateService.pinProtectedUserKeyEnvelopeValue["1"], "pinProtectedUserKeyEnvelope")
        XCTAssertEqual(stateService.encryptedPinByUserId["1"], "userKeyEncryptedPin")
        XCTAssertEqual(flightRecorder.logMessages, [
            "[Auth] Vault unlocked, method: PIN",
            "[Auth] Migrated from legacy PIN to PIN-protected user key envelope",
        ])
    }

    /// `unlockVaultWithPassword` restores the biometric key after a successful unlock when biometrics is enabled.
    func test_unlockVaultWithPassword_restoresBiometricKeyWhenEnabled() async throws {
        let account = Account.fixture(profile: .fixture(
            userDecryptionOptions: UserDecryptionOptions(
                hasMasterPassword: true,
                masterPasswordUnlock: .fixture(),
                keyConnectorOption: nil,
                trustedDeviceOption: nil,
            ),
        ))
        stateService.activeAccount = account
        stateService.accountCryptographicStates = [
            "1": .fixtureV2(),
        ]
        biometricsRepository.getBiometricUnlockStatusReturnValue = .available(.faceID, enabled: true)
        biometricsRepository.hasBiometricUnlockKeyReturnValue = false
        clientService.mockCrypto.getUserEncryptionKeyReturnValue = "ENC_KEY"

        try await subject.unlockVaultWithPassword(password: "password")

        XCTAssertTrue(biometricsRepository.restoreBiometricUnlockKeyCalled)
        XCTAssertEqual(biometricsRepository.restoreBiometricUnlockKeyReceivedArguments?.authKey, "ENC_KEY")
    }

    /// `unlockVaultWithPassword` skips key generation and restore when the biometric key already exists.
    func test_unlockVaultWithPassword_doesNotRestoreWhenBiometricKeyAlreadyExists() async throws {
        let account = Account.fixture(profile: .fixture(
            userDecryptionOptions: UserDecryptionOptions(
                hasMasterPassword: true,
                masterPasswordUnlock: .fixture(),
                keyConnectorOption: nil,
                trustedDeviceOption: nil,
            ),
        ))
        stateService.activeAccount = account
        stateService.accountCryptographicStates = [
            "1": .fixtureV2(),
        ]
        biometricsRepository.getBiometricUnlockStatusReturnValue = .available(.faceID, enabled: true)
        biometricsRepository.hasBiometricUnlockKeyReturnValue = true

        try await subject.unlockVaultWithPassword(password: "password")

        XCTAssertFalse(biometricsRepository.restoreBiometricUnlockKeyCalled)
        XCTAssertFalse(clientService.mockCrypto.getUserEncryptionKeyCalled)
    }

    /// `unlockVaultWithPassword` does not call restoreBiometricUnlockKey when biometrics is not enabled.
    func test_unlockVaultWithPassword_doesNotRestoreBiometricKeyWhenDisabled() async throws {
        let account = Account.fixture(profile: .fixture(
            userDecryptionOptions: UserDecryptionOptions(
                hasMasterPassword: true,
                masterPasswordUnlock: .fixture(),
                keyConnectorOption: nil,
                trustedDeviceOption: nil,
            ),
        ))
        stateService.activeAccount = account
        stateService.accountCryptographicStates = [
            "1": .fixtureV2(),
        ]
        biometricsRepository.getBiometricUnlockStatusReturnValue = .notAvailable

        try await subject.unlockVaultWithPassword(password: "password")

        XCTAssertFalse(biometricsRepository.restoreBiometricUnlockKeyCalled)
    }

    /// `unlockVaultWithPIN` restores the biometric key after a successful unlock when biometrics is enabled.
    func test_unlockVaultWithPIN_restoresBiometricKeyWhenEnabled() async throws {
        let account = Account.fixture()
        stateService.activeAccount = account
        stateService.accountCryptographicStates = [
            "1": .fixtureV2(),
        ]
        stateService.pinProtectedUserKeyEnvelopeValue[account.profile.userId] = "pinProtectedUserKeyEnvelope"
        biometricsRepository.getBiometricUnlockStatusReturnValue = .available(.faceID, enabled: true)
        biometricsRepository.hasBiometricUnlockKeyReturnValue = false
        clientService.mockCrypto.getUserEncryptionKeyReturnValue = "ENC_KEY"

        try await subject.unlockVaultWithPIN(pin: "1234")

        XCTAssertTrue(biometricsRepository.restoreBiometricUnlockKeyCalled)
        XCTAssertEqual(biometricsRepository.restoreBiometricUnlockKeyReceivedArguments?.authKey, "ENC_KEY")
    }

    /// `unlockVaultWithPIN` skips key generation and restore when the biometric key already exists.
    func test_unlockVaultWithPIN_doesNotRestoreWhenBiometricKeyAlreadyExists() async throws {
        let account = Account.fixture()
        stateService.activeAccount = account
        stateService.accountCryptographicStates = [
            "1": .fixtureV2(),
        ]
        stateService.pinProtectedUserKeyEnvelopeValue[account.profile.userId] = "pinProtectedUserKeyEnvelope"
        biometricsRepository.getBiometricUnlockStatusReturnValue = .available(.faceID, enabled: true)
        biometricsRepository.hasBiometricUnlockKeyReturnValue = true

        try await subject.unlockVaultWithPIN(pin: "1234")

        XCTAssertFalse(biometricsRepository.restoreBiometricUnlockKeyCalled)
        XCTAssertFalse(clientService.mockCrypto.getUserEncryptionKeyCalled)
    }

    /// `unlockVaultWithPIN(_:)` throws an error if there's no pin.
    func test_unlockVaultWithPIN_error() async throws {
        stateService.activeAccount = .fixture()
        await assertAsyncThrows(error: StateServiceError.noPinProtectedUserKey) {
            try await subject.unlockVaultWithPIN(pin: "123")
        }
    }

    /// `updateMasterPassword()` rethrows an error if an error occurs.
    func test_updateMasterPassword_error() async throws {
        clientService.mockCrypto.makeUpdatePasswordThrowableError = BitwardenTestError.example
        stateService.activeAccount = .fixtureWithMasterPasswordUnlock()

        await assertAsyncThrows(error: BitwardenTestError.example) {
            try await subject.updateMasterPassword(
                currentPassword: "PASSWORD",
                newPassword: "NEW_PASSWORD",
                passwordHint: "PASSWORD_HINT",
                reason: .weakMasterPasswordOnLogin,
            )
        }
    }

    /// `updateMasterPassword()` throws an error when the account's master password unlock data is
    /// missing.
    func test_updateMasterPassword_errorWhenMasterPasswordUnlockMissing() async throws {
        stateService.activeAccount = .fixture()

        await assertAsyncThrows(error: AuthError.missingMasterPasswordUnlockData) {
            try await subject.updateMasterPassword(
                currentPassword: "PASSWORD",
                newPassword: "NEW_PASSWORD",
                passwordHint: "PASSWORD_HINT",
                reason: .weakMasterPasswordOnLogin,
            )
        }
    }

    /// `updateMasterPassword()` uses the salt from the account's master password unlock data,
    /// when available, instead of the user's email.
    func test_updateMasterPassword_usesMasterPasswordUnlockSalt() async throws {
        client.result = .httpSuccess(testData: .emptyResponse)
        clientService.mockCrypto.makeUpdatePasswordReturnValue = UpdatePasswordResponse(
            passwordHash: "NEW_PASSWORD_HASH",
            newKey: "NEW_KEY",
        )
        stateService.activeAccount = .fixture(
            profile: .fixture(
                kdfIterations: 500_000,
                userDecryptionOptions: UserDecryptionOptions(
                    hasMasterPassword: true,
                    masterPasswordUnlock: .fixture(iterations: 600_000, salt: "UNLOCK_SALT"),
                    keyConnectorOption: nil,
                    trustedDeviceOption: nil,
                ),
            ),
        )
        stateService.forcePasswordResetReason["1"] = .adminForcePasswordReset

        try await subject.updateMasterPassword(
            currentPassword: "PASSWORD",
            newPassword: "NEW_PASSWORD",
            passwordHint: "PASSWORD_HINT",
            reason: .weakMasterPasswordOnLogin,
        )

        XCTAssertEqual(clientService.mockAuth.hashPasswordReceivedArguments?.email, "UNLOCK_SALT")
        XCTAssertEqual(clientService.mockAuth.hashPasswordReceivedArguments?.kdfParams, .pbkdf2(iterations: 600_000))

        XCTAssertEqual(client.requests.count, 1)
        let body = try XCTUnwrap(client.requests[0].body)
        let json = try XCTUnwrap(JSONSerialization.jsonObject(with: body) as? [String: Any])
        let authenticationData = try XCTUnwrap(json["authenticationData"] as? [String: Any])
        let authenticationKdf = try XCTUnwrap(authenticationData["kdf"] as? [String: Any])
        XCTAssertEqual(authenticationData["salt"] as? String, "UNLOCK_SALT")
        XCTAssertEqual(authenticationKdf["iterations"] as? Int, 600_000)
        let unlockData = try XCTUnwrap(json["unlockData"] as? [String: Any])
        let unlockKdf = try XCTUnwrap(unlockData["kdf"] as? [String: Any])
        XCTAssertEqual(unlockData["salt"] as? String, "UNLOCK_SALT")
        XCTAssertEqual(unlockKdf["iterations"] as? Int, 600_000)

        XCTAssertEqual(
            stateService.masterPasswordUnlockByUserId["1"],
            MasterPasswordUnlockResponseModel(
                kdf: KdfConfig(kdfType: .pbkdf2sha256, iterations: 600_000),
                masterKeyEncryptedUserKey: "NEW_KEY",
                salt: "UNLOCK_SALT",
            ),
        )
        XCTAssertTrue(errorReporter.errors.isEmpty)
    }

    /// `updateMasterPassword()` performs the API request to update the user's password.
    func test_updateMasterPassword_weakMasterPasswordOnLogin() async throws {
        client.result = .httpSuccess(testData: .emptyResponse)
        clientService.mockCrypto.makeUpdatePasswordReturnValue = UpdatePasswordResponse(
            passwordHash: "NEW_PASSWORD_HASH",
            newKey: "NEW_KEY",
        )
        stateService.activeAccount = .fixtureWithMasterPasswordUnlock()
        stateService.masterPasswordHashes["1"] = "MASTER_PASSWORD_HASH"
        stateService.forcePasswordResetReason["1"] = .adminForcePasswordReset

        try await subject.updateMasterPassword(
            currentPassword: "PASSWORD",
            newPassword: "NEW_PASSWORD",
            passwordHint: "PASSWORD_HINT",
            reason: .weakMasterPasswordOnLogin,
        )

        XCTAssertEqual(clientService.mockCrypto.makeUpdatePasswordReceivedNewPassword, "NEW_PASSWORD")

        XCTAssertEqual(client.requests.count, 1)
        XCTAssertNotNil(client.requests[0].body)
        XCTAssertEqual(client.requests[0].method, .post)
        XCTAssertEqual(client.requests[0].url.absoluteString, "https://example.com/api/accounts/password")

        XCTAssertEqual(stateService.masterPasswordHashes["1"], "NEW_PASSWORD_HASH")
        XCTAssertEqual(
            stateService.masterPasswordUnlockByUserId["1"],
            MasterPasswordUnlockResponseModel(
                kdf: KdfConfig(kdfType: .pbkdf2sha256, iterations: Constants.pbkdf2Iterations),
                masterKeyEncryptedUserKey: "NEW_KEY",
                salt: "SALT",
            ),
        )
        XCTAssertNil(stateService.forcePasswordResetReason["1"])
        XCTAssertTrue(errorReporter.errors.isEmpty)
    }

    /// `validatePassword(_:)` returns `true` if the master password matches the stored password hash.
    func test_validatePassword() async throws {
        stateService.activeAccount = .fixture(profile: .fixture(userId: "1"))
        stateService.masterPasswordHashes["1"] = "wxyz4321"
        clientService.mockAuth.validatePasswordReturnValue = true

        let isValid = try await subject.validatePassword("test1234")

        XCTAssertTrue(isValid)
        XCTAssertEqual(clientService.mockAuth.validatePasswordReceivedArguments?.password, "test1234")
        XCTAssertEqual(clientService.mockAuth.validatePasswordReceivedArguments?.passwordHash, "wxyz4321")
    }

    /// `validatePassword(_:)` validates the password with the user key and sets the master password
    /// hash if successful.
    func test_validatePassword_noPasswordHash() async throws {
        stateService.activeAccount = .fixture(
            profile: .fixture(
                userDecryptionOptions: UserDecryptionOptions(
                    hasMasterPassword: true,
                    masterPasswordUnlock: .fixture(masterKeyEncryptedUserKey: "KEY"),
                    keyConnectorOption: nil,
                    trustedDeviceOption: nil,
                ),
                userId: "1",
            ),
        )
        clientService.mockAuth.validatePasswordUserKeyReturnValue = "MASTER_PASSWORD_HASH"

        let isValid = try await subject.validatePassword("test1234")

        XCTAssertTrue(isValid)
        XCTAssertEqual(clientService.mockAuth.validatePasswordUserKeyReceivedArguments?.password, "test1234")
        XCTAssertEqual(clientService.mockAuth.validatePasswordUserKeyReceivedArguments?.encryptedUserKey, "KEY")
        XCTAssertEqual(stateService.masterPasswordHashes["1"], "MASTER_PASSWORD_HASH")
    }

    /// `validatePassword(_:)` returns `false` if validating the password with the user key fails.
    func test_validatePassword_noPasswordHash_invalidPassword() async throws {
        stateService.activeAccount = .fixture(
            profile: .fixture(
                userDecryptionOptions: UserDecryptionOptions(
                    hasMasterPassword: true,
                    masterPasswordUnlock: .fixture(masterKeyEncryptedUserKey: "KEY"),
                    keyConnectorOption: nil,
                    trustedDeviceOption: nil,
                ),
                userId: "1",
            ),
        )
        clientService.mockAuth.validatePasswordUserKeyThrowableError = BitwardenTestError.example

        let isValid = try await subject.validatePassword("not the password")

        XCTAssertFalse(isValid)
        XCTAssertEqual(clientService.mockAuth.validatePasswordUserKeyReceivedArguments?.password, "not the password")
        XCTAssertEqual(clientService.mockAuth.validatePasswordUserKeyReceivedArguments?.encryptedUserKey, "KEY")
        XCTAssertNil(stateService.masterPasswordHashes["1"])
    }

    /// `validatePassword(_:)` returns `false` if the master password doesn't match the stored password hash.
    func test_validatePassword_notValid() async throws {
        stateService.activeAccount = .fixture(profile: .fixture(userId: "1"))
        stateService.masterPasswordHashes["1"] = "wxyz4321"
        clientService.mockAuth.validatePasswordReturnValue = false

        let isValid = try await subject.validatePassword("not the password")

        XCTAssertFalse(isValid)
    }

    /// `validatePin(_:)` returns `true` if the pin is valid.
    func test_validatePin() async throws {
        let account = Account.fixture()
        stateService.activeAccount = account
        stateService.pinProtectedUserKeyEnvelopeValue[account.profile.userId] = "ENVELOPE"

        clientService.mockAuth.validatePinProtectedUserKeyEnvelopeReturnValue = true

        let isPinValid = try await subject.validatePin(pin: "123")

        XCTAssertTrue(isPinValid)
        XCTAssertEqual(
            clientService.mockAuth.validatePinProtectedUserKeyEnvelopeReceivedArguments?.pin,
            "123",
        )
        XCTAssertEqual(
            clientService.mockAuth.validatePinProtectedUserKeyEnvelopeReceivedArguments?.pinProtectedUserKeyEnvelope,
            "ENVELOPE",
        )
    }

    /// `validatePin(_:)` returns `false` if the pin is not valid.
    func test_validatePin_notValid() async throws {
        let account = Account.fixture()
        stateService.activeAccount = account
        stateService.pinProtectedUserKeyEnvelopeValue[account.profile.userId] = "ENVELOPE"

        clientService.mockAuth.validatePinProtectedUserKeyEnvelopeReturnValue = false

        let isPinValid = try await subject.validatePin(pin: "123")

        XCTAssertFalse(isPinValid)
    }

    /// `validatePin(_:)` validates via the SDK-managed PIN settings client when the
    /// `sdkManagedPinUnlock` feature flag is enabled.
    func test_validatePin_sdkManagedPinUnlock() async throws {
        configService.featureFlagsBool[.sdkManagedPinUnlock] = true
        stateService.activeAccount = .fixture()
        clientService.mockUserCryptoManagement.mockPinSettings.validatePinReturnValue = true

        let isPinValid = try await subject.validatePin(pin: "123")

        XCTAssertTrue(isPinValid)
        XCTAssertEqual(clientService.mockUserCryptoManagement.mockPinSettings.validatePinReceivedPin, "123")
        XCTAssertFalse(clientService.mockAuth.validatePinProtectedUserKeyEnvelopeCalled)
    }

    /// `validatePin(_:)` throws if the there is no active account.
    func test_validatePin_noActiveAccount() async throws {
        await assertAsyncThrows(error: StateServiceError.noActiveAccount) {
            _ = try await subject.validatePin(pin: "123")
        }
    }

    /// `validatePin(_:)` returns `false` if the there is no pin protected user key envelope.
    func test_validatePin_noPinProtectedUserKeyEnvelope() async throws {
        let account = Account.fixture()
        stateService.activeAccount = account

        let isPinValid = try await subject.validatePin(pin: "123")

        XCTAssertFalse(isPinValid)
    }

    /// `verifyOtp(_:)` makes an API request to verify an OTP code.
    func test_verifyOtp() async throws {
        client.result = .httpSuccess(testData: .emptyResponse)

        try await subject.verifyOtp("OTP")

        XCTAssertEqual(client.requests.count, 1)
        XCTAssertNotNil(client.requests[0].body)
        XCTAssertEqual(client.requests[0].method, .post)
        XCTAssertEqual(client.requests[0].url.absoluteString, "https://example.com/api/accounts/verify-otp")
    }

    // MARK: Helpers

    /// Builds a `ServerConfig` with `enableUserSessionKeySharing` set to the given value.
    private func makeServerConfig(flagValue: Bool) -> ServerConfig {
        ServerConfig(
            date: Date(),
            responseModel: ConfigResponseModel(
                communication: nil,
                environment: nil,
                featureStates: [FeatureFlag.enableUserSessionKeySharing.rawValue: .bool(flagValue)],
                gitHash: nil,
                server: nil,
                settings: nil,
                version: "2024.4.0",
            ),
        )
    }
} // swiftlint:disable:this file_length
