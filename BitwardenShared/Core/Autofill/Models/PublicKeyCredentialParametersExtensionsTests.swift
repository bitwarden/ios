import BitwardenSdk
import XCTest

@testable import BitwardenShared

class PublicKeyCredentialParametersExtensionsTests: BitwardenTestCase {
    let publicKeyType = "public-key"

    // MARK: Tests

    /// `es256Algorithm` returns -7.
    func test_es256Algorithm() throws {
        XCTAssertEqual(PublicKeyCredentialParameters.es256Algorithm, -7)
    }

    /// `es384Algorithm` returns -35.
    func test_es384Algorithm() throws {
        XCTAssertEqual(PublicKeyCredentialParameters.es384Algorithm, -35)
    }

    /// `es512Algorithm` returns -36.
    func test_es512Algorithm() throws {
        XCTAssertEqual(PublicKeyCredentialParameters.es512Algorithm, -36)
    }

    /// `mlDsa44Algorithm` returns -48.
    func test_mlDsa44Algorithm() throws {
        XCTAssertEqual(PublicKeyCredentialParameters.mlDsa44Algorithm, -48)
    }

    /// `mlDsa65Algorithm` returns -49.
    func test_mlDsa65Algorithm() throws {
        XCTAssertEqual(PublicKeyCredentialParameters.mlDsa65Algorithm, -49)
    }

    /// `mlDsa44Algorithm` returns -50.
    func test_mlDsa87Algorithm() throws {
        XCTAssertEqual(PublicKeyCredentialParameters.mlDsa87Algorithm, -50)
    }

    /// `rs256Algorithm` returns -257.
    func test_rs256Algorithm() throws {
        XCTAssertEqual(PublicKeyCredentialParameters.rs256Algorithm, -257)
    }

    /// `static es256()` returns an object with "public-key" and ES256 algorithm (-7).
    func test_es256() throws {
        let result = PublicKeyCredentialParameters.es256()
        XCTAssertEqual(result.ty, publicKeyType)
        XCTAssertEqual(result.alg, -7)
    }

    /// `static es384()` returns an object with "public-key" and ES384 algorithm (-35).
    func test_es384() throws {
        let result = PublicKeyCredentialParameters.es384()
        XCTAssertEqual(result.ty, publicKeyType)
        XCTAssertEqual(result.alg, -35)
    }

    /// `static es512()` returns an object with "public-key" and ES512 algorithm (-36).
    func test_es512() throws {
        let result = PublicKeyCredentialParameters.es512()
        XCTAssertEqual(result.ty, publicKeyType)
        XCTAssertEqual(result.alg, -36)
    }

    /// `static mlDsa44()` returns an object with "public-key" and ML-DSA-44 algorithm (-48).
    func test_mlDsa44() throws {
        let result = PublicKeyCredentialParameters.mlDsa44()
        XCTAssertEqual(result.ty, publicKeyType)
        XCTAssertEqual(result.alg, -48)
    }

    /// `static mlDsa65()` returns an object with "public-key" and ML-DSA-65 algorithm (-49).
    func test_mlDsa65() throws {
        let result = PublicKeyCredentialParameters.mlDsa65()
        XCTAssertEqual(result.ty, publicKeyType)
        XCTAssertEqual(result.alg, -49)
    }

    /// `static mlDsa87()` returns an object with "public-key" and ML-DSA-87 algorithm (-50).
    func test_mlDsa87() throws {
        let result = PublicKeyCredentialParameters.mlDsa87()
        XCTAssertEqual(result.ty, publicKeyType)
        XCTAssertEqual(result.alg, -50)
    }

    /// `static rs256()` returns an object with "public-key" and RS256 algorithm (-257).
    func test_rs256() throws {
        let result = PublicKeyCredentialParameters.rs256()
        XCTAssertEqual(result.ty, publicKeyType)
        XCTAssertEqual(result.alg, -257)
    }
}
