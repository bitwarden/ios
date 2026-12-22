import AuthenticationServices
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
    /// The request's supported algorithms are mapped to their corresponding parameters, preserving
    /// the order of preference from the request. Algorithms that aren't supported are omitted. If the
    /// request doesn't specify any algorithms, ES256 is used as the default.
    ///
    /// - Returns: An array of `PublicKeyCredentialParameters`.
    func getPublicKeyCredentialParams() -> [PublicKeyCredentialParameters] {
        guard !supportedAlgorithms.isEmpty else {
            return [PublicKeyCredentialParameters.es256()]
        }

        return supportedAlgorithms.compactMap { algorithm in
            switch Int64(algorithm.rawValue) {
            case PublicKeyCredentialParameters.es256Algorithm:
                PublicKeyCredentialParameters.es256()
            case PublicKeyCredentialParameters.es384Algorithm:
                PublicKeyCredentialParameters.es384()
            case PublicKeyCredentialParameters.es512Algorithm:
                PublicKeyCredentialParameters.es512()
            case PublicKeyCredentialParameters.mlDsa44Algorithm:
                PublicKeyCredentialParameters.mlDsa44()
            case PublicKeyCredentialParameters.mlDsa65Algorithm:
                PublicKeyCredentialParameters.mlDsa65()
            case PublicKeyCredentialParameters.mlDsa87Algorithm:
                PublicKeyCredentialParameters.mlDsa87()
            default:
                nil
            }
        }
    }
}
