import AuthenticationServices
import BitwardenKit
import BitwardenSdk
import XCTest

@testable import BitwardenShared
@testable import BitwardenSharedMocks

class ASPasskeyCredentialRequestExtensionsTests: BitwardenTestCase {
    // MARK: Tests

    /// `excludedCredentialsList()` gets the excluded credential list using the
    /// `PublicKeyCredentialDescriptor`.
    func test_excludedCredentialsList() throws {
        guard #available(iOS 17.0, *) else {
            throw XCTSkip("Skipped on iOS < 17.0")
        }
        let data = Data(repeating: 2, count: 16)
        let request = MockASPasskeyCredentialRequest(
            credentialIdentity: .fixture(),
            clientDataHash: Data(capacity: 16),
            userVerificationPreference: .preferred,
            supportedAlgorithms: [-7],
        )
        request.setExcludedCredentials([
            ASAuthorizationPlatformPublicKeyCredentialDescriptor(credentialID: data),
        ])
        let excludedList = request.excludedCredentialsList()
        guard #available(iOS 18.0, *) else {
            XCTAssertNil(excludedList)
            return
        }
        XCTAssertEqual(excludedList?.count, 1)

        let excludedCredential = try XCTUnwrap(excludedList?.first)
        XCTAssertEqual(excludedCredential.id, data)
        XCTAssertEqual(excludedCredential.ty, Constants.defaultFido2PublicKeyCredentialType)
        XCTAssertNil(excludedCredential.transports)
    }

    /// `excludedCredentialsList()` returns `nil` when the request excluded credentials are empty.
    func test_excludedCredentialsList_nilWhenEmpty() throws {
        guard #available(iOS 17.0, *) else {
            throw XCTSkip("Skipped on iOS < 17.0")
        }
        let request = MockASPasskeyCredentialRequest(
            credentialIdentity: .fixture(),
            clientDataHash: Data(capacity: 16),
            userVerificationPreference: .preferred,
            supportedAlgorithms: [-7],
        )
        request.setExcludedCredentials([])
        let excludedList = request.excludedCredentialsList()
        XCTAssertNil(excludedList)
    }

    /// `excludedCredentialsList()` returns `nil` when the request excluded credentials are `nil`.
    func test_excludedCredentialsList_nilWhenNil() throws {
        guard #available(iOS 17.0, *) else {
            throw XCTSkip("Skipped on iOS < 17.0")
        }
        let request = MockASPasskeyCredentialRequest(
            credentialIdentity: .fixture(),
            clientDataHash: Data(capacity: 16),
            userVerificationPreference: .preferred,
            supportedAlgorithms: [-7],
        )
        request.setExcludedCredentials(nil)
        let excludedList = request.excludedCredentialsList()
        XCTAssertNil(excludedList)
    }

    /// `getPublicKeyCredentialParams` returns ES256 when
    /// supported algorithms is empty.
    func test_getPublicKeyCredentialParams_empty() throws {
        guard #available(iOS 17.0, *) else {
            throw XCTSkip("Skipped on iOS < 17.0")
        }
        let subject = ASPasskeyCredentialRequest(
            credentialIdentity: .fixture(),
            clientDataHash: Data(capacity: 16),
            userVerificationPreference: .discouraged,
            supportedAlgorithms: [ASCOSEAlgorithmIdentifier]([]),
        )
        let result = subject.getPublicKeyCredentialParams()
        XCTAssertEqual(result.count, 1)
        XCTAssertEqual(result[0].ty, "public-key")
        XCTAssertEqual(result[0].alg, -7) // ES256
    }

    /// `getPublicKeyCredentialParams` returns every algorithm in the request in the same order,
    /// including ones that the app has no specific knowledge of.
    func test_getPublicKeyCredentialParams_passesThroughAllAlgorithms() throws {
        guard #available(iOS 17.0, *) else {
            throw XCTSkip("Skipped on iOS < 17.0")
        }
        // A mix of registered (e.g. ES256, RS256, ML-DSA-87) and unregistered algorithm identifiers.
        let algorithms = [-65000, -50, -257, -7, 0, -36]
        let subject = ASPasskeyCredentialRequest(
            credentialIdentity: .fixture(),
            clientDataHash: Data(capacity: 16),
            userVerificationPreference: .discouraged,
            supportedAlgorithms: algorithms.map { ASCOSEAlgorithmIdentifier(rawValue: $0) },
        )
        let result = subject.getPublicKeyCredentialParams()
        XCTAssertEqual(result.map(\.alg), algorithms.map(Int64.init))
        XCTAssertTrue(result.allSatisfy { $0.ty == "public-key" })
    }
}
