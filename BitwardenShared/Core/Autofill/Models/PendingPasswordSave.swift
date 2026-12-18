// MARK: - PendingPasswordSave

/// A generated password that was filled into a form that hasn't been submitted yet.
///
/// The system sends a save-password request when a generated password is filled into a form, and
/// generally follows it with another request from the same form session when the form is submitted.
/// The password is kept as pending until then, so the submit request can save it to the right login
/// instead of adding another one.
///
struct PendingPasswordSave: Codable, Equatable {
    // MARK: Types

    /// What the pending password belongs to.
    enum Kind: String, Codable, Equatable {
        /// A login that was added for the generated password, since no existing login matched.
        case addedLogin

        /// An existing login whose password the form is changing. The login isn't changed until
        /// the form is submitted.
        case existingLogin
    }

    // MARK: Properties

    /// The identifier of the login the pending password belongs to.
    let cipherId: String

    /// What the pending password belongs to.
    let kind: Kind

    /// The generated password.
    let password: String

    /// The identifier of the form session the generated password was filled into.
    let sessionId: String
}
