import BitwardenKit

// MARK: - Constants

/// Constant values reused throughout the TestHarness app.
///
extension Constants {
    // MARK: Static Properties

    /// The prefix applied to keychain item keys, so the TestHarness's items don't collide with
    /// other apps sharing the same access group.
    static let keychainStorageKeyPrefix = "thKeychainStorage"

    /// The server URL the SDK client is configured with. The `.invalid` top-level domain can never
    /// resolve (RFC 6761), so any SDK call that unexpectedly tries to reach a server fails instead
    /// of contacting production Bitwarden servers. The TestHarness only uses local-only SDK
    /// operations.
    static let sdkUnreachableServerURL = "https://test-harness.invalid"

    /// The email address used as the synthetic passkey identity's KDF salt. The identity is a
    /// throwaway, local-only account, so this never reaches a server.
    static let syntheticIdentityEmail = "sdk-passkey-playground@bitwarden.com"

    /// The number of PBKDF2 iterations used to derive the synthetic passkey identity's keys.
    static let syntheticIdentityKdfIterations: UInt32 = 600_000
}
