import BitwardenKit
import BitwardenSdk

// MARK: - SavePasswordRepository

/// A repository that saves password credentials from the system's save-password requests, such as
/// when the user changes a password in Safari.
///
protocol SavePasswordRepository: AnyObject { // sourcery: AutoMockable
    /// Handles a save-password request following Apple's guidance for its event, so that saving a
    /// password the user changed or generated doesn't add duplicate logins:
    ///
    /// - A `.generatedPasswordFilled` request is saved without asking the user. New credentials are
    ///   added as a login that's kept as pending for the form session. Otherwise the existing login
    ///   isn't changed until the form is submitted.
    /// - A `.userInitiated` request saves new or updated credentials.
    /// - A `.formDidDisappear` request saves new credentials, and asks the user before overwriting
    ///   updated ones.
    ///
    /// The vault must be unlocked before calling this.
    ///
    /// - Parameters:
    ///   - request: The save-password request.
    ///   - userInteraction: Whether the request is handled in the extension's UI. If `true`, a new
    ///     login for a submitted form is only added after the user confirms it.
    /// - Returns: `.completed` if the request was handled, or the confirmation the user needs to give
    ///   before a login is added or updated.
    ///
    func savePassword(
        _ request: SavePasswordRequest,
        userInteraction: Bool,
    ) async throws -> SavePasswordCredentialResult
}

// MARK: - DefaultSavePasswordRepository

/// A default implementation of a `SavePasswordRepository`.
///
final class DefaultSavePasswordRepository {
    // MARK: Private Properties

    /// The service used to manage the credentials available for AutoFill suggestions.
    private let autofillCredentialService: AutofillCredentialService

    /// The service used by the application to report non-fatal errors.
    private let errorReporter: ErrorReporter

    /// The service used to manage the pending password save.
    private let stateService: SavePasswordStateService

    /// The service used to get the present time.
    private let timeProvider: TimeProvider

    /// The repository used to find, add, and update logins.
    private let vaultRepository: VaultRepository

    // MARK: Initialization

    /// Initialize a `DefaultSavePasswordRepository`.
    ///
    /// - Parameters:
    ///   - autofillCredentialService: The service used to manage the credentials available for
    ///     AutoFill suggestions.
    ///   - errorReporter: The service used by the application to report non-fatal errors.
    ///   - stateService: The service used to manage the pending password save.
    ///   - timeProvider: The service used to get the present time.
    ///   - vaultRepository: The repository used to find, add, and update logins.
    ///
    init(
        autofillCredentialService: AutofillCredentialService,
        errorReporter: ErrorReporter,
        stateService: SavePasswordStateService,
        timeProvider: TimeProvider,
        vaultRepository: VaultRepository,
    ) {
        self.autofillCredentialService = autofillCredentialService
        self.errorReporter = errorReporter
        self.stateService = stateService
        self.timeProvider = timeProvider
        self.vaultRepository = vaultRepository
    }

    // MARK: Private Methods

    /// Adds a login for a save-password request and adds its credential identities to the identity
    /// store, so the system doesn't prompt to save the same credential again.
    ///
    /// - Parameter request: The save-password request.
    /// - Returns: The added login.
    ///
    private func addLogin(for request: SavePasswordRequest) async throws -> CipherView {
        let addedCipher = try await vaultRepository.addCipher(
            CipherView(username: request.username, password: request.password, uri: request.uri, name: request.title),
        )
        await upsertCredentialsInStore(for: addedCipher)
        return addedCipher
    }

    /// Clears the active account's pending password save if it belongs to a form session.
    ///
    /// - Parameter sessionId: The identifier of the form session.
    ///
    private func clearPendingPasswordSave(sessionId: String) async throws {
        guard try await pendingPasswordSave(sessionId: sessionId) != nil else { return }
        try await stateService.setPendingPasswordSave(nil, userId: nil)
    }

    /// Saves an updated login, or asks the user to confirm it first, following Apple's guidance for
    /// the request's event: a `.userInitiated` request saves updated credentials, while for any
    /// other event the user is asked whether to overwrite them.
    ///
    /// The form session's pending password save is cleared once the request is handled, or when the
    /// user is shown the confirmation.
    ///
    /// - Parameters:
    ///   - updatedLogin: The existing login, with the request's password applied.
    ///   - request: The save-password request.
    ///   - userInteraction: Whether the request is handled in the extension's UI.
    /// - Returns: The result of handling the request, or `nil` if updating the login failed and the
    ///   credential should be saved as a new login instead. The error is logged.
    ///
    private func confirmOrUpdateLogin(
        _ updatedLogin: CipherView,
        for request: SavePasswordRequest,
        userInteraction: Bool,
    ) async throws -> SavePasswordCredentialResult? {
        guard request.event == .userInitiated else {
            if userInteraction {
                // The user is shown the edit screen, so cancelling it declines the update.
                try await clearPendingPasswordSave(sessionId: request.sessionId)
            }
            return .needsUpdateConfirmation(updatedLogin)
        }

        do {
            try await vaultRepository.updateCipher(updatedLogin)
        } catch {
            errorReporter.log(error: error)
            return nil
        }
        try await clearPendingPasswordSave(sessionId: request.sessionId)
        await upsertCredentialsInStore(for: updatedLogin)
        return .completed
    }

