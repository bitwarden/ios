// MARK: - DefaultItemOwnershipStateService

/// A service that provides state management functionality for client-local default item
/// organization and collection preferences.
///
/// Both values are scoped per user, are preserved across soft (vault-timeout) logout, and are
/// cleared on hard (user-initiated) logout and account deletion.
///
protocol DefaultItemOwnershipStateService { // sourcery: AutoMockable
    /// Gets the default item collection ID for an account.
    ///
    /// This value is preserved across soft logout and cleared on hard logout and account deletion.
    ///
    /// - Parameter userId: The user ID of the account. Defaults to the active account if `nil`.
    /// - Returns: The default item collection ID, or `nil` if none is set.
    ///
    func getDefaultItemCollectionId(userId: String?) async throws -> String?

    /// Gets the default item organization ID for an account.
    ///
    /// This value is preserved across soft logout and cleared on hard logout and account deletion.
    ///
    /// - Parameter userId: The user ID of the account. Defaults to the active account if `nil`.
    /// - Returns: The default item organization ID, or `nil` if none is set.
    ///
    func getDefaultItemOrganizationId(userId: String?) async throws -> String?

    /// Sets the default item collection ID for an account.
    ///
    /// Ignores non-nil values (and clears any stale collection ID) when no default organization
    /// is set. This value is preserved across soft logout and cleared on hard logout and account
    /// deletion.
    ///
    /// - Parameters:
    ///   - collectionId: The default item collection ID, or `nil` to clear it.
    ///   - userId: The user ID of the account. Defaults to the active account if `nil`.
    ///
    func setDefaultItemCollectionId(_ collectionId: String?, userId: String?) async throws

    /// Sets the default item organization ID for an account. When the organization ID is cleared or
    /// changes from the previously stored value, the default item collection ID is also cleared.
    ///
    /// This value is preserved across soft logout and cleared on hard logout and account deletion.
    ///
    /// - Parameters:
    ///   - organizationId: The default item organization ID, or `nil` to clear it.
    ///   - userId: The user ID of the account. Defaults to the active account if `nil`.
    ///
    func setDefaultItemOrganizationId(_ organizationId: String?, userId: String?) async throws
}

// MARK: - DefaultItemOwnershipStateService Convenience Methods

extension DefaultItemOwnershipStateService {
    /// Gets the default item collection ID for the active account.
    ///
    /// - Returns: The default item collection ID, or `nil` if none is set.
    ///
    func getDefaultItemCollectionId() async throws -> String? {
        try await getDefaultItemCollectionId(userId: nil)
    }

    /// Gets the default item organization ID for the active account.
    ///
    /// - Returns: The default item organization ID, or `nil` if none is set.
    ///
    func getDefaultItemOrganizationId() async throws -> String? {
        try await getDefaultItemOrganizationId(userId: nil)
    }

    /// Sets the default item collection ID for the active account.
    ///
    /// Ignores non-nil values (and clears any stale collection ID) when no default organization
    /// is set.
    ///
    /// - Parameter collectionId: The default item collection ID, or `nil` to clear it.
    ///
    func setDefaultItemCollectionId(_ collectionId: String?) async throws {
        try await setDefaultItemCollectionId(collectionId, userId: nil)
    }

    /// Sets the default item organization ID for the active account. When the organization ID is
    /// cleared or changes from the previously stored value, the default item collection ID is also
    /// cleared.
    ///
    /// - Parameter organizationId: The default item organization ID, or `nil` to clear it.
    ///
    func setDefaultItemOrganizationId(_ organizationId: String?) async throws {
        try await setDefaultItemOrganizationId(organizationId, userId: nil)
    }
}
