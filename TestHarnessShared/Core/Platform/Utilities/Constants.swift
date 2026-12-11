import BitwardenKit

// MARK: - Constants

/// Constant values reused throughout the TestHarness app.
///
extension Constants {
    // MARK: Static Properties

    /// The email address used as the synthetic passkey identity's KDF salt. The identity is a
    /// throwaway, local-only account, so this never reaches a server.
    static let syntheticIdentityEmail = "sdk-passkey-playground@bitwarden.com"

    /// The number of PBKDF2 iterations used to derive the synthetic passkey identity's keys.
    static let syntheticIdentityKdfIterations: UInt32 = 600_000
}
