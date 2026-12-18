// MARK: - SavePasswordStateService

/// A service that provides state management functionality for save-password requests from the
/// AutoFill extension.
///
protocol SavePasswordStateService { // sourcery: AutoMockable
    /// Gets the login a generated password belongs to, while the form it was filled into hasn't been
    /// submitted yet.
    ///
    /// - Parameter userId: The user ID associated with the pending password save. Defaults to the
    ///   active account if `nil`.
    /// - Returns: The pending password save, or `nil` if there isn't one.
    ///
    func getPendingPasswordSave(userId: String?) async throws -> PendingPasswordSave?

    /// Sets the login a generated password belongs to, while the form it was filled into hasn't been
    /// submitted yet.
    ///
    /// - Parameters:
    ///   - pendingPasswordSave: The pending password save, or `nil` to remove it.
    ///   - userId: The user ID associated with the pending password save. Defaults to the active
    ///     account if `nil`.
    ///
    func setPendingPasswordSave(_ pendingPasswordSave: PendingPasswordSave?, userId: String?) async throws
}
