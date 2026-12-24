import BitwardenKit
import BitwardenKitMocks
import BitwardenSdk
import TestHelpers
import XCTest

@testable import TestHarnessShared

// MARK: - ClientServiceTests

/// Tests for `DefaultClientService`. These exercise the real, local-only `BitwardenSdk` client,
/// since the service's job is bootstrapping it for the synthetic identity.
///
class ClientServiceTests: BitwardenTestCase {
    // MARK: Properties

    var cipherStorageService: MockCipherStorageService!
    var keychainServiceFacade: MockKeychainServiceFacade!
    var setIdentityCount = 0
    var storedIdentity: String?
    var subject: DefaultClientService!

    // MARK: Setup & Teardown

    override func setUp() {
        super.setUp()
        cipherStorageService = MockCipherStorageService()
        cipherStorageService.loadCiphersReturnValue = []
        keychainServiceFacade = MockKeychainServiceFacade()
        setIdentityCount = 0
        storedIdentity = nil
        keychainServiceFacade.getValueClosure = { [weak self] item in
            guard let storedIdentity = self?.storedIdentity else { throw KeychainServiceError.keyNotFound(item) }
            return storedIdentity
        }
        keychainServiceFacade.setValueClosure = { [weak self] value, _ in
            self?.storedIdentity = value
            self?.setIdentityCount += 1
        }
        subject = makeSubject()
    }

    override func tearDown() {
        super.tearDown()
        cipherStorageService = nil
        keychainServiceFacade = nil
        storedIdentity = nil
        subject = nil
    }

    // MARK: Tests

    /// `vault()` creates and persists a synthetic identity when none exists yet, and discards any
    /// persisted ciphers, since they can't be decrypted with the new identity's key.
    func test_vault_noIdentity_createsIdentityAndClearsCiphers() async throws {
        _ = try await subject.vault()

        XCTAssertEqual(setIdentityCount, 1)
        XCTAssertNotNil(storedIdentity)
        XCTAssertEqual(cipherStorageService.saveReceivedCiphers, [])
    }

    /// `vault()` reuses the identity persisted by a previous launch rather than creating a new one,
    /// and leaves the persisted ciphers alone.
    func test_vault_existingIdentity_reusesIdentity() async throws {
        _ = try await subject.vault()
        let saveCallsCount = cipherStorageService.saveCallsCount

        _ = try await makeSubject().vault()

        XCTAssertEqual(setIdentityCount, 1)
        XCTAssertEqual(cipherStorageService.saveCallsCount, saveCallsCount)
    }

    /// Concurrent first calls share a single bootstrap, so only one identity is created.
    func test_platformAndVault_concurrentFirstCalls_createIdentityOnce() async throws {
        async let platform = subject.platform()
        async let vault = subject.vault()
        _ = try await (platform, vault)

        XCTAssertEqual(setIdentityCount, 1)
    }

    /// When reading the persisted identity fails for any reason other than it not existing, such
    /// as a locked device, the error is surfaced rather than treated as "not found". The identity
    /// isn't overwritten and previously stored passkeys survive.
    func test_vault_identityReadFails_throwsAndKeepsCiphers() async throws {
        keychainServiceFacade.getValueClosure = { _ in
            throw KeychainServiceError.osStatusError(errSecInteractionNotAllowed)
        }

        await assertAsyncThrows(error: KeychainServiceError.osStatusError(errSecInteractionNotAllowed)) {
            _ = try await subject.vault()
        }
        XCTAssertEqual(setIdentityCount, 0)
        XCTAssertFalse(cipherStorageService.saveCalled)
    }

    /// After a failed bootstrap, a later call retries rather than returning the cached failure.
    func test_vault_afterFailure_retries() async throws {
        keychainServiceFacade.getValueClosure = { _ in
            throw KeychainServiceError.osStatusError(errSecInteractionNotAllowed)
        }
        await assertAsyncThrows {
            _ = try await subject.vault()
        }

        keychainServiceFacade.getValueClosure = { item in throw KeychainServiceError.keyNotFound(item) }
        _ = try await subject.vault()

        XCTAssertEqual(setIdentityCount, 1)
    }

    // MARK: Private

    /// Builds a new `DefaultClientService` sharing this test's keychain and cipher storage, to
    /// simulate a fresh instance picking up state from a previous app launch.
    private func makeSubject() -> DefaultClientService {
        DefaultClientService(
            cipherStorageService: cipherStorageService,
            keychainServiceFacade: keychainServiceFacade,
        )
    }
}
