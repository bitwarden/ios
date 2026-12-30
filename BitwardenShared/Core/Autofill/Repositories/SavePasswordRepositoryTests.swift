// swiftlint:disable file_length
import BitwardenKit
import BitwardenKitMocks
import BitwardenSdk
import Foundation
import TestHelpers
import Testing

@testable import BitwardenShared
@testable import BitwardenSharedMocks

// MARK: - SavePasswordRepositoryTests

@MainActor
struct SavePasswordRepositoryTests { // swiftlint:disable:this type_body_length
    // MARK: Properties

    let autofillCredentialService: MockAutofillCredentialService
    let errorReporter: MockErrorReporter
    let now = Date(year: 2026, month: 12, day: 18)
    let stateService: MockStateService
    let subject: DefaultSavePasswordRepository
    let timeProvider: MockTimeProvider
    let vaultRepository: MockVaultRepository

    // MARK: Initialization

    init() {
        autofillCredentialService = MockAutofillCredentialService()
        errorReporter = MockErrorReporter()
        stateService = MockStateService()
        stateService.activeAccount = .fixture()
        timeProvider = MockTimeProvider(.mockTime(now))
        vaultRepository = MockVaultRepository()

        subject = DefaultSavePasswordRepository(
            autofillCredentialService: autofillCredentialService,
            errorReporter: errorReporter,
            stateService: stateService,
            timeProvider: timeProvider,
            vaultRepository: vaultRepository,
        )
    }

    // MARK: Tests - Form submitted

    /// `savePassword(_:userInteraction:)` adds a new login for a submitted form when no login
    /// matches.
    @Test
    func savePassword_addsLogin() async throws {
        vaultRepository.addCipherResult = .success(.fixture(id: "new-cipher-id"))

        let result = try await subject.savePassword(
            makeRequest(event: .userInitiated, title: "Example"),
            userInteraction: false,
        )

        #expect(result == .completed)
        let cipher = try #require(vaultRepository.addCipherCiphers.first)
        #expect(cipher.login?.username == "user")
        #expect(cipher.login?.password == "new")
        #expect(cipher.login?.uris?.first?.uri == "https://example.com")
        #expect(cipher.name == "Example")
        #expect(vaultRepository.existingLoginsUri == "https://example.com")
        #expect(autofillCredentialService.upsertCredentialsInStoreCipherIds == ["new-cipher-id"])
    }

    /// `savePassword(_:userInteraction:)` names a new login after the URI's host when the request
    /// has no title.
    @Test
    func savePassword_addsLogin_nilTitle() async throws {
        _ = try await subject.savePassword(
            makeRequest(event: .userInitiated, uri: "https://github.com"),
            userInteraction: false,
        )

        #expect(vaultRepository.addCipherCiphers.first?.name == "github.com")
    }

