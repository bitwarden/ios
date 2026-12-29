import BitwardenKit
import BitwardenSdk

// MARK: - SavePasswordRepository

/// A repository that saves password credentials from the system's save-password requests, such as
/// when the user changes a password in Safari.
///
protocol SavePasswordRepository: AnyObject { // sourcery: AutoMockable
    /// Handles a save-password request, saving it to an existing login if the vault has one for the
    /// request, so that saving a password the user changed or generated doesn't add duplicate logins:
    ///
    /// - If a login matching the request's URI has the same username and password, nothing is changed.
    /// - For a `.generatedPasswordFilled` request, the form hasn't been submitted yet, so nothing is
    ///   saved if the request might change an existing login's password. The request sent when the
    ///   form is submitted saves the password instead.
    /// - For a submitted form, if it can be determined which existing login the request is for, its
    ///   password is updated and the previous password is added to its password history.
    /// - Otherwise a new login is added.
    ///
    /// The vault must be unlocked before calling this.
    ///
    /// - Parameters:
    ///   - request: The save-password request.
    ///   - userInteraction: Whether the request is handled in the extension's UI. If `true`, a new
    ///     login is only added after the user confirms it.
    /// - Returns: `.completed` if the request was handled, or `.needsAddConfirmation` if the user needs
    ///   to confirm adding a login.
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
    ///   - timeProvider: The service used to get the present time.
    ///   - vaultRepository: The repository used to find, add, and update logins.
    ///
    init(
        autofillCredentialService: AutofillCredentialService,
        errorReporter: ErrorReporter,
        timeProvider: TimeProvider,
        vaultRepository: VaultRepository,
    ) {
        self.autofillCredentialService = autofillCredentialService
        self.errorReporter = errorReporter
        self.timeProvider = timeProvider
        self.vaultRepository = vaultRepository
    }

    // MARK: Private Methods

    /// Adds a login for a save-password request and adds its credential identities to the identity
    /// store, so the system doesn't prompt to save the same credential again.
    ///
    /// - Parameter request: The save-password request.
    ///
    private func addLogin(for request: SavePasswordRequest) async throws {
        let addedCipher = try await vaultRepository.addCipher(
            CipherView(username: request.username, password: request.password, uri: request.uri, name: request.title),
        )
        await upsertCredentialsInStore(for: addedCipher)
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

    /// Returns the existing login a save-password request is for, if it can be determined: the only
    /// login that matches the request's URI by its own URI match detection setting (see
    /// `VaultRepository.existingLogins(matchingUriByMatchType:)`) and has the username, and whose
    /// password the user can edit and view without a master password reprompt.
    ///
    /// - Parameters:
    ///   - username: The username the login must have.
    ///   - uri: The request's URI.
    /// - Returns: The login the request is for, or `nil` if it can't be determined.
    ///
    private func updatableLogin(username: String, uri: String) async -> CipherView? {
        let logins = await vaultRepository.existingLogins(matchingUriByMatchType: uri).filter { login in
            hasUsername(username, login: login)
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

    /// Updates an existing login's password, moving the previous password to its password history.
    ///
    /// - Parameters:
    ///   - login: The existing login.
    ///   - password: The password to save.
    /// - Returns: `true` if the login was updated, or `false` if updating it failed and the credential
    ///   should be saved as a new login instead. The error is logged.
    ///
    private func updateLogin(_ login: CipherView, password: String) async -> Bool {
        do {
            try await vaultRepository.updateCipher(
                login.update(password: password, date: timeProvider.presentTime),
            )
        } catch {
            errorReporter.log(error: error)
            return false
        }
        await upsertCredentialsInStore(for: login)
        return true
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
            await upsertCredentialsInStore(for: identicalLogin)
            return .completed
        }

        if request.event == .generatedPasswordFilled {
            // Change-password forms often don't include the username, so without one any login for
            // the site might be the one being changed.
            let mightChangeExistingLogin = request.username.isEmpty
                ? !logins.isEmpty
                : logins.contains { login in hasUsername(request.username, login: login) }
            if mightChangeExistingLogin {
                return .completed
            }
        } else if !request.username.isEmpty,
                  let existingLogin = await updatableLogin(username: request.username, uri: request.uri),
                  await updateLogin(existingLogin, password: request.password) {
            return .completed
        }

        guard !userInteraction else { return .needsAddConfirmation }
        try await addLogin(for: request)
        return .completed
    }
}
