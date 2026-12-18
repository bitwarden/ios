import BitwardenSdk

// MARK: - SavePasswordCredentialResult

/// The result of handling a save-password request from the AutoFill extension.
///
public enum SavePasswordCredentialResult: Equatable {
    /// The request was handled and can be completed.
    case completed

    /// A new login should be added, after the user confirms it in the add item screen.
    case needsAddConfirmation

    /// An existing login should be updated with the request's password, after the user confirms it
    /// in the edit item screen.
    ///
    /// - Parameter cipher: The existing login, with the request's password applied.
    ///
    case needsUpdateConfirmation(CipherView)
}
