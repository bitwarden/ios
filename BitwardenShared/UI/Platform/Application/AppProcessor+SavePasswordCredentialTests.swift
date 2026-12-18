// swiftlint:disable:this file_name
// swiftlint:disable file_length
import AuthenticationServices
import BitwardenKit
import BitwardenKitMocks
import BitwardenSdk
import Combine
import TestHelpers
import Testing

@testable import BitwardenShared
@testable import BitwardenSharedMocks

// MARK: - AppProcessorSavePasswordCredentialTests

/// Tests for `AppProcessor` handling save-password requests from the AutoFill extension.
@MainActor
final class AppProcessorSavePasswordCredentialTests { // swiftlint:disable:this type_body_length
    // MARK: Properties

    let appModule: MockAppModule
    let authRepository: MockAuthRepository
    let autofillCredentialService: MockAutofillCredentialService
    let errorReporter: MockErrorReporter
    let now = Date(year: 2026, month: 12, day: 18)
    let serverCommunicationConfigAPIService: MockServerCommunicationConfigAPIService
    let stateService: MockStateService
    let subject: AppProcessor
    let timeProvider: MockTimeProvider
    let vaultRepository: MockVaultRepository

    // MARK: Initialization

    init() {
        appModule = MockAppModule()
        appModule.appCoordinator = MockCoordinator()
        appModule.authRouter = MockRouter(routeForEvent: { _ in .landing })
        authRepository = MockAuthRepository()
        autofillCredentialService = MockAutofillCredentialService()
        errorReporter = MockErrorReporter()
        serverCommunicationConfigAPIService = MockServerCommunicationConfigAPIService()
        serverCommunicationConfigAPIService.acquireCookiesPublisherReturnValue =
            CurrentValueSubject<String?, Never>(nil).eraseToAnyPublisher()
        stateService = MockStateService()
        stateService.activeAccount = .fixture()
        timeProvider = MockTimeProvider(.mockTime(now))
        vaultRepository = MockVaultRepository()

        subject = AppProcessor(
            appModule: appModule,
            services: ServiceContainer.withMocks(
                authRepository: authRepository,
                autofillCredentialService: autofillCredentialService,
                errorReporter: errorReporter,
                serverCommunicationConfigAPIService: serverCommunicationConfigAPIService,
                stateService: stateService,
                timeProvider: timeProvider,
                vaultRepository: vaultRepository,
            ),
        )
    }

    // MARK: Tests - Form submitted

    /// `savePasswordCredential(request:)` adds a new login for a submitted form when no login
    /// matches, and doesn't return until the login's identities are in the identity store.
    @Test
    @available(iOS 26.2, *)
    func savePasswordCredential_addsLogin() async throws {
        vaultRepository.addCipherResult = .success(.fixture(id: "new-cipher-id"))

        let result = try await subject.savePasswordCredential(
            request: makeRequest(event: .userInitiated, title: "Example"),
        )

        #expect(result == .completed)
        #expect(authRepository.unlockVaultWithNeverlockKeyCalled)
        let cipher = try #require(vaultRepository.addCipherCiphers.first)
        #expect(cipher.login?.username == "user")
        #expect(cipher.login?.password == "new")
        #expect(cipher.login?.uris?.first?.uri == "https://example.com")
        #expect(cipher.name == "Example")
        #expect(vaultRepository.existingLoginsUri == "https://example.com")
        #expect(autofillCredentialService.upsertCredentialsInStoreCipherIds == ["new-cipher-id"])
    }

    /// `savePasswordCredential(request:)` names a new login after the URI's host when the request
    /// has no title.
    @Test
    @available(iOS 26.2, *)
    func savePasswordCredential_addsLogin_nilTitle() async throws {
        _ = try await subject.savePasswordCredential(
            request: makeRequest(event: .userInitiated, uri: "https://github.com"),
        )

        #expect(vaultRepository.addCipherCiphers.first?.name == "github.com")
    }

