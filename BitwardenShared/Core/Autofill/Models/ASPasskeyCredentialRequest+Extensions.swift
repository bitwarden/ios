import AuthenticationServices
import BitwardenKit
import BitwardenSdk

@available(iOSApplicationExtension 17.0, *)
extension ASPasskeyCredentialRequest {
    // MARK: Methods

    /// Gets the excluded credentials list from this request.
    /// - Returns: An array of `PublicKeyCredentialDescriptor` for excluded credentials based on this request.
    func excludedCredentialsList() -> [PublicKeyCredentialDescriptor]? {
        guard #available(iOS 18.0, *),
              let excludedCredentials,
              !excludedCredentials.isEmpty else {
            return nil
        }

        return excludedCredentials.map { PublicKeyCredentialDescriptor(from: $0) }
    }

    /// Gets an array of the `PublicKeyCredentialParameters` based on this request.
    ///
    /// Every algorithm in the request is passed through, preserving the order of preference from the
    /// request. The SDK selects from the algorithms that it supports, so they aren't filtered here. If
    /// the request doesn't specify any algorithms, ES256 is used as the default.
    ///
    /// - Returns: An array of `PublicKeyCredentialParameters`.
    func getPublicKeyCredentialParams() -> [PublicKeyCredentialParameters] {
        let algorithms = supportedAlgorithms.isEmpty ? [.ES256] : supportedAlgorithms
        return algorithms.map { algorithm in
            PublicKeyCredentialParameters(
                ty: Constants.defaultFido2PublicKeyCredentialType,
                alg: Int64(algorithm.rawValue),
            )
        }
    }
}
