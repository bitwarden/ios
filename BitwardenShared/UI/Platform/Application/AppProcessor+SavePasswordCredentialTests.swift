// swiftlint:disable:this file_name
import AuthenticationServices
import BitwardenKit
import BitwardenKitMocks
import Combine
import TestHelpers
import Testing

@testable import BitwardenShared
@testable import BitwardenSharedMocks

// MARK: - AppProcessorSavePasswordCredentialTests

/// Tests for `AppProcessor` handling save-password requests from the AutoFill extension.
@MainActor
final class AppProcessorSavePasswordCredentialTests {
    // MARK: Properties

    let appModule: MockAppModule
    let authRepository: MockAuthRepository
    let errorReporter: MockErrorReporter
    /// The `SavePasswordRequest` expected for `makeRequest()`.
    let expectedRequest = SavePasswordRequest(
        event: .formDidDisappear,
        password: "new",
        sessionId: "session",
        title: "Example",
        uri: "https://example.com",
        username: "user",
    )
    let savePasswordRepository: MockSavePasswordRepository
    let serverCommunicationConfigAPIService: MockServerCommunicationConfigAPIService
    let subject: AppProcessor

    // MARK: Initialization

    init() {
        appModule = MockAppModule()
        appModule.appCoordinator = MockCoordinator()
        appModule.authRouter = MockRouter(routeForEvent: { _ in .landing })
        authRepository = MockAuthRepository()
        errorReporter = MockErrorReporter()
        savePasswordRepository = MockSavePasswordRepository()
        savePasswordRepository.savePasswordReturnValue = .completed
        serverCommunicationConfigAPIService = MockServerCommunicationConfigAPIService()
        serverCommunicationConfigAPIService.acquireCookiesPublisherReturnValue =
            CurrentValueSubject<String?, Never>(nil).eraseToAnyPublisher()

        subject = AppProcessor(
            appModule: appModule,
            services: ServiceContainer.withMocks(
                authRepository: authRepository,
                errorReporter: errorReporter,
                savePasswordRepository: savePasswordRepository,
                serverCommunicationConfigAPIService: serverCommunicationConfigAPIService,
            ),
        )
    }

    // MARK: Tests

    /// `savePasswordCredential(request:)` unlocks the vault and saves the request without user
    /// interaction.
    @Test
    @available(iOS 26.2, *)
    func savePasswordCredential() async throws {
        savePasswordRepository.savePasswordReturnValue = .needsUpdateConfirmation(.fixture(id: "1"))

        let result = try await subject.savePasswordCredential(request: makeRequest())

        #expect(result == .needsUpdateConfirmation(.fixture(id: "1")))
        #expect(authRepository.unlockVaultWithNeverlockKeyCalled)
        #expect(savePasswordRepository.savePasswordReceivedArguments?.request == expectedRequest)
        #expect(savePasswordRepository.savePasswordReceivedArguments?.userInteraction == false)
    }

    /// `savePasswordCredential(request:)` throws without saving the request when unlocking the vault
    /// fails.
    @Test
    @available(iOS 26.2, *)
    func savePasswordCredential_unlockError() async {
        authRepository.unlockVaultWithNeverlockResult = .failure(BitwardenTestError.example)

        await #expect(throws: BitwardenTestError.example) {
            _ = try await self.subject.savePasswordCredential(request: self.makeRequest())
        }
        #expect(!savePasswordRepository.savePasswordCalled)
    }

    /// `savePasswordCredentialWithUserInteraction(request:)` saves the request with user
    /// interaction, without unlocking the vault again.
    @Test
    @available(iOS 26.2, *)
    func savePasswordCredentialWithUserInteraction() async {
        let result = await subject.savePasswordCredentialWithUserInteraction(request: makeRequest())

        #expect(result == .completed)
        #expect(!authRepository.unlockVaultWithNeverlockKeyCalled)
        #expect(savePasswordRepository.savePasswordReceivedArguments?.request == expectedRequest)
        #expect(savePasswordRepository.savePasswordReceivedArguments?.userInteraction == true)
    }

    /// `savePasswordCredentialWithUserInteraction(request:)` logs the error and asks the user to
    /// confirm adding a new login when saving the request fails.
    @Test
    @available(iOS 26.2, *)
    func savePasswordCredentialWithUserInteraction_error() async {
        savePasswordRepository.savePasswordThrowableError = BitwardenTestError.example

        let result = await subject.savePasswordCredentialWithUserInteraction(request: makeRequest())

        #expect(result == .needsAddConfirmation)
        #expect(errorReporter.errors as? [BitwardenTestError] == [.example])
    }

    // MARK: Private

    /// Returns a save-password request for the test.
    ///
    /// - Returns: A `.formDidDisappear` save-password request.
    ///
    @available(iOS 26.2, *)
    private func makeRequest() -> ASSavePasswordRequest {
        ASSavePasswordRequest(
            serviceIdentifier: ASCredentialServiceIdentifier(identifier: "https://example.com", type: .URL),
            credential: ASPasswordCredential(user: "user", password: "new"),
            title: "Example",
            sessionID: "session",
            event: .formDidDisappear,
        )
    }
}
