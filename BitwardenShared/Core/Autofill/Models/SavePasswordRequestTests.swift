import AuthenticationServices
import Testing

@testable import BitwardenShared

// MARK: - SavePasswordRequestTests

struct SavePasswordRequestTests {
    /// `init(request:)` maps the system's save-password request, including each event and a domain
    /// service identifier normalized to a URI.
    @Test
    @available(iOS 26.2, *)
    func init_request() {
        let events: [(ASSavePasswordRequest.Event, SavePasswordRequest.Event)] = [
            (.formDidDisappear, .formDidDisappear),
            (.generatedPasswordFilled, .generatedPasswordFilled),
            (.userInitiated, .userInitiated),
        ]
        for (systemEvent, event) in events {
            let request = ASSavePasswordRequest(
                serviceIdentifier: ASCredentialServiceIdentifier(identifier: "example.com", type: .domain),
                credential: ASPasswordCredential(user: "user", password: "password"),
                title: nil,
                sessionID: "session",
                event: systemEvent,
            )

            #expect(
                SavePasswordRequest(request: request)
                    == SavePasswordRequest(
                        event: event,
                        password: "password",
                        sessionId: "session",
                        title: nil,
                        uri: "https://example.com",
                        username: "user",
                    ),
            )
        }
    }
}