    /// Handles a `.generatedPasswordFilled` request, sent when a generated password is filled into a
    /// form that hasn't been submitted yet. Following Apple's guidance, nothing is asked of the user,
    /// since changes can't be sent back to the form:
    ///
    /// - If the form already has a pending login (e.g. the password was generated again), it stays
    ///   pending, and a login added for the form gets the new password.
    /// - If the request might change an existing login's password, no login is added. If it can be
    ///   determined which login the form is changing (see `updatableLogin(username:uri:)`), it's kept
    ///   as pending. Change-password forms often don't include the username, so without one any
    ///   login for the site might be the one being changed.
    /// - Otherwise a new login is added, and kept as pending so the submit request updates it
    ///   instead of adding another one.
    ///
    /// - Parameters:
    ///   - request: The save-password request.
    ///   - logins: The logins matching the request's URI.
    /// - Returns: `.completed`, since the request is always handled without the user.
    ///
    private func handleGeneratedPasswordFilled(
        _ request: SavePasswordRequest,
        logins: [CipherView],
    ) async throws -> SavePasswordCredentialResult {
        if let pendingPasswordSave = try await pendingPasswordSave(sessionId: request.sessionId) {
            if pendingPasswordSave.kind == .addedLogin,
               let addedLogin = try await vaultRepository.fetchCipher(withId: pendingPasswordSave.cipherId) {
                let updatedLogin = addedLogin.update(password: request.password, date: timeProvider.presentTime)
                try await vaultRepository.updateCipher(updatedLogin)
                await upsertCredentialsInStore(for: updatedLogin)
            }
            return .completed
        }

        let mightChangeExistingLogin = request.username.isEmpty
            ? !logins.isEmpty
            : logins.contains { login in hasUsername(request.username, login: login) }
        guard mightChangeExistingLogin else {
            let addedLogin = try await addLogin(for: request)
            try await setPendingPasswordSave(for: addedLogin, kind: .addedLogin, sessionId: request.sessionId)
            return .completed
        }

        if let existingLogin = await updatableLogin(username: request.username.nilIfEmpty, uri: request.uri) {
            try await setPendingPasswordSave(for: existingLogin, kind: .existingLogin, sessionId: request.sessionId)
        }
        return .completed
    }

    /// Handles a save-password request sent when a form was submitted (`.userInitiated` or
    /// `.formDidDisappear`), following Apple's guidance: new credentials are saved, and updated
    /// credentials are saved for a `.userInitiated` request or after the user confirms them
    /// otherwise.
    ///
    /// - If the form has a pending login, the request is saved to it: a login added for the
    ///   generated password gets the submitted username and password, and an existing login gets the
    ///   submitted password (see `confirmOrUpdateLogin(_:for:userInteraction:)`), unless the request
    ///   has a different username, in which case the form is for another account.
    /// - Otherwise, if it can be determined which existing login the request is for (see
    ///   `updatableLogin(username:uri:)`), its password is updated the same way.
    /// - Otherwise a new login is added.
    ///
    /// Updated passwords move the previous password to the login's password history.
    ///
    /// - Parameters:
    ///   - request: The save-password request.
    ///   - userInteraction: Whether the request is handled in the extension's UI.
    /// - Returns: `.completed` if the request was handled, or the confirmation the user needs to give
    ///   before a login is added or updated.
    ///
    private func handleSubmittedPassword(
        _ request: SavePasswordRequest,
        userInteraction: Bool,
    ) async throws -> SavePasswordCredentialResult {
        let date = timeProvider.presentTime
        var existingLogin: CipherView?

        if let pendingPasswordSave = try await pendingPasswordSave(sessionId: request.sessionId),
           let pendingLogin = try await vaultRepository.fetchCipher(withId: pendingPasswordSave.cipherId),
           pendingLogin.deletedDate == nil {
            switch pendingPasswordSave.kind {
            case .addedLogin:
                var updatedLogin = pendingLogin
                if !(pendingLogin.login?.password ?? "").utf8.elementsEqual(request.password.utf8) {
                    updatedLogin = updatedLogin.update(password: request.password, date: date)
                }
                if !request.username.isEmpty, let login = updatedLogin.login, login.username != request.username {
                    updatedLogin = updatedLogin.update(login: login.update(username: request.username))
                }
                if updatedLogin != pendingLogin {
                    try await vaultRepository.updateCipher(updatedLogin)
                }
                try await clearPendingPasswordSave(sessionId: request.sessionId)
                await upsertCredentialsInStore(for: updatedLogin)
                return .completed
            case .existingLogin:
                // The form may be for another account (e.g. a sign-up form whose username was entered
                // after the password was generated), so the pending login is only used if the
                // submitted username, when there is one, is the login's.
                if request.username.isEmpty || hasUsername(request.username, login: pendingLogin) {
                    existingLogin = pendingLogin
                }
            }
        }

        if existingLogin == nil, !request.username.isEmpty {
            existingLogin = await updatableLogin(username: request.username, uri: request.uri)
        }
        if let existingLogin,
           let result = try await confirmOrUpdateLogin(
               existingLogin.update(password: request.password, date: date),
               for: request,
               userInteraction: userInteraction,
           ) {
            return result
        }

        guard !userInteraction else { return .needsAddConfirmation }
        _ = try await addLogin(for: request)
        try await clearPendingPasswordSave(sessionId: request.sessionId)
        return .completed
    }

