import BitwardenSdk
import Foundation

// MARK: - DefaultFido2UserInterface

/// A minimal `Fido2UserInterface` implementation for the SDK-backed passkey scenarios. There's
/// no vault, biometrics, or master password reprompt to mediate here, so this always approves
/// user checks and synthesizes a single throwaway login item for new credentials.
///
final class DefaultFido2UserInterface: Fido2UserInterface, Sendable {
    // MARK: Methods

    /// Always reports the user as present and verified, so the SDK's ceremonies can complete
    /// without a real verification prompt. The user-verified (UV) flag in the resulting
    /// authenticator data is therefore synthetic. That's fine here because these assertions never
    /// reach a real relying party, but this must not be copied into code whose assertions do.
    ///
    func checkUser(options: CheckUserOptions, hint: UiHint) async throws -> CheckUserResult {
        CheckUserResult(userPresent: true, userVerified: true)
    }

    func checkUserAndPickCredentialForCreation(
        options: CheckUserOptions,
        newCredential: Fido2CredentialNewView,
    ) async throws -> CheckUserAndPickCredentialForCreationResult {
        let cipherView = CipherView(
            id: UUID().uuidString,
            organizationId: nil,
            folderId: nil,
            collectionIds: [],
            key: nil,
            name: newCredential.rpName ?? newCredential.rpId,
            notes: nil,
            type: .login,
            login: LoginView(
                username: newCredential.userName,
                password: nil,
                passwordRevisionDate: nil,
                uris: nil,
                totp: nil,
                autofillOnPageLoad: nil,
                fido2Credentials: nil,
            ),
            identity: nil,
            card: nil,
            secureNote: nil,
            sshKey: nil,
            bankAccount: nil,
            driversLicense: nil,
            passport: nil,
            favorite: false,
            reprompt: .none,
            organizationUseTotp: false,
            edit: true,
            permissions: nil,
            viewPassword: true,
            localData: nil,
            attachments: nil,
            attachmentDecryptionFailures: nil,
            fields: nil,
            passwordHistory: nil,
            creationDate: newCredential.creationDate,
            deletedDate: nil,
            revisionDate: newCredential.creationDate,
            archivedDate: nil,
            partial: false,
        )
        return CheckUserAndPickCredentialForCreationResult(
            cipher: CipherViewWrapper(cipher: cipherView),
            checkUserResult: CheckUserResult(userPresent: true, userVerified: true),
        )
    }

    /// Reports that no user-verification method (biometrics, PIN or master password) is set up,
    /// since the TestHarness has none. This doesn't stop `checkUser` from reporting the user as
    /// verified; see its documentation for why that's acceptable here.
    ///
    func isVerificationEnabled() -> Bool {
        false
    }

    func pickCredentialForAuthentication(availableCredentials: [CipherView]) async throws -> CipherViewWrapper {
        guard availableCredentials.count == 1, let onlyCredential = availableCredentials.first else {
            throw availableCredentials.isEmpty
                ? PasskeyError.noMatchingCredential
                : PasskeyError.ambiguousCredential
        }
        return CipherViewWrapper(cipher: onlyCredential)
    }
}
