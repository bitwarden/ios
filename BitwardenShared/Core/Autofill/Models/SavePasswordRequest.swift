import AuthenticationServices

// MARK: - SavePasswordRequest

/// A request from the system to save a password credential, such as when the user changes a
/// password in Safari.
///
struct SavePasswordRequest: Equatable {
    // MARK: Types

    /// The event that triggered the request (see `ASSavePasswordRequest.Event`).
    enum Event: Equatable {
        /// A form with the credential was submitted or removed from the screen without the user
        /// confirming the save. Updated credentials shouldn't be saved without asking the user.
        case formDidDisappear

        /// A generated password was filled into a form that hasn't been submitted yet. The user
        /// can't be asked anything, since changes can't be sent back to the form.
        case generatedPasswordFilled

        /// The user confirmed saving the credential, so new or updated credentials are saved.
        case userInitiated
    }

    // MARK: Properties

    /// The event that triggered the request.
    let event: Event

    /// The password to save.
    let password: String

    /// The identifier of the form session the request was sent from. Requests from the same form
    /// share it.
    let sessionId: String

    /// A display name for the credential, if the system provides one.
    let title: String?

    /// The URI of the service the credential is for.
    let uri: String

    /// The username to save, which is empty if the form doesn't include one.
    let username: String
}

extension SavePasswordRequest {
    /// Initializes a `SavePasswordRequest` from the system's `ASSavePasswordRequest`.
    ///
    /// - Parameter request: The system's save-password request.
    ///
    @available(iOS 26.2, iOSApplicationExtension 26.2, *)
    init(request: ASSavePasswordRequest) {
        let event: Event = switch request.event {
        case .formDidDisappear: .formDidDisappear
        case .generatedPasswordFilled: .generatedPasswordFilled
        case .userInitiated: .userInitiated
        // An unknown event is treated as a form that disappeared, so updated credentials aren't
        // saved without asking the user.
        @unknown default: .formDidDisappear
        }
        self.init(
            event: event,
            password: request.credential.password,
            sessionId: request.sessionID,
            title: request.title,
            uri: request.serviceIdentifier.normalizedURI,
            username: request.credential.user,
        )
    }
}
