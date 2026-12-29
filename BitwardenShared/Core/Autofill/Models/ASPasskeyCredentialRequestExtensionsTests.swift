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
        XCTAssertEqual(result[0].alg, PublicKeyCredentialParameters.es256Algorithm)
    }

    /// `getPublicKeyCredentialParams` returns ES256 when
    /// supported algorithms contains ES256.
    func test_getPublicKeyCredentialParams_es256() throws {
        guard #available(iOS 17.0, *) else {
            throw XCTSkip("Skipped on iOS < 17.0")
        }
        let subject = ASPasskeyCredentialRequest(
            credentialIdentity: .fixture(),
            clientDataHash: Data(capacity: 16),
            userVerificationPreference: .discouraged,
            supportedAlgorithms: [
                ASCOSEAlgorithmIdentifier(rawValue: -257),
                ASCOSEAlgorithmIdentifier.ES256,
                ASCOSEAlgorithmIdentifier(rawValue: 0),
            ],
        )
        let result = subject.getPublicKeyCredentialParams()
        XCTAssert(result.count == 1)
        XCTAssert(result.allSatisfy { $0.ty == "public-key" })
        XCTAssert(result[0].alg == PublicKeyCredentialParameters.es256Algorithm)
    }

    /// `getPublicKeyCredentialParams` returns ES384 when
    /// supported algorithms contains ES384.
    func test_getPublicKeyCredentialParams_es384() throws {
        guard #available(iOS 17.0, *) else {
            throw XCTSkip("Skipped on iOS < 17.0")
        }
        let subject = ASPasskeyCredentialRequest(
            credentialIdentity: .fixture(),
            clientDataHash: Data(capacity: 16),
            userVerificationPreference: .discouraged,
            supportedAlgorithms: [
                ASCOSEAlgorithmIdentifier(rawValue: -257),
                ASCOSEAlgorithmIdentifier(rawValue: -35),
                ASCOSEAlgorithmIdentifier(rawValue: 0),
            ],
        )
        let result = subject.getPublicKeyCredentialParams()
        XCTAssertEqual(result.count, 1)
        XCTAssertTrue(result.allSatisfy { $0.ty == "public-key" })
        XCTAssertEqual(result[0].alg, PublicKeyCredentialParameters.es384Algorithm)
    }

    /// `getPublicKeyCredentialParams` returns ES512 when
    /// supported algorithms contains ES512.
    func test_getPublicKeyCredentialParams_es512() throws {
        guard #available(iOS 17.0, *) else {
            throw XCTSkip("Skipped on iOS < 17.0")
        }
        let subject = ASPasskeyCredentialRequest(
            credentialIdentity: .fixture(),
            clientDataHash: Data(capacity: 16),
            userVerificationPreference: .discouraged,
            supportedAlgorithms: [
                ASCOSEAlgorithmIdentifier(rawValue: -257),
                ASCOSEAlgorithmIdentifier(rawValue: -36),
                ASCOSEAlgorithmIdentifier(rawValue: 0),
            ],
        )
        let result = subject.getPublicKeyCredentialParams()
        XCTAssertEqual(result.count, 1)
        XCTAssertTrue(result.allSatisfy { $0.ty == "public-key" })
        XCTAssertEqual(result[0].alg, PublicKeyCredentialParameters.es512Algorithm)
    }

    /// `getPublicKeyCredentialParams` returns ML-DSA-44 when
    /// supported algorithms contains ML-DSA-44.
    func test_getPublicKeyCredentialParams_mlDsa44() throws {
        guard #available(iOS 17.0, *) else {
            throw XCTSkip("Skipped on iOS < 17.0")
        }
        let subject = ASPasskeyCredentialRequest(
            credentialIdentity: .fixture(),
            clientDataHash: Data(capacity: 16),
            userVerificationPreference: .discouraged,
            supportedAlgorithms: [
                ASCOSEAlgorithmIdentifier(rawValue: -257),
                ASCOSEAlgorithmIdentifier(rawValue: -48),
                ASCOSEAlgorithmIdentifier(rawValue: 0),
            ],
        )
        let result = subject.getPublicKeyCredentialParams()
        XCTAssertEqual(result.count, 1)
        XCTAssertTrue(result.allSatisfy { $0.ty == "public-key" })
        XCTAssertEqual(result[0].alg, PublicKeyCredentialParameters.mlDsa44Algorithm)
    }

    /// `getPublicKeyCredentialParams` returns ML-DSA-65 when
    /// supported algorithms contains ML-DSA-65.
    func test_getPublicKeyCredentialParams_mlDsa65() throws {
        guard #available(iOS 17.0, *) else {
            throw XCTSkip("Skipped on iOS < 17.0")
        }
        let subject = ASPasskeyCredentialRequest(
            credentialIdentity: .fixture(),
            clientDataHash: Data(capacity: 16),
            userVerificationPreference: .discouraged,
            supportedAlgorithms: [
                ASCOSEAlgorithmIdentifier(rawValue: -257),
                ASCOSEAlgorithmIdentifier(rawValue: -49),
                ASCOSEAlgorithmIdentifier(rawValue: 0),
            ],
        )
        let result = subject.getPublicKeyCredentialParams()
        XCTAssertEqual(result.count, 1)
        XCTAssertTrue(result.allSatisfy { $0.ty == "public-key" })
        XCTAssertEqual(result[0].alg, PublicKeyCredentialParameters.mlDsa65Algorithm)
    }

    /// `getPublicKeyCredentialParams` returns ML-DSA-87 when
    /// supported algorithms contains ML-DSA-87.
    func test_getPublicKeyCredentialParams_mlDsa87() throws {
        guard #available(iOS 17.0, *) else {
            throw XCTSkip("Skipped on iOS < 17.0")
        }
        let subject = ASPasskeyCredentialRequest(
            credentialIdentity: .fixture(),
            clientDataHash: Data(capacity: 16),
            userVerificationPreference: .discouraged,
            supportedAlgorithms: [
                ASCOSEAlgorithmIdentifier(rawValue: -257),
                ASCOSEAlgorithmIdentifier(rawValue: -50),
                ASCOSEAlgorithmIdentifier(rawValue: 0),
            ],
        )
        let result = subject.getPublicKeyCredentialParams()
        XCTAssertEqual(result.count, 1)
        XCTAssertTrue(result.allSatisfy { $0.ty == "public-key" })
        XCTAssertEqual(result[0].alg, PublicKeyCredentialParameters.mlDsa87Algorithm)
    }

    /// `getPublicKeyCredentialParams` returns supported credentials in the order they appear in
    /// supported algorithms when both are supported.
    func test_getPublicKeyCredentialParams_preservesOrder() throws {
        guard #available(iOS 17.0, *) else {
            throw XCTSkip("Skipped on iOS < 17.0")
        }
        let subject = ASPasskeyCredentialRequest(
            credentialIdentity: .fixture(),
            clientDataHash: Data(capacity: 16),
            userVerificationPreference: .discouraged,
            supportedAlgorithms: [
                ASCOSEAlgorithmIdentifier(rawValue: -36),
                ASCOSEAlgorithmIdentifier(rawValue: -35),
                ASCOSEAlgorithmIdentifier(rawValue: -257),
                ASCOSEAlgorithmIdentifier.ES256,
            ],
        )
        let result = subject.getPublicKeyCredentialParams()
        XCTAssertEqual(result.count, 3)
        XCTAssertTrue(result.allSatisfy { $0.ty == "public-key" })
        XCTAssertEqual(result[0].alg, PublicKeyCredentialParameters.es512Algorithm)
        XCTAssertEqual(result[1].alg, PublicKeyCredentialParameters.es384Algorithm)
        XCTAssertEqual(result[2].alg, PublicKeyCredentialParameters.es256Algorithm)
    }

    /// `getPublicKeyCredentialParams` returns empty when
    /// supported algorithms is not empty but doesn't contain ES256 or ES384.
    func test_getPublicKeyCredentialParams_noSupportedAlgorithms() throws {
        guard #available(iOS 17.0, *) else {
            throw XCTSkip("Skipped on iOS < 17.0")
        }
        let subject = ASPasskeyCredentialRequest(
            credentialIdentity: .fixture(),
            clientDataHash: Data(capacity: 16),
            userVerificationPreference: .discouraged,
            supportedAlgorithms: [
                ASCOSEAlgorithmIdentifier(rawValue: -257),
                ASCOSEAlgorithmIdentifier(rawValue: 0),
            ],
        )
        let result = subject.getPublicKeyCredentialParams()
        XCTAssertTrue(result.isEmpty)
    }
}