    /// `savePassword(_:userInteraction:)` throws, without updating the identity store, when adding
    /// the login fails.
    @Test
    func savePassword_addsLogin_error() async throws {
        vaultRepository.addCipherResult = .failure(BitwardenTestError.example)

        await #expect(throws: BitwardenTestError.example) {
            _ = try await subject.savePassword(makeRequest(event: .userInitiated), userInteraction: false)
        }
        #expect(autofillCredentialService.upsertCredentialsInStoreCipherIds.isEmpty)
    }

    /// `savePassword(_:userInteraction:)` doesn't return until the added login's identities are in
    /// the identity store, since the extension completes the save request as soon as it returns.
    @Test
    func savePassword_addsLogin_waitsForUpsert() async throws {
        vaultRepository.addCipherResult = .success(.fixture(id: "new-cipher-id"))
        autofillCredentialService.upsertCredentialsInStoreSuspends = true

        let request = makeRequest(event: .userInitiated)
        let task = Task { try await subject.savePassword(request, userInteraction: false) }

        try await waitForAsync { autofillCredentialService.upsertCredentialsInStoreContinuation != nil }
        autofillCredentialService.resumeUpsertCredentialsInStore()
        let result = try await task.value

        #expect(result == .completed)
        #expect(autofillCredentialService.upsertCredentialsInStoreCipherIds == ["new-cipher-id"])
    }

    /// `savePassword(_:userInteraction:)` asks the user to confirm adding a new login for a
    /// submitted form when handled in the extension's UI, instead of adding it.
    @Test
    func savePassword_addsLogin_userInteraction() async throws {
        let result = try await subject.savePassword(makeRequest(event: .formDidDisappear), userInteraction: true)

        #expect(result == .needsAddConfirmation)
        #expect(vaultRepository.addCipherCiphers.isEmpty)
    }

    /// `savePassword(_:userInteraction:)` updates the only login with the request's username for a
    /// `.userInitiated` request, moving the previous password to its password history.
    @Test
    func savePassword_userInitiated_existingLogin() async throws {
        setUpdatableLogins([.fixture(id: "existing-cipher-id", login: .fixture(password: "old", username: "user"))])

        let result = try await subject.savePassword(makeRequest(event: .userInitiated), userInteraction: false)

        #expect(result == .completed)
        let updatedLogin = try #require(vaultRepository.updateCipherCiphers.first)
        #expect(updatedLogin.id == "existing-cipher-id")
        #expect(updatedLogin.login?.password == "new")
        #expect(updatedLogin.login?.passwordRevisionDate == now)
        #expect(updatedLogin.passwordHistory?.map(\.password) == ["old"])
        #expect(vaultRepository.existingLoginsByMatchTypeUri == "https://example.com")
        #expect(vaultRepository.addCipherCiphers.isEmpty)
        #expect(autofillCredentialService.upsertCredentialsInStoreCipherIds == ["existing-cipher-id"])
    }

    /// `savePassword(_:userInteraction:)` doesn't update the login for a `.formDidDisappear`
    /// request, and returns it with the request's password so the user can confirm the update.
    @Test
    func savePassword_formDidDisappear_existingLogin() async throws {
        setUpdatableLogins([.fixture(id: "existing-cipher-id", login: .fixture(password: "old", username: "user"))])

        let result = try await subject.savePassword(makeRequest(event: .formDidDisappear), userInteraction: false)

        guard case let .needsUpdateConfirmation(updatedLogin) = result else {
            Issue.record("Expected the user to confirm the update, got \(result)")
            return
        }
        #expect(updatedLogin.id == "existing-cipher-id")
        #expect(updatedLogin.login?.password == "new")
        #expect(updatedLogin.passwordHistory?.map(\.password) == ["old"])
        #expect(vaultRepository.updateCipherCiphers.isEmpty)
        #expect(vaultRepository.addCipherCiphers.isEmpty)
    }

    /// `savePassword(_:userInteraction:)` adds a new login instead of updating one that can't be
    /// determined to be the one the request is for: without a username, with several logins with
    /// the username, a login the user can't edit or view the password of, a login that requires a
    /// master password reprompt, or a login that doesn't match the URI by its own URI match setting.
    @Test(arguments: NonUpdatableLoginCase.allCases)
    func savePassword_userInitiated_loginNotUpdatable(_ testCase: NonUpdatableLoginCase) async throws {
        let login = BitwardenSdk.LoginView.fixture(password: "old", username: "user")
        vaultRepository.existingLoginsResult = [.fixture(id: "1", login: login)]
        switch testCase {
        case .cannotEdit:
            vaultRepository.existingLoginsByMatchTypeResult = [.fixture(edit: false, id: "1", login: login)]
        case .cannotViewPassword:
            vaultRepository.existingLoginsByMatchTypeResult = [.fixture(id: "1", login: login, viewPassword: false)]
        case .emptyUsername:
            vaultRepository.existingLoginsByMatchTypeResult = [.fixture(id: "1", login: login)]
        case .matchTypeMismatch:
            vaultRepository.existingLoginsByMatchTypeResult = []
        case .multipleLogins:
            vaultRepository.existingLoginsByMatchTypeResult = [
                .fixture(id: "1", login: login),
                .fixture(id: "2", login: login),
            ]
        case .reprompt:
            vaultRepository.existingLoginsByMatchTypeResult = [.fixture(id: "1", login: login, reprompt: .password)]
        }

        let result = try await subject.savePassword(
            makeRequest(event: .userInitiated, username: testCase == .emptyUsername ? "" : "user"),
            userInteraction: false,
        )

        #expect(result == .completed)
        #expect(vaultRepository.updateCipherCiphers.isEmpty)
        #expect(vaultRepository.addCipherCiphers.count == 1)
    }

    /// `savePassword(_:userInteraction:)` compares usernames byte for byte, so a login with a
    /// canonically equivalent but byte-distinct username isn't updated.
    @Test
    func savePassword_userInitiated_canonicallyEquivalentUsername() async throws {
        setUpdatableLogins([.fixture(id: "1", login: .fixture(password: "old", username: "\u{00E9}"))])

        _ = try await subject.savePassword(
            makeRequest(event: .userInitiated, username: "e\u{0301}"),
            userInteraction: false,
        )

        #expect(vaultRepository.updateCipherCiphers.isEmpty)
        #expect(vaultRepository.addCipherCiphers.count == 1)
    }

    /// `savePassword(_:userInteraction:)` compares passwords byte for byte, so a canonically
    /// equivalent but byte-distinct password updates the login.
    @Test
    func savePassword_userInitiated_canonicallyEquivalentPassword() async throws {
        setUpdatableLogins([.fixture(id: "1", login: .fixture(password: "\u{00E9}", username: "user"))])

        _ = try await subject.savePassword(
            makeRequest(event: .userInitiated, password: "e\u{0301}"),
            userInteraction: false,
        )

        let updatedLogin = try #require(vaultRepository.updateCipherCiphers.first)
        #expect(updatedLogin.login?.password?.utf8.elementsEqual("e\u{0301}".utf8) == true)
    }

    /// `savePassword(_:userInteraction:)` logs the error and adds a new login when updating the
    /// existing login fails, so the password isn't lost.
    @Test
    func savePassword_userInitiated_updateError() async throws {
        setUpdatableLogins([.fixture(id: "existing-cipher-id", login: .fixture(password: "old", username: "user"))])
        vaultRepository.updateCipherResult = .failure(BitwardenTestError.example)
        vaultRepository.addCipherResult = .success(.fixture(id: "new-cipher-id"))

        let result = try await subject.savePassword(makeRequest(event: .userInitiated), userInteraction: false)

        #expect(result == .completed)
        #expect(errorReporter.errors as? [BitwardenTestError] == [.example])
        #expect(vaultRepository.addCipherCiphers.count == 1)
        #expect(autofillCredentialService.upsertCredentialsInStoreCipherIds == ["new-cipher-id"])
    }

    /// `savePassword(_:userInteraction:)` doesn't save anything when a login already has the
    /// request's username and password, and clears the form's pending password save.
    @Test
    func savePassword_identicalLogin() async throws {
        vaultRepository.existingLoginsResult = [
            .fixture(id: "other-cipher-id", login: .fixture(password: "new", username: "other")),
            .fixture(id: "existing-cipher-id", login: .fixture(password: "new", username: "user")),
        ]
        stateService.pendingPasswordSave["1"] = pendingPasswordSave(kind: .existingLogin)

        let result = try await subject.savePassword(makeRequest(event: .formDidDisappear), userInteraction: false)

        #expect(result == .completed)
        #expect(vaultRepository.updateCipherCiphers.isEmpty)
        #expect(vaultRepository.addCipherCiphers.isEmpty)
        #expect(autofillCredentialService.upsertCredentialsInStoreCipherIds == ["existing-cipher-id"])
        #expect(stateService.pendingPasswordSave["1"] == nil)
    }

    /// `savePassword(_:userInteraction:)` saves the submitted username and password to the login
    /// added for the form's generated password, instead of adding another login.
    @Test
    func savePassword_submitted_pendingAddedLogin() async throws {
        stateService.pendingPasswordSave["1"] = pendingPasswordSave(kind: .addedLogin)
        vaultRepository.fetchCipherResult = .success(
            .fixture(id: "pending-cipher-id", login: .fixture(password: "generated", username: nil)),
        )

        let result = try await subject.savePassword(makeRequest(event: .formDidDisappear), userInteraction: false)

        #expect(result == .completed)
        #expect(vaultRepository.fetchCipherId == "pending-cipher-id")
        let updatedLogin = try #require(vaultRepository.updateCipherCiphers.first)
        #expect(updatedLogin.login?.username == "user")
        #expect(updatedLogin.login?.password == "new")
        #expect(vaultRepository.addCipherCiphers.isEmpty)
        #expect(stateService.pendingPasswordSave["1"] == nil)
        #expect(autofillCredentialService.upsertCredentialsInStoreCipherIds == ["pending-cipher-id"])
    }

    /// `savePassword(_:userInteraction:)` doesn't update the login added for the form's generated
    /// password when the submitted credential is the same, and keeps its username when the request
    /// has none.
    @Test
    func savePassword_submitted_pendingAddedLogin_unchanged() async throws {
        stateService.pendingPasswordSave["1"] = pendingPasswordSave(kind: .addedLogin)
        vaultRepository.fetchCipherResult = .success(
            .fixture(id: "pending-cipher-id", login: .fixture(password: "new", username: "user")),
        )

        let result = try await subject.savePassword(
            makeRequest(event: .userInitiated, username: ""),
            userInteraction: false,
        )

        #expect(result == .completed)
        #expect(vaultRepository.updateCipherCiphers.isEmpty)
        #expect(vaultRepository.addCipherCiphers.isEmpty)
        #expect(stateService.pendingPasswordSave["1"] == nil)
    }

    /// `savePassword(_:userInteraction:)` saves the submitted password to the existing login the
    /// form's generated password was kept for, even when the request has no username, for a
    /// `.userInitiated` request.
    @Test
    func savePassword_userInitiated_pendingExistingLogin() async throws {
        stateService.pendingPasswordSave["1"] = pendingPasswordSave(kind: .existingLogin)
        vaultRepository.fetchCipherResult = .success(
            .fixture(id: "pending-cipher-id", login: .fixture(password: "old", username: "user")),
        )

        let result = try await subject.savePassword(
            makeRequest(event: .userInitiated, username: ""),
            userInteraction: false,
        )

        #expect(result == .completed)
        let updatedLogin = try #require(vaultRepository.updateCipherCiphers.first)
        #expect(updatedLogin.id == "pending-cipher-id")
        #expect(updatedLogin.login?.password == "new")
        #expect(updatedLogin.passwordHistory?.map(\.password) == ["old"])
        #expect(vaultRepository.addCipherCiphers.isEmpty)
        #expect(stateService.pendingPasswordSave["1"] == nil)
    }

    /// `savePassword(_:userInteraction:)` asks the user to confirm saving the submitted password to
    /// the existing login the form's generated password was kept for, for a `.formDidDisappear`
    /// request. Without UI the pending password save is kept, since the extension is reopened with
    /// UI; with UI it's cleared, since cancelling the confirmation declines the update.
    @Test(arguments: [false, true])
    func savePassword_formDidDisappear_pendingExistingLogin(userInteraction: Bool) async throws {
        stateService.pendingPasswordSave["1"] = pendingPasswordSave(kind: .existingLogin)
        vaultRepository.fetchCipherResult = .success(
            .fixture(id: "pending-cipher-id", login: .fixture(password: "old", username: "user")),
        )

        let result = try await subject.savePassword(
            makeRequest(event: .formDidDisappear, username: ""),
            userInteraction: userInteraction,
        )

        guard case let .needsUpdateConfirmation(updatedLogin) = result else {
            Issue.record("Expected the user to confirm the update, got \(result)")
            return
        }
        #expect(updatedLogin.id == "pending-cipher-id")
        #expect(updatedLogin.login?.password == "new")
        #expect(vaultRepository.updateCipherCiphers.isEmpty)
        let expectedPendingPasswordSave = userInteraction ? nil : pendingPasswordSave(kind: .existingLogin)
        #expect(stateService.pendingPasswordSave["1"] == expectedPendingPasswordSave)
    }

    /// `savePassword(_:userInteraction:)` saves the submitted password to the existing login the
    /// form's generated password was kept for when the request has the login's username.
    @Test
    func savePassword_userInitiated_pendingExistingLogin_sameUsername() async throws {
        stateService.pendingPasswordSave["1"] = pendingPasswordSave(kind: .existingLogin)
        vaultRepository.fetchCipherResult = .success(
            .fixture(id: "pending-cipher-id", login: .fixture(password: "old", username: "user")),
        )

        let result = try await subject.savePassword(makeRequest(event: .userInitiated), userInteraction: false)

        #expect(result == .completed)
        #expect(vaultRepository.updateCipherCiphers.map(\.id) == ["pending-cipher-id"])
        #expect(vaultRepository.addCipherCiphers.isEmpty)
    }

    /// `savePassword(_:userInteraction:)` doesn't save the submitted password to the existing login
    /// the form's generated password was kept for when the request has another username, since the
    /// form is for another account (e.g. a sign-up form whose username was entered after the
    /// password was generated). A new login is added instead.
    @Test
    func savePassword_userInitiated_pendingExistingLogin_otherUsername() async throws {
        stateService.pendingPasswordSave["1"] = pendingPasswordSave(kind: .existingLogin)
        vaultRepository.fetchCipherResult = .success(
            .fixture(id: "pending-cipher-id", login: .fixture(password: "old", username: "alice")),
        )
        vaultRepository.addCipherResult = .success(.fixture(id: "new-cipher-id"))

        let result = try await subject.savePassword(
            makeRequest(event: .userInitiated, username: "bob"),
            userInteraction: false,
        )

        #expect(result == .completed)
        #expect(vaultRepository.updateCipherCiphers.isEmpty)
        #expect(vaultRepository.addCipherCiphers.first?.login?.username == "bob")
        #expect(stateService.pendingPasswordSave["1"] == nil)
    }

    /// `savePassword(_:userInteraction:)` updates the login with the request's username when the
    /// form's pending existing login has another username.
    @Test
    func savePassword_userInitiated_pendingExistingLogin_otherUsername_updatesMatchingLogin() async throws {
        stateService.pendingPasswordSave["1"] = pendingPasswordSave(kind: .existingLogin)
        vaultRepository.fetchCipherResult = .success(
            .fixture(id: "pending-cipher-id", login: .fixture(password: "old", username: "alice")),
        )
        setUpdatableLogins([.fixture(id: "bob-cipher-id", login: .fixture(password: "old", username: "bob"))])

        let result = try await subject.savePassword(
            makeRequest(event: .userInitiated, username: "bob"),
            userInteraction: false,
        )

        #expect(result == .completed)
        #expect(vaultRepository.updateCipherCiphers.map(\.id) == ["bob-cipher-id"])
        #expect(vaultRepository.addCipherCiphers.isEmpty)
    }

    /// `savePassword(_:userInteraction:)` ignores a pending password save from another form session.
    @Test
    func savePassword_submitted_pendingOtherSession() async throws {
        let otherPendingPasswordSave = pendingPasswordSave(kind: .existingLogin, sessionId: "other-session")
        stateService.pendingPasswordSave["1"] = otherPendingPasswordSave

        let result = try await subject.savePassword(makeRequest(event: .userInitiated), userInteraction: false)

        #expect(result == .completed)
        #expect(vaultRepository.fetchCipherId == nil)
        #expect(vaultRepository.addCipherCiphers.count == 1)
        #expect(stateService.pendingPasswordSave["1"] == otherPendingPasswordSave)
    }

    /// `savePassword(_:userInteraction:)` throws when the pending password save can't be read.
    @Test
    func savePassword_pendingPasswordSaveError() async {
        stateService.pendingPasswordSaveError = BitwardenTestError.example

        await #expect(throws: BitwardenTestError.example) {
            _ = try await subject.savePassword(makeRequest(event: .userInitiated), userInteraction: false)
        }
    }

    // MARK: Tests - Generated password filled

    /// `savePassword(_:userInteraction:)` adds a login for a generated password filled into a form
    /// when no login is for the site, and keeps it as pending for the form's session.
    @Test(arguments: [false, true])
    func savePassword_generatedPasswordFilled_addsPendingLogin(userInteraction: Bool) async throws {
        vaultRepository.addCipherResult = .success(.fixture(id: "new-cipher-id"))

        let result = try await subject.savePassword(
            makeRequest(event: .generatedPasswordFilled, username: ""),
            userInteraction: userInteraction,
        )

        #expect(result == .completed)
        #expect(vaultRepository.addCipherCiphers.first?.login?.password == "new")
        #expect(
            stateService.pendingPasswordSave["1"]
                == PendingPasswordSave(cipherId: "new-cipher-id", kind: .addedLogin, sessionId: "session"),
        )
    }

    /// `savePassword(_:userInteraction:)` doesn't change the existing login a generated password is
    /// filled for, and keeps the login as pending until the form is submitted.
    @Test
    func savePassword_generatedPasswordFilled_existingLogin() async throws {
        setUpdatableLogins([.fixture(id: "existing-cipher-id", login: .fixture(password: "old", username: "user"))])

        let result = try await subject.savePassword(
            makeRequest(event: .generatedPasswordFilled),
            userInteraction: false,
        )

        #expect(result == .completed)
        #expect(vaultRepository.updateCipherCiphers.isEmpty)
        #expect(vaultRepository.addCipherCiphers.isEmpty)
        #expect(
            stateService.pendingPasswordSave["1"]
                == PendingPasswordSave(cipherId: "existing-cipher-id", kind: .existingLogin, sessionId: "session"),
        )
    }

    /// `savePassword(_:userInteraction:)` doesn't add a login for a generated password filled into
    /// a form without a username on a site with a login, since change-password forms often don't
    /// include the username. The site's only login is kept as pending.
    @Test
    func savePassword_generatedPasswordFilled_emptyUsername_singleLogin() async throws {
        setUpdatableLogins([.fixture(id: "existing-cipher-id", login: .fixture(password: "old", username: "user"))])

        let result = try await subject.savePassword(
            makeRequest(event: .generatedPasswordFilled, username: ""),
            userInteraction: false,
        )

        #expect(result == .completed)
        #expect(vaultRepository.addCipherCiphers.isEmpty)
        #expect(vaultRepository.updateCipherCiphers.isEmpty)
        #expect(
            stateService.pendingPasswordSave["1"]
                == PendingPasswordSave(cipherId: "existing-cipher-id", kind: .existingLogin, sessionId: "session"),
        )
    }

    /// `savePassword(_:userInteraction:)` doesn't save anything for a generated password filled
    /// into a form when it can't be determined which of the site's logins the form is changing:
    /// without a username on a site with several logins, or with a username that a login has but
    /// that login can't be updated.
    @Test(arguments: [true, false])
    func savePassword_generatedPasswordFilled_mightChangeUnknownLogin(emptyUsername: Bool) async throws {
        let login = BitwardenSdk.LoginView.fixture(password: "old", username: "user")
        vaultRepository.existingLoginsResult = [
            .fixture(id: "1", login: login),
            .fixture(id: "2", login: .fixture(password: "old", username: "other")),
        ]
        vaultRepository.existingLoginsByMatchTypeResult = emptyUsername
            ? vaultRepository.existingLoginsResult
            : [.fixture(id: "1", login: login, reprompt: .password)]

        let result = try await subject.savePassword(
            makeRequest(event: .generatedPasswordFilled, username: emptyUsername ? "" : "user"),
            userInteraction: false,
        )

        #expect(result == .completed)
        #expect(vaultRepository.addCipherCiphers.isEmpty)
        #expect(vaultRepository.updateCipherCiphers.isEmpty)
        #expect(stateService.pendingPasswordSave["1"] == nil)
    }

    /// `savePassword(_:userInteraction:)` adds a login for a generated password filled into a form
    /// when the site's logins have other usernames.
    @Test
    func savePassword_generatedPasswordFilled_otherUsername() async throws {
        vaultRepository.existingLoginsResult = [
            .fixture(id: "1", login: .fixture(password: "old", username: "other")),
        ]
        vaultRepository.addCipherResult = .success(.fixture(id: "new-cipher-id"))

        _ = try await subject.savePassword(makeRequest(event: .generatedPasswordFilled), userInteraction: false)

        #expect(vaultRepository.addCipherCiphers.count == 1)
        #expect(stateService.pendingPasswordSave["1"]?.kind == .addedLogin)
    }

    /// `savePassword(_:userInteraction:)` updates the login added for the form when a password is
    /// generated again in the same form, keeping it pending.
    @Test
    func savePassword_generatedPasswordFilled_regenerated() async throws {
        stateService.pendingPasswordSave["1"] = pendingPasswordSave(kind: .addedLogin)
        vaultRepository.fetchCipherResult = .success(
            .fixture(id: "pending-cipher-id", login: .fixture(password: "generated", username: nil)),
        )

        let result = try await subject.savePassword(
            makeRequest(event: .generatedPasswordFilled),
            userInteraction: false,
        )

        #expect(result == .completed)
        #expect(vaultRepository.updateCipherCiphers.first?.login?.password == "new")
        #expect(vaultRepository.addCipherCiphers.isEmpty)
        #expect(stateService.pendingPasswordSave["1"] == pendingPasswordSave(kind: .addedLogin))
    }

    /// `savePassword(_:userInteraction:)` keeps the existing login pending without changing it when
    /// a password is generated again in the same form.
    @Test
    func savePassword_generatedPasswordFilled_regenerated_existingLogin() async throws {
        stateService.pendingPasswordSave["1"] = pendingPasswordSave(kind: .existingLogin)

        let result = try await subject.savePassword(
            makeRequest(event: .generatedPasswordFilled),
            userInteraction: false,
        )

        #expect(result == .completed)
        #expect(vaultRepository.updateCipherCiphers.isEmpty)
        #expect(vaultRepository.addCipherCiphers.isEmpty)
        #expect(stateService.pendingPasswordSave["1"] == pendingPasswordSave(kind: .existingLogin))
    }

    // MARK: Private

    /// Returns a save-password request for the test.
    ///
    /// - Parameters:
    ///   - event: The event that triggered the request.
    ///   - password: The password of the credential.
    ///   - title: The title of the credential.
    ///   - uri: The URI of the credential.
    ///   - username: The username of the credential.
    /// - Returns: The save-password request, from the session `session`.
    ///
    private func makeRequest(
        event: SavePasswordRequest.Event,
        password: String = "new",
        title: String? = nil,
        uri: String = "https://example.com",
        username: String = "user",
    ) -> SavePasswordRequest {
        SavePasswordRequest(
            event: event,
            password: password,
            sessionId: "session",
            title: title,
            uri: uri,
            username: username,
        )
    }

    /// Returns a pending password save for the login `pending-cipher-id`.
    ///
    /// - Parameters:
    ///   - kind: What the pending login is.
    ///   - sessionId: The form session.
    /// - Returns: The pending password save.
    ///
    private func pendingPasswordSave(
        kind: PendingPasswordSave.Kind,
        sessionId: String = "session",
    ) -> PendingPasswordSave {
        PendingPasswordSave(cipherId: "pending-cipher-id", kind: kind, sessionId: sessionId)
    }

    /// Sets the logins the vault repository returns for the request's URI, both through their
    /// credential identities and by their own URI match setting.
    ///
    /// - Parameter logins: The logins to return.
    ///
    private func setUpdatableLogins(_ logins: [CipherView]) {
        vaultRepository.existingLoginsByMatchTypeResult = logins
        vaultRepository.existingLoginsResult = logins
    }
}

// MARK: - NonUpdatableLoginCase

/// The reasons a login matching a save-password request isn't updated.
enum NonUpdatableLoginCase: CaseIterable {
    case cannotEdit
    case cannotViewPassword
    case emptyUsername
    case matchTypeMismatch
    case multipleLogins
    case reprompt
}
