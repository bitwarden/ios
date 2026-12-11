import BitwardenKit
import BitwardenSdk
import Foundation
import OSLog

// MARK: - CipherStorageService

/// A service that locally persists the SDK-encrypted `Cipher`s created by the SDK-backed passkey
/// scenarios, so they survive app relaunches.
///
protocol CipherStorageService: AnyObject { // sourcery: AutoMockable
    /// Loads the persisted ciphers, if any.
    ///
    /// - Returns: The persisted ciphers, in the order they were saved. Empty if none are stored.
    ///
    func loadCiphers() -> [Cipher]

    /// Persists the given ciphers, replacing whatever was previously stored.
    ///
    /// - Parameter ciphers: The full list of ciphers to persist.
    ///
    func save(ciphers: [Cipher])
}

// MARK: - DefaultCipherStorageService

/// The default `CipherStorageService` implementation, backed by `UserDefaults`. This is safe
/// to store outside the keychain because every sensitive field is already SDK ciphertext —
/// useless without the synthetic identity's key, which is kept in the keychain (see
/// `SyntheticIdentity`).
///
final class DefaultCipherStorageService: CipherStorageService {
    // MARK: Private Properties

    /// The `UserDefaults` key under which the persisted ciphers are stored.
    private static let storageKey = "thPreferencesStorage:passkeyStoredCiphers"

    /// The `UserDefaults` instance used for persistence.
    private let userDefaults: UserDefaults

    // MARK: Initialization

    /// Initializes a `DefaultCipherStorageService`.
    ///
    /// - Parameter userDefaults: The `UserDefaults` instance used for persistence.
    ///
    init(userDefaults: UserDefaults = .standard) {
        self.userDefaults = userDefaults
    }

    // MARK: Methods

    func loadCiphers() -> [Cipher] {
        guard let data = userDefaults.data(forKey: Self.storageKey) else { return [] }
        do {
            return try JSONDecoder().decode([StoredCipher].self, from: data).map(\.cipher)
        } catch {
            Logger.application.error("Failed to decode persisted passkey ciphers: \(error)")
            return []
        }
    }

    func save(ciphers: [Cipher]) {
        let storedCiphers = ciphers.compactMap(StoredCipher.init(cipher:))
        do {
            let data = try JSONEncoder().encode(storedCiphers)
            userDefaults.set(data, forKey: Self.storageKey)
        } catch {
            Logger.application.error("Failed to encode passkey ciphers for persistence: \(error)")
        }
    }
}
