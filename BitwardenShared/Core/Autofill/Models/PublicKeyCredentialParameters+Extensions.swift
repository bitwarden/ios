import BitwardenKit
import BitwardenSdk

extension PublicKeyCredentialParameters {
    static let es256Algorithm: Int64 = -7
    static let es384Algorithm: Int64 = -35
    static let es512Algorithm: Int64 = -36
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

    static func rs256() -> PublicKeyCredentialParameters {
        PublicKeyCredentialParameters(ty: Constants.defaultFido2PublicKeyCredentialType, alg: rs256Algorithm)
    }
}
