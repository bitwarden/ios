import BitwardenKit
import Foundation

// MARK: - PendingPasswordSaveKeychainRepository

/// A repository that provides access to the pending password save in the keychain, since it holds
/// a password.
///
protocol PendingPasswordSaveKeychainRepository { // sourcery: AutoMockable
    /// Gets a user's pending password save.
    ///
    /// - Parameter userId: The user ID associated with the pending password save.
    /// - Returns: The pending password save, or `nil` if there isn't one.
    ///
    func getPendingPasswordSave(userId: String) async throws -> PendingPasswordSave?

    /// Sets a user's pending password save.
    ///
    /// - Parameters:
    ///   - pendingPasswordSave: The pending password save, or `nil` to remove it.
    ///   - userId: The user ID associated with the pending password save.
    ///
    func setPendingPasswordSave(_ pendingPasswordSave: PendingPasswordSave?, userId: String) async throws
}

// MARK: - DefaultKeychainRepository

extension DefaultKeychainRepository: PendingPasswordSaveKeychainRepository {
    func getPendingPasswordSave(userId: String) async throws -> PendingPasswordSave? {
        do {
            return try await keychainServiceFacade.getValue(
                for: BitwardenKeychainItem.pendingPasswordSave(userId: userId),
            )
        } catch KeychainServiceError.osStatusError(errSecItemNotFound), KeychainServiceError.keyNotFound {
            return nil
        }
    }

    func setPendingPasswordSave(_ pendingPasswordSave: PendingPasswordSave?, userId: String) async throws {
        let item = BitwardenKeychainItem.pendingPasswordSave(userId: userId)
        guard let pendingPasswordSave else {
            do {
                try await keychainServiceFacade.deleteValue(for: item)
            } catch KeychainServiceError.osStatusError(errSecItemNotFound) {
                // There's no pending password save to remove.
            }
            return
        }
        try await keychainServiceFacade.setValue(pendingPasswordSave, for: item)
    }
}
