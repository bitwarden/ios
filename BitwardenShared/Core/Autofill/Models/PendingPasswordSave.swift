// MARK: - PendingPasswordSave

/// The login a generated password belongs to, while the form it was filled into hasn't been
/// submitted yet.
///
/// The system sends a save-password request when a generated password is filled into a form, and
/// generally follows it with another request from the same form session when the form is submitted.
/// The login is kept as pending until then, so the submit request saves the password to it instead
/// of adding another login. The password itself isn't kept: the submit request carries it.
///
struct PendingPasswordSave: Codable, Equatable {
    // MARK: Types

    /// What the pending login is.
    enum Kind: String, Codable, Equatable {
        /// A login that was added for the generated password, since no existing login matched.
        case addedLogin

        /// An existing login whose password the form is changing. The login isn't changed until
        /// the form is submitted.
        case existingLogin
    }

    // MARK: Properties

    /// The identifier of the pending login.
    let cipherId: String

    /// What the pending login is.
    let kind: Kind

    /// The identifier of the form session the generated password was filled into.
    let sessionId: String
}
