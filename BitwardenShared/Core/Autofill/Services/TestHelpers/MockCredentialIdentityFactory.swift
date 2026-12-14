import AuthenticationServices
import BitwardenSdk
import TestHelpers

@testable import BitwardenShared

class MockCredentialIdentityFactory: CredentialIdentityFactory {
    var createCredentialIdentitiesMocker = InvocationMockerWithThrowingResult<CipherView, [CredentialIdentity]>()
        .throwing(BitwardenTestError.example)
    // swiftlint:disable:next identifier_name
    var tryCreatePasswordCredentialIdentityResult: ASPasswordCredentialIdentity?
    var excludeDesktopAppURIs: Bool?

    @available(iOS 17.0, *)
    func createCredentialIdentities(
        from cipher: BitwardenSdk.CipherView,
        accountHasPremium: Bool,
        excludeDesktopAppURIs: Bool,
    ) async -> [any ASCredentialIdentity] {
        self.excludeDesktopAppURIs = excludeDesktopAppURIs
        do {
            return try createCredentialIdentitiesMocker.invoke(param: cipher)
                .compactMap(\.asCredentialIdentity)
        } catch {
            return []
        }
    }

    func tryCreatePasswordCredentialIdentity(
        from cipher: BitwardenSdk.CipherView,
        excludeDesktopAppURIs: Bool,
    ) -> ASPasswordCredentialIdentity? {
        self.excludeDesktopAppURIs = excludeDesktopAppURIs
        return tryCreatePasswordCredentialIdentityResult
    }
}
