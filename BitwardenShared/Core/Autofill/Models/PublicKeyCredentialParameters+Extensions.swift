import BitwardenKit
import BitwardenSdk

extension PublicKeyCredentialParameters {
    static let es256Algorithm: Int64 = -7
    static let es384Algorithm: Int64 = -35
    static let es512Algorithm: Int64 = -36
    static let mlDsa44Algorithm: Int64 = -48
    static let mlDsa65Algorithm: Int64 = -49
    static let mlDsa87Algorithm: Int64 = -50
    static let rs256Algorithm: Int64 = -257

    static func es256() -> PublicKeyCredentialParameters {
        PublicKeyCredentialParameters(ty: Constants.defaultFido2PublicKeyCredentialType, alg: es256Algorithm)
    }

    static func es384() -> PublicKeyCredentialParameters {
        PublicKeyCredentialParameters(ty: Constants.defaultFido2PublicKeyCredentialType, alg: es384Algorithm)
    }

    static func es512() -> PublicKeyCredentialParameters {
        PublicKeyCredentialParameters(ty: Constants.defaultFido2PublicKeyCredentialType, alg: es512Algorithm)
    }

    static func mlDsa44() -> PublicKeyCredentialParameters {
        PublicKeyCredentialParameters(ty: Constants.defaultFido2PublicKeyCredentialType, alg: mlDsa44Algorithm)
    }

    static func mlDsa65() -> PublicKeyCredentialParameters {
        PublicKeyCredentialParameters(ty: Constants.defaultFido2PublicKeyCredentialType, alg: mlDsa65Algorithm)
    }

    static func mlDsa87() -> PublicKeyCredentialParameters {
        PublicKeyCredentialParameters(ty: Constants.defaultFido2PublicKeyCredentialType, alg: mlDsa87Algorithm)
    }

    static func rs256() -> PublicKeyCredentialParameters {
        PublicKeyCredentialParameters(ty: Constants.defaultFido2PublicKeyCredentialType, alg: rs256Algorithm)
    }
}
