import BitwardenKit
import BitwardenKitMocks
import TestHelpers
import XCTest

@testable import BitwardenShared
@testable import BitwardenSharedMocks

@MainActor
class ChangeKdfServiceTests: BitwardenTestCase {
    // MARK: Properties

    var accountAPIService: AccountAPIService!
    var client: MockHTTPClient!
    var clientService: MockClientService!
    var errorReporter: MockErrorReporter!
    var flightRecorder: MockFlightRecorder!
    var stateService: MockStateService!
    var subject: ChangeKdfService!
    var syncService: MockSyncService!

    let accountIterationsBelowMin = Account.fixture(profile: .fixture(kdfIterations: 599_999, kdfType: .pbkdf2sha256))
    let accountIterationsAtMin = Account.fixture(profile: .fixture(kdfIterations: 600_000, kdfType: .pbkdf2sha256))
    let accountIterationsAboveMin = Account.fixture(profile: .fixture(kdfIterations: 600_001, kdfType: .pbkdf2sha256))

    // MARK: Setup & Teardown

    override func setUp() {
        super.setUp()

        client = MockHTTPClient()
        accountAPIService = APIService(client: client)
        clientService = MockClientService()
        errorReporter = MockErrorReporter()
        flightRecorder = MockFlightRecorder()
        stateService = MockStateService()
        syncService = MockSyncService()

        subject = DefaultChangeKdfService(
            accountAPIService: accountAPIService,
            clientService: clientService,
            errorReporter: errorReporter,
            flightRecorder: flightRecorder,
            stateService: stateService,
            syncService: syncService,
        )
    }

    override func tearDown() async throws {
        try await super.tearDown()

        accountAPIService = nil
        client = nil
        clientService = nil
        errorReporter = nil
        flightRecorder = nil
        stateService = nil
        subject = nil
        syncService = nil
    }

    // MARK: Tests

    /// `needsKdfUpdateToMinimums()` returns false if the account needs an update, but after syncing
    /// the account has already been updated.
    func test_needsKdfUpdateToMinimums_false_afterSync() async {
        stateService.activeAccount = accountIterationsBelowMin
        syncService.fetchSyncHandler = { [weak self] in
            guard let self else { return }
            stateService.activeAccount = accountIterationsAboveMin
        }

        let needsUpdate = await subject.needsKdfUpdateToMinimums()
        XCTAssertFalse(needsUpdate)
        XCTAssertTrue(syncService.didFetchSync)
        XCTAssertEqual(syncService.fetchSyncForceSync, true)
    }

    /// `needsKdfUpdateToMinimums()` returns false and logs an error if one occurs.
    func test_needsKdfUpdateToMinimums_false_error() async {
        let needsUpdate = await subject.needsKdfUpdateToMinimums()
        XCTAssertFalse(needsUpdate)
        XCTAssertEqual(errorReporter.errors as? [StateServiceError], [.noActiveAccount])
    }

    /// `needsKdfUpdateToMinimums()` returns false if the account doesn't have a master password.
    func test_needsKdfUpdateToMinimums_false_noMasterPassword() async {
        stateService.activeAccount = accountIterationsBelowMin
        stateService.userHasMasterPassword["1"] = false

        let needsUpdate = await subject.needsKdfUpdateToMinimums()
        XCTAssertFalse(needsUpdate)
    }

    /// `needsKdfUpdateToMinimums()` returns false if the account doesn't use PBKDF2.
    func test_needsKdfUpdateToMinimums_false_notUsingPbkdf2() async {
        stateService.activeAccount = .fixture(profile: .fixture(kdfIterations: 1, kdfType: .argon2id))

        let needsUpdate = await subject.needsKdfUpdateToMinimums()
        XCTAssertFalse(needsUpdate)
    }

    /// `needsKdfUpdateToMinimums()` returns false if the account uses PBKDF2 with iterations above
    /// the minimum.
    func test_needsKdfUpdateToMinimums_false_iterationsAboveMinimum() async {
        stateService.activeAccount = accountIterationsAboveMin

        let needsUpdate = await subject.needsKdfUpdateToMinimums()
        XCTAssertFalse(needsUpdate)
    }

    /// `needsKdfUpdateToMinimums()` returns false if the account uses PBKDF2 with iterations at the
    /// minimum.
    func test_needsKdfUpdateToMinimums_false_iterationsAtMinimum() async {
        stateService.activeAccount = accountIterationsAtMin

        let needsUpdate = await subject.needsKdfUpdateToMinimums()
        XCTAssertFalse(needsUpdate)
    }

    /// `needsKdfUpdateToMinimums()` returns true if the feature flag is on and the account uses
    /// PBKDF2 with iterations below the minimum.
    func test_needsKdfUpdateToMinimums_true() async {
        stateService.activeAccount = accountIterationsBelowMin

        let needsUpdate = await subject.needsKdfUpdateToMinimums()
        XCTAssertTrue(needsUpdate)
        XCTAssertTrue(syncService.didFetchSync)
        XCTAssertEqual(syncService.fetchSyncForceSync, true)
    }