    /// `savePasswordCredential(request:)` throws, without updating the identity store, when adding
    /// the login fails.
    @Test
    @available(iOS 26.2, *)
    func savePasswordCredential_addsLogin_error() async throws {
        vaultRepository.addCipherResult = .failure(BitwardenTestError.example)

        await #expect(throws: BitwardenTestError.example) {
            try await self.subject.savePasswordCredential(request: self.makeRequest(event: .userInitiated))
        }
        #expect(autofillCredentialService.upsertCredentialsInStoreCipherIds.isEmpty)
    }

    /// `savePasswordCredential(request:)` updates the only login with the request's username for a
    /// `.userInitiated` request, moving the previous password to its password history.
    @Test
    @available(iOS 26.2, *)
    func savePasswordCredential_userInitiated_existingLogin() async throws {
        setUpdatableLogins([.fixture(id: "existing-cipher-id", login: .fixture(password: "old", username: "user"))])

        let result = try await subject.savePasswordCredential(request: makeRequest(event: .userInitiated))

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

    /// `savePasswordCredential(request:)` doesn't update the login for a `.formDidDisappear` request,
    /// and returns it with the request's password so the user can confirm the update.
    @Test
    @available(iOS 26.2, *)
    func savePasswordCredential_formDidDisappear_existingLogin() async throws {
        setUpdatableLogins([.fixture(id: "existing-cipher-id", login: .fixture(password: "old", username: "user"))])

        let result = try await subject.savePasswordCredential(request: makeRequest(event: .formDidDisappear))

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

    /// `savePasswordCredential(request:)` adds a new login instead of updating one that can't be
    /// determined to be the one the request is for: without a username, with several logins with
    /// the username, a login the user can't edit or view the password of, a login that requires a
    /// master password reprompt, or a login that doesn't match the URI by its own URI match setting.
    @Test(arguments: NonUpdatableLoginCase.allCases)
    @available(iOS 26.2, *)
    func savePasswordCredential_userInitiated_loginNotUpdatable(_ testCase: NonUpdatableLoginCase) async throws {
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

        let result = try await subject.savePasswordCredential(
            request: makeRequest(event: .userInitiated, username: testCase == .emptyUsername ? "" : "user"),
        )

        #expect(result == .completed)
        #expect(vaultRepository.updateCipherCiphers.isEmpty)
        #expect(vaultRepository.addCipherCiphers.count == 1)
    }

    /// `savePasswordCredential(request:)` compares usernames byte for byte, so a login with a
    /// canonically equivalent but byte-distinct username isn't updated.
    @Test
    @available(iOS 26.2, *)
    func savePasswordCredential_userInitiated_canonicallyEquivalentUsername() async throws {
        setUpdatableLogins([.fixture(id: "1", login: .fixture(password: "old", username: "\u{00E9}"))])

        _ = try await subject.savePasswordCredential(
            request: makeRequest(event: .userInitiated, username: "e\u{0301}"),
        )

        #expect(vaultRepository.updateCipherCiphers.isEmpty)
        #expect(vaultRepository.addCipherCiphers.count == 1)
    }

    /// `savePasswordCredential(request:)` logs the error and adds a new login when updating the
    /// existing login fails, so the password isn't lost.
    @Test
    @available(iOS 26.2, *)
    func savePasswordCredential_userInitiated_updateError() async throws {
        setUpdatableLogins([.fixture(id: "existing-cipher-id", login: .fixture(password: "old", username: "user"))])
        vaultRepository.updateCipherResult = .failure(BitwardenTestError.example)
        vaultRepository.addCipherResult = .success(.fixture(id: "new-cipher-id"))

        let result = try await subject.savePasswordCredential(request: makeRequest(event: .userInitiated))

        #expect(result == .completed)
        #expect(errorReporter.errors as? [BitwardenTestError] == [.example])
        #expect(vaultRepository.addCipherCiphers.count == 1)
        #expect(autofillCredentialService.upsertCredentialsInStoreCipherIds == ["new-cipher-id"])
    }

    /// `savePasswordCredential(request:)` doesn't save anything when a login already has the
    /// request's username and password, compared byte for byte, and clears the form's pending
    /// password save.
    @Test
    @available(iOS 26.2, *)
    func savePasswordCredential_identicalLogin() async throws {
        vaultRepository.existingLoginsResult = [
            .fixture(id: "other-cipher-id", login: .fixture(password: "new", username: "other")),
            .fixture(id: "existing-cipher-id", login: .fixture(password: "new", username: "user")),
        ]
        stateService.pendingPasswordSave["1"] = pendingPasswordSave(kind: .existingLogin)

        let result = try await subject.savePasswordCredential(request: makeRequest(event: .formDidDisappear))

        #expect(result == .completed)
        #expect(vaultRepository.updateCipherCiphers.isEmpty)
        #expect(vaultRepository.addCipherCiphers.isEmpty)
        #expect(autofillCredentialService.upsertCredentialsInStoreCipherIds == ["existing-cipher-id"])
        #expect(stateService.pendingPasswordSave["1"] == nil)
    }

    /// `savePasswordCredential(request:)` saves the submitted username and password to the login
    /// added for the form's generated password, instead of adding another login.
    @Test
    @available(iOS 26.2, *)
    func savePasswordCredential_submitted_pendingAddedLogin() async throws {
        stateService.pendingPasswordSave["1"] = pendingPasswordSave(kind: .addedLogin, password: "generated")
        vaultRepository.fetchCipherResult = .success(
            .fixture(id: "pending-cipher-id", login: .fixture(password: "generated", username: nil)),
        )

        let result = try await subject.savePasswordCredential(request: makeRequest(event: .formDidDisappear))

        #expect(result == .completed)
        #expect(vaultRepository.fetchCipherId == "pending-cipher-id")
        let updatedLogin = try #require(vaultRepository.updateCipherCiphers.first)
        #expect(updatedLogin.login?.username == "user")
        #expect(updatedLogin.login?.password == "new")
        #expect(vaultRepository.addCipherCiphers.isEmpty)
        #expect(stateService.pendingPasswordSave["1"] == nil)
        #expect(autofillCredentialService.upsertCredentialsInStoreCipherIds == ["pending-cipher-id"])
    }

    /// `savePasswordCredential(request:)` doesn't update the login added for the form's generated
    /// password when the submitted credential is the same, and keeps its username when the request
    /// has none.
    @Test
    @available(iOS 26.2, *)
    func savePasswordCredential_submitted_pendingAddedLogin_unchanged() async throws {
        stateService.pendingPasswordSave["1"] = pendingPasswordSave(kind: .addedLogin)
        vaultRepository.fetchCipherResult = .success(
            .fixture(id: "pending-cipher-id", login: .fixture(password: "new", username: "user")),
        )

        let result = try await subject.savePasswordCredential(
            request: makeRequest(event: .userInitiated, username: ""),
        )

        #expect(result == .completed)
        #expect(vaultRepository.updateCipherCiphers.isEmpty)
        #expect(vaultRepository.addCipherCiphers.isEmpty)
        #expect(stateService.pendingPasswordSave["1"] == nil)
    }

    /// `savePasswordCredential(request:)` saves the submitted password to the existing login the
    /// form's generated password was kept for, even when the request has no username, for a
    /// `.userInitiated` request.
    @Test
    @available(iOS 26.2, *)
    func savePasswordCredential_userInitiated_pendingExistingLogin() async throws {
        stateService.pendingPasswordSave["1"] = pendingPasswordSave(kind: .existingLogin)
        vaultRepository.fetchCipherResult = .success(
            .fixture(id: "pending-cipher-id", login: .fixture(password: "old", username: "user")),
        )

        let result = try await subject.savePasswordCredential(
            request: makeRequest(event: .userInitiated, username: ""),
        )

        #expect(result == .completed)
        let updatedLogin = try #require(vaultRepository.updateCipherCiphers.first)
        #expect(updatedLogin.id == "pending-cipher-id")
        #expect(updatedLogin.login?.password == "new")
        #expect(updatedLogin.passwordHistory?.map(\.password) == ["old"])
        #expect(vaultRepository.addCipherCiphers.isEmpty)
        #expect(stateService.pendingPasswordSave["1"] == nil)
    }

    /// `savePasswordCredential(request:)` asks the user to confirm saving the submitted password to
    /// the existing login the form's generated password was kept for, for a `.formDidDisappear`
    /// request. The pending password save is kept, since the extension is reopened with UI.
    @Test
    @available(iOS 26.2, *)
    func savePasswordCredential_formDidDisappear_pendingExistingLogin() async throws {
        stateService.pendingPasswordSave["1"] = pendingPasswordSave(kind: .existingLogin)
        vaultRepository.fetchCipherResult = .success(
            .fixture(id: "pending-cipher-id", login: .fixture(password: "old", username: "user")),
        )

        let result = try await subject.savePasswordCredential(
            request: makeRequest(event: .formDidDisappear, username: ""),
        )

        guard case let .needsUpdateConfirmation(updatedLogin) = result else {
            Issue.record("Expected the user to confirm the update, got \(result)")
            return
        }
        #expect(updatedLogin.id == "pending-cipher-id")
        #expect(updatedLogin.login?.password == "new")
        #expect(vaultRepository.updateCipherCiphers.isEmpty)
        #expect(stateService.pendingPasswordSave["1"] == pendingPasswordSave(kind: .existingLogin))
    }

    /// `savePasswordCredential(request:)` ignores a pending password save from another form session.
    @Test
    @available(iOS 26.2, *)
    func savePasswordCredential_submitted_pendingOtherSession() async throws {
        let otherPendingPasswordSave = pendingPasswordSave(kind: .existingLogin, sessionId: "other-session")
        stateService.pendingPasswordSave["1"] = otherPendingPasswordSave

        let result = try await subject.savePasswordCredential(request: makeRequest(event: .userInitiated))

        #expect(result == .completed)
        #expect(vaultRepository.fetchCipherId == nil)
        #expect(vaultRepository.addCipherCiphers.count == 1)
        #expect(stateService.pendingPasswordSave["1"] == otherPendingPasswordSave)
    }

    /// `savePasswordCredential(request:)` throws, without saving anything, when unlocking the vault
    /// fails.
    @Test
    @available(iOS 26.2, *)
    func savePasswordCredential_unlockError() async throws {
        authRepository.unlockVaultWithNeverlockResult = .failure(BitwardenTestError.example)

        await #expect(throws: BitwardenTestError.example) {
            try await self.subject.savePasswordCredential(request: self.makeRequest(event: .userInitiated))
        }
        #expect(vaultRepository.addCipherCiphers.isEmpty)
    }

    /// `savePasswordCredential(request:)` doesn't return until the added login's identities are in
    /// the identity store, since the extension completes the save request as soon as it returns.
    @Test
    @available(iOS 26.2, *)
    func savePasswordCredential_waitsForUpsert() async throws {
        vaultRepository.addCipherResult = .success(.fixture(id: "new-cipher-id"))
        autofillCredentialService.upsertCredentialsInStoreSuspends = true

        let request = makeRequest(event: .userInitiated)
        let task = Task { try await self.subject.savePasswordCredential(request: request) }

        try await waitForAsync { self.autofillCredentialService.upsertCredentialsInStoreContinuation != nil }
        autofillCredentialService.resumeUpsertCredentialsInStore()
        let result = try await task.value

        #expect(result == .completed)
        #expect(autofillCredentialService.upsertCredentialsInStoreCipherIds == ["new-cipher-id"])
    }

    // MARK: Tests - Generated password filled

    /// `savePasswordCredential(request:)` adds a login for a generated password filled into a form
    /// when no login is for the request, and keeps it as pending for the form's session.
    @Test
    @available(iOS 26.2, *)
    func savePasswordCredential_generatedPasswordFilled_addsPendingLogin() async throws {
        vaultRepository.addCipherResult = .success(.fixture(id: "new-cipher-id"))

        let result = try await subject.savePasswordCredential(
            request: makeRequest(event: .generatedPasswordFilled, username: ""),
        )

        #expect(result == .completed)
        #expect(vaultRepository.addCipherCiphers.first?.login?.password == "new")
        #expect(
            stateService.pendingPasswordSave["1"]
                == PendingPasswordSave(
                    cipherId: "new-cipher-id",
                    kind: .addedLogin,
                    password: "new",
                    sessionId: "session",
                ),
        )
    }

    /// `savePasswordCredential(request:)` doesn't change the existing login a generated password is
    /// filled for, and keeps the password as pending for it until the form is submitted.
    @Test
    @available(iOS 26.2, *)
    func savePasswordCredential_generatedPasswordFilled_existingLogin() async throws {
        setUpdatableLogins([.fixture(id: "existing-cipher-id", login: .fixture(password: "old", username: "user"))])

        let result = try await subject.savePasswordCredential(request: makeRequest(event: .generatedPasswordFilled))

        #expect(result == .completed)
        #expect(vaultRepository.updateCipherCiphers.isEmpty)
        #expect(vaultRepository.addCipherCiphers.isEmpty)
        #expect(
            stateService.pendingPasswordSave["1"]
                == PendingPasswordSave(
                    cipherId: "existing-cipher-id",
                    kind: .existingLogin,
                    password: "new",
                    sessionId: "session",
                ),
        )
    }

    /// `savePasswordCredential(request:)` replaces the pending password when a password is generated
    /// again in the same form, updating the login that was added for it.
    @Test
    @available(iOS 26.2, *)
    func savePasswordCredential_generatedPasswordFilled_regenerated() async throws {
        stateService.pendingPasswordSave["1"] = pendingPasswordSave(kind: .addedLogin, password: "generated")
        vaultRepository.fetchCipherResult = .success(
            .fixture(id: "pending-cipher-id", login: .fixture(password: "generated", username: nil)),
        )

        let result = try await subject.savePasswordCredential(request: makeRequest(event: .generatedPasswordFilled))

        #expect(result == .completed)
        #expect(vaultRepository.updateCipherCiphers.first?.login?.password == "new")
        #expect(vaultRepository.addCipherCiphers.isEmpty)
        #expect(stateService.pendingPasswordSave["1"] == pendingPasswordSave(kind: .addedLogin))
    }

    /// `savePasswordCredential(request:)` replaces the pending password for an existing login when
    /// a password is generated again in the same form, without changing the login.
    @Test
    @available(iOS 26.2, *)
    func savePasswordCredential_generatedPasswordFilled_regenerated_existingLogin() async throws {
        stateService.pendingPasswordSave["1"] = pendingPasswordSave(kind: .existingLogin, password: "generated")

        let result = try await subject.savePasswordCredential(request: makeRequest(event: .generatedPasswordFilled))

        #expect(result == .completed)
        #expect(vaultRepository.updateCipherCiphers.isEmpty)
        #expect(vaultRepository.addCipherCiphers.isEmpty)
        #expect(stateService.pendingPasswordSave["1"] == pendingPasswordSave(kind: .existingLogin))
    }

    // MARK: Tests - With user interaction

    /// `savePasswordCredentialWithUserInteraction(request:)` asks the user to confirm adding a new
    /// login for a submitted form, instead of adding it.
    @Test
    @available(iOS 26.2, *)
    func savePasswordCredentialWithUserInteraction_needsAddConfirmation() async {
        let result = await subject.savePasswordCredentialWithUserInteraction(
            request: makeRequest(event: .formDidDisappear),
        )

        #expect(result == .needsAddConfirmation)
        #expect(!authRepository.unlockVaultWithNeverlockKeyCalled)
        #expect(vaultRepository.addCipherCiphers.isEmpty)
    }

    /// `savePasswordCredentialWithUserInteraction(request:)` clears the form's pending password save
    /// when the user is shown the confirmation to update the existing login, so cancelling it
    /// declines the password.
    @Test
    @available(iOS 26.2, *)
    func savePasswordCredentialWithUserInteraction_needsUpdateConfirmation() async {
        stateService.pendingPasswordSave["1"] = pendingPasswordSave(kind: .existingLogin)
        vaultRepository.fetchCipherResult = .success(
            .fixture(id: "pending-cipher-id", login: .fixture(password: "old", username: "user")),
        )

        let result = await subject.savePasswordCredentialWithUserInteraction(
            request: makeRequest(event: .formDidDisappear),
        )

        guard case let .needsUpdateConfirmation(updatedLogin) = result else {
            Issue.record("Expected the user to confirm the update, got \(result)")
            return
        }
        #expect(updatedLogin.login?.password == "new")
        #expect(stateService.pendingPasswordSave["1"] == nil)
    }

    /// `savePasswordCredentialWithUserInteraction(request:)` saves a generated password filled into
    /// a form without asking the user, since changes can't be sent back to the form.
    @Test
    @available(iOS 26.2, *)
    func savePasswordCredentialWithUserInteraction_generatedPasswordFilled() async {
        vaultRepository.addCipherResult = .success(.fixture(id: "new-cipher-id"))

        let result = await subject.savePasswordCredentialWithUserInteraction(
            request: makeRequest(event: .generatedPasswordFilled),
        )

        #expect(result == .completed)
        #expect(vaultRepository.addCipherCiphers.count == 1)
    }

    /// `savePasswordCredentialWithUserInteraction(request:)` logs the error and asks the user to
    /// confirm adding a new login when handling the request fails.
    @Test
    @available(iOS 26.2, *)
    func savePasswordCredentialWithUserInteraction_error() async {
        stateService.pendingPasswordSaveError = BitwardenTestError.example

        let result = await subject.savePasswordCredentialWithUserInteraction(
            request: makeRequest(event: .userInitiated),
        )

        #expect(result == .needsAddConfirmation)
        #expect(errorReporter.errors as? [BitwardenTestError] == [.example])
    }

    // MARK: Private

    /// Returns a save-password request for the test.
    ///
    /// - Parameters:
    ///   - event: The event that triggered the request.
    ///   - title: The title of the credential.
    ///   - uri: The URI of the credential.
    ///   - username: The username of the credential.
    /// - Returns: The save-password request, with the password `new` and the session `session`.
    ///
    @available(iOS 26.2, *)
    private func makeRequest(
        event: ASSavePasswordRequest.Event,
        title: String? = nil,
        uri: String = "https://example.com",
        username: String = "user",
    ) -> ASSavePasswordRequest {
        ASSavePasswordRequest(
            serviceIdentifier: ASCredentialServiceIdentifier(identifier: uri, type: .URL),
            credential: ASPasswordCredential(user: username, password: "new"),
            title: title,
            sessionID: "session",
            event: event,
        )
    }

    /// Returns a pending password save for the test.
    ///
    /// - Parameters:
    ///   - kind: What the pending password belongs to.
    ///   - password: The pending password.
    ///   - sessionId: The form session.
    /// - Returns: The pending password save for the login `pending-cipher-id`.
    ///
    private func pendingPasswordSave(
        kind: PendingPasswordSave.Kind,
        password: String = "new",
        sessionId: String = "session",
    ) -> PendingPasswordSave {
        PendingPasswordSave(cipherId: "pending-cipher-id", kind: kind, password: password, sessionId: sessionId)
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
