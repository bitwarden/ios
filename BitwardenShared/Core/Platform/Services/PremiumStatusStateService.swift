// MARK: - PremiumStatusStateService

/// A service that provides state management functionality around an account's Premium status.
///
protocol PremiumStatusStateService { // sourcery: AutoMockable
    /// Gets whether an account has Premium personally (i.e. Premium that the user purchased
    /// themselves), as stored with the account.
    ///
    /// - Parameters:
    ///   - userId: The user ID of the account to check. Defaults to the active account if `nil`.
    /// - Returns: Whether the account has Premium personally.
    ///
    func getHasPremiumPersonally(userId: String?) async throws -> Bool
}
