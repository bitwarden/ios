import BitwardenKit
import BitwardenKitMocks
import Foundation
import Testing

@testable import BitwardenShared

// MARK: - PendingPasswordSaveKeychainRepositoryTests

struct PendingPasswordSaveKeychainRepositoryTests {
    // MARK: Properties

    let keychainServiceFacade: MockKeychainServiceFacade
    let pendingPasswordSave = PendingPasswordSave(
        cipherId: "1",
        kind: .existingLogin,
        password: "new",
        sessionId: "session",
    )
    let subject: DefaultKeychainRepository

    // MARK: Setup

    init() {
        keychainServiceFacade = MockKeychainServiceFacade()
        subject = DefaultKeychainRepository(
            keychainService: MockKeychainService(),
            keychainServiceFacade: keychainServiceFacade,
        )
    }

    // MARK: Tests - getPendingPasswordSave

    /// `getPendingPasswordSave(userId:)` returns the pending password save decoded from the keychain.
    @Test
    func getPendingPasswordSave() async throws {
        let jsonData = try JSONEncoder.defaultEncoder.encode(pendingPasswordSave)
        keychainServiceFacade.getValueReturnValue = String(data: jsonData, encoding: .utf8)

        let result = try await subject.getPendingPasswordSave(userId: "1")

        #expect(result == pendingPasswordSave)
        #expect(
            keychainServiceFacade.getValueReceivedArguments?.item.unformattedKey
                == BitwardenKeychainItem.pendingPasswordSave(userId: "1").unformattedKey,
        )
    }

    /// `getPendingPasswordSave(userId:)` returns `nil` when there isn't a pending password save.
    @Test
    func getPendingPasswordSave_notFound() async throws {
        let errors = [
            KeychainServiceError.osStatusError(errSecItemNotFound),
            KeychainServiceError.keyNotFound(BitwardenKeychainItem.pendingPasswordSave(userId: "1")),
        ]
        for error in errors {
            keychainServiceFacade.getValueThrowableError = error

            let result = try await subject.getPendingPasswordSave(userId: "1")

            #expect(result == nil)
        }
    }

    /// `getPendingPasswordSave(userId:)` rethrows other errors.
    @Test
    func getPendingPasswordSave_error() async {
        let error = KeychainServiceError.osStatusError(-1)
        keychainServiceFacade.getValueThrowableError = error

        await #expect(throws: error) {
            _ = try await subject.getPendingPasswordSave(userId: "1")
        }
    }

    // MARK: Tests - setPendingPasswordSave

    /// `setPendingPasswordSave(_:userId:)` stores the pending password save in the keychain.
    @Test
    func setPendingPasswordSave() async throws {
        try await subject.setPendingPasswordSave(pendingPasswordSave, userId: "1")

        let storedValue = try #require(keychainServiceFacade.setValueReceivedArguments?.value)
        let decoded = try JSONDecoder.defaultDecoder.decode(PendingPasswordSave.self, from: Data(storedValue.utf8))
        #expect(decoded == pendingPasswordSave)
        #expect(
            keychainServiceFacade.setValueReceivedArguments?.item.unformattedKey
                == BitwardenKeychainItem.pendingPasswordSave(userId: "1").unformattedKey,
        )
    }

    /// `setPendingPasswordSave(_:userId:)` with `nil` deletes the pending password save, and doesn't
    /// throw when there isn't one.
    @Test
    func setPendingPasswordSave_nil() async throws {
        keychainServiceFacade.deleteValueThrowableError = KeychainServiceError.osStatusError(errSecItemNotFound)

        try await subject.setPendingPasswordSave(nil, userId: "1")

        #expect(
            keychainServiceFacade.deleteValueReceivedItem?.unformattedKey
                == BitwardenKeychainItem.pendingPasswordSave(userId: "1").unformattedKey,
        )
    }

    /// `setPendingPasswordSave(_:userId:)` rethrows other errors deleting the pending password save.
    @Test
    func setPendingPasswordSave_nil_error() async {
        let error = KeychainServiceError.osStatusError(-1)
        keychainServiceFacade.deleteValueThrowableError = error

        await #expect(throws: error) {
            try await subject.setPendingPasswordSave(nil, userId: "1")
        }
    }
}