    /// Returns whether a login has a username, compared byte for byte, since `String` equality
    /// treats canonically equivalent Unicode (e.g. "é" and "e" + combining accent) as equal.
    ///
    /// - Parameters:
    ///   - username: The username. An empty username matches a login without one.
    ///   - login: The login.
    /// - Returns: `true` if the login has the username.
    ///
    private func hasUsername(_ username: String, login: CipherView) -> Bool {
        (login.login?.username ?? "").utf8.elementsEqual(username.utf8)
    }

    /// Returns the active account's pending password save if it belongs to a form session.
    ///
    /// - Parameter sessionId: The identifier of the form session.
    /// - Returns: The pending password save, or `nil` if there isn't one for the session.
    ///
    private func pendingPasswordSave(sessionId: String) async throws -> PendingPasswordSave? {
        guard let pendingPasswordSave = try await stateService.getPendingPasswordSave(userId: nil),
              pendingPasswordSave.sessionId == sessionId else {
            return nil
        }
        return pendingPasswordSave
    }

    /// Keeps a login as pending for a form session.
    ///
    /// - Parameters:
    ///   - login: The pending login.
    ///   - kind: What the pending login is.
    ///   - sessionId: The identifier of the form session.
    ///
    private func setPendingPasswordSave(
        for login: CipherView,
        kind: PendingPasswordSave.Kind,
        sessionId: String,
    ) async throws {
        guard let cipherId = login.id else { return }
        try await stateService.setPendingPasswordSave(
            PendingPasswordSave(cipherId: cipherId, kind: kind, sessionId: sessionId),
            userId: nil,
        )
    }

    /// Returns the existing login a save-password request is for, if it can be determined: the only
    /// login that matches the request's URI by its own URI match detection setting (see
    /// `VaultRepository.existingLogins(matchingUriByMatchType:)`) and has the username, and whose
    /// password the user can edit and view without a master password reprompt.
    ///
    /// - Parameters:
    ///   - username: The username the login must have, or `nil` for any username.
    ///   - uri: The request's URI.
    /// - Returns: The login the request is for, or `nil` if it can't be determined.
    ///
    private func updatableLogin(username: String?, uri: String) async -> CipherView? {
        let logins = await vaultRepository.existingLogins(matchingUriByMatchType: uri).filter { login in
            username.map { hasUsername($0, login: login) } ?? true
        }
        guard logins.count == 1,
              let login = logins.first,
              login.edit,
              login.viewPassword,
              login.reprompt == .none else {
            return nil
        }
        return login
    }

    /// Adds a login's credential identities to the identity store, so the system doesn't prompt to
    /// save the same credential again.
    ///
    /// - Parameter login: The login whose credential identities are added.
    ///
    private func upsertCredentialsInStore(for login: CipherView) async {
        guard let cipherId = login.id else { return }
        await autofillCredentialService.upsertCredentialsInStore(forCipherId: cipherId)
    }
}

// MARK: - SavePasswordRepository

extension DefaultSavePasswordRepository: SavePasswordRepository {
    func savePassword(
        _ request: SavePasswordRequest,
        userInteraction: Bool,
    ) async throws -> SavePasswordCredentialResult {
        let logins = await vaultRepository.existingLogins(matchingUri: request.uri)

        // Passwords are also compared byte for byte (see `hasUsername(_:login:)`).
        if let identicalLogin = logins.first(where: { login in
            hasUsername(request.username, login: login)
                && (login.login?.password ?? "").utf8.elementsEqual(request.password.utf8)
        }) {
            if request.event != .generatedPasswordFilled {
                try await clearPendingPasswordSave(sessionId: request.sessionId)
            }
            await upsertCredentialsInStore(for: identicalLogin)
            return .completed
        }

        if request.event == .generatedPasswordFilled {
            return try await handleGeneratedPasswordFilled(request, logins: logins)
        }
        return try await handleSubmittedPassword(request, userInteraction: userInteraction)
    }
}