    /// `updateKdfToMinimums(password:)` updates the user's KDF settings.
    func test_updateKdfToMinimums() async throws {
        client.result = .httpSuccess(testData: .emptyResponse)
        clientService.mockCrypto.makeUpdateKdfReturnValue = .fixture()
        stateService.activeAccount = accountIterationsBelowMin

        try await subject.updateKdfToMinimums(password: "password123!")

        XCTAssertEqual(clientService.mockCrypto.makeUpdateKdfReceivedArguments?.kdf, .pbkdf2(iterations: 600_000))
        XCTAssertEqual(clientService.mockCrypto.makeUpdateKdfReceivedArguments?.password, "password123!")

        XCTAssertEqual(stateService.setAccountKdfByUserId["1"], .defaultKdfConfig)
        XCTAssertEqual(
            stateService.masterPasswordUnlockByUserId["1"],
            MasterPasswordUnlockResponseModel(
                containedKeyId: "0123456789abcdef0123456789abcdef",
                kdf: KdfConfig(kdfType: .pbkdf2sha256, iterations: 600_000),
                masterKeyEncryptedUserKey: "MASTER_KEY_WRAPPED_USER_KEY",
                salt: "UNLOCK_SALT",
            ),
        )

        XCTAssertEqual(client.requests.count, 1)
        XCTAssertNotNil(client.requests[0].body)
        XCTAssertEqual(client.requests[0].method, .post)
        XCTAssertEqual(client.requests[0].url.absoluteString, "https://example.com/api/accounts/kdf")
    }

    /// `updateKdfToMinimums(password:)` throws an error if there's no active account.
    func test_updateKdfToMinimums_error_noActiveAccount() async throws {
        await assertAsyncThrows(error: StateServiceError.noActiveAccount) {
            try await subject.updateKdfToMinimums(password: "password123!")
        }
    }

    /// `updateKdfToMinimums(password:)` logs an error and throws it if updating the KDF fails.
    func test_updateKdfToMinimums_error_updateKdfError() async throws {
        clientService.mockCrypto.makeUpdateKdfThrowableError = BitwardenTestError.example
        stateService.activeAccount = accountIterationsBelowMin

        await assertAsyncThrows(error: BitwardenTestError.example) {
            try await subject.updateKdfToMinimums(password: "password123!")
        }

        let nsError = try XCTUnwrap(errorReporter.errors.last as? NSError)
        XCTAssertEqual(nsError.domain, "General Error: Force Update KDF Error")
        XCTAssertEqual(
            nsError.userInfo["ErrorMessage"] as? String,
            """
            Unable to update KDF settings \
            (KdfConfig(kdfType: BitwardenShared.KdfType.pbkdf2sha256, iterations: 599999, \
            memory: nil, parallelism: nil)
            """,
        )
        XCTAssertTrue(client.requests.isEmpty)
    }

    /// `updateKdfToMinimumsIfNeeded(password:)` doesn't update the user's KDF settings if the
    /// iterations are above the minimum.
    func test_updateKdfToMinimumsIfNeeded_iterationsAboveMinimum() async throws {
        stateService.activeAccount = accountIterationsAboveMin

        try await subject.updateKdfToMinimumsIfNeeded(password: "password123!")

        XCTAssertNil(clientService.mockCrypto.makeUpdateKdfReceivedArguments?.kdf)
        XCTAssertTrue(client.requests.isEmpty)
    }

    /// `updateKdfToMinimumsIfNeeded(password:)` updates the user's KDF settings if the
    /// iterations are below the minimum.
    func test_updateKdfToMinimumsIfNeeded_iterationsBelowMinimum() async throws {
        client.result = .httpSuccess(testData: .emptyResponse)
        clientService.mockCrypto.makeUpdateKdfReturnValue = .fixture()
        stateService.activeAccount = accountIterationsBelowMin

        try await subject.updateKdfToMinimumsIfNeeded(password: "password123!")

        XCTAssertEqual(clientService.mockCrypto.makeUpdateKdfReceivedArguments?.kdf, .pbkdf2(iterations: 600_000))
        XCTAssertEqual(clientService.mockCrypto.makeUpdateKdfReceivedArguments?.password, "password123!")
        XCTAssertEqual(stateService.setAccountKdfByUserId["1"], KdfConfig.defaultKdfConfig)

        XCTAssertEqual(client.requests.count, 1)
        XCTAssertNotNil(client.requests[0].body)
        XCTAssertEqual(client.requests[0].method, .post)
        XCTAssertEqual(client.requests[0].url.absoluteString, "https://example.com/api/accounts/kdf")
        XCTAssertEqual(flightRecorder.logMessages, ["[Auth] Upgraded user's KDF to minimums"])
    }
}
