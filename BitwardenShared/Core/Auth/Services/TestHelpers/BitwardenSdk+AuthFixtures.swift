// swiftlint:disable:this file_name

import BitwardenSdk
import Foundation

@testable import BitwardenShared

extension BitwardenSdk.AuthenticatorAssertionResponse {
    static func fixture(
        clientDataJson: Data = Data(capacity: 37),
        authenticatorData: Data = Data(capacity: 37),
        signature: Data = Data(capacity: 64),
        userHandle: Data = Data(capacity: 64),
    ) -> BitwardenSdk.AuthenticatorAssertionResponse {
        .init(
            clientDataJson: clientDataJson,
            authenticatorData: authenticatorData,
            signature: signature,
            userHandle: userHandle,
        )
    }
}

extension BitwardenSdk.AuthenticatorAttestationResponse {
    static func fixture(
        clientDataJson: Data = Data(capacity: 37),
        authenticatorData: Data = Data(capacity: 37),
        publicKey: Data? = nil,
        publicKeyAlgorithm: Int64 = -7,
        attestationObject: Data = Data(capacity: 64),
        transports: [String]? = nil,
    ) -> BitwardenSdk.AuthenticatorAttestationResponse {
        .init(
            clientDataJson: clientDataJson,
            authenticatorData: authenticatorData,
            publicKey: publicKey,
            publicKeyAlgorithm: publicKeyAlgorithm,
            attestationObject: attestationObject,
            transports: transports,
        )
    }
}

extension BitwardenSdk.ClientExtensionResults {
    static func fixture(
        credProps: BitwardenSdk.CredPropsResult? = nil,
    ) -> BitwardenSdk.ClientExtensionResults {
        .init(credProps: credProps)
    }
}

extension BitwardenSdk.GetAssertionResult {
    static func fixture(
        credentialId: Data = Data(capacity: 16),
        authenticatorData: Data = Data(capacity: 37),
        signature: Data = Data(capacity: 64),
        userHandle: Data = Data(capacity: 64),
        selectedCredential: SelectedCredential = .fixture(),
        extensions: GetAssertionExtensionsOutput = .init(prf: nil),
    ) -> BitwardenSdk.GetAssertionResult {
        .init(
            credentialId: credentialId,
            authenticatorData: authenticatorData,
            signature: signature,
            userHandle: userHandle,
            selectedCredential: selectedCredential,
            extensions: extensions,
        )
    }
}

extension BitwardenSdk.JitMasterPasswordRegistrationResponse {
    static func fixture(
        accountCryptographicState: WrappedAccountCryptographicState = .fixtureV2(),
        masterPasswordUnlock: BitwardenSdk.MasterPasswordUnlockData = MasterPasswordUnlockData(
            kdf: .pbkdf2(iterations: 600_000),
            masterKeyWrappedUserKey: "MASTER_KEY_WRAPPED_USER_KEY",
            salt: "SALT",
        ),
        userKey: String = "USER_KEY",
    ) -> BitwardenSdk.JitMasterPasswordRegistrationResponse {
        .init(
            accountCryptographicState: accountCryptographicState,
            masterPasswordUnlock: masterPasswordUnlock,
            userKey: userKey,
        )
    }
}

extension BitwardenSdk.MakeCredentialResult {
    static func fixture(
        authenticatorData: Data = Data(capacity: 37),
        attestationObject: Data = Data(capacity: 37),
        credentialId: Data = Data(capacity: 16),
        extensions: MakeCredentialExtensionsOutput = .init(prf: nil),
    ) -> BitwardenSdk.MakeCredentialResult {
        .init(
            authenticatorData: authenticatorData,
            attestationObject: attestationObject,
            credentialId: credentialId,
            extensions: extensions,
        )
    }
}

extension BitwardenSdk.PublicKeyCredentialAuthenticatorAssertionResponse {
    static func fixture(
        id: String = "1",
        rawId: Data = Data(capacity: 16),
        type: String = "webauthn.get",
        authenticatorAttachment: String? = nil,
        clientExtensionResults: ClientExtensionResults = .fixture(),
        response: AuthenticatorAssertionResponse = .fixture(),
        selectedCredential: SelectedCredential = .fixture(),
    ) -> BitwardenSdk.PublicKeyCredentialAuthenticatorAssertionResponse {
        .init(
            id: id,
            rawId: rawId,
            ty: type,
            authenticatorAttachment: authenticatorAttachment,
            clientExtensionResults: clientExtensionResults,
            response: response,
            selectedCredential: selectedCredential,
        )
    }
}

extension BitwardenSdk.PublicKeyCredentialAuthenticatorAttestationResponse {
    static func fixture(
        id: String = "1",
        rawId: Data = Data(capacity: 16),
        type: String = "webauthn.create",
        authenticatorAttachment: String? = nil,
        clientExtensionResults: ClientExtensionResults = .fixture(),
        response: AuthenticatorAttestationResponse = .fixture(),
        selectedCredential: SelectedCredential = .fixture(),
    ) -> BitwardenSdk.PublicKeyCredentialAuthenticatorAttestationResponse {
        .init(
            id: id,
            rawId: rawId,
            ty: type,
            authenticatorAttachment: authenticatorAttachment,
            clientExtensionResults: clientExtensionResults,
            response: response,
            selectedCredential: selectedCredential,
        )
    }
}

extension BitwardenSdk.SelectedCredential {
    static func fixture(
        cipherView: CipherView = .fixture(),
        credential: Fido2CredentialView = .fixture(),
    ) -> BitwardenSdk.SelectedCredential {
        .init(cipher: .fixture(), credential: .fixture())
    }
}

extension BitwardenSdk.UpdateKdfResponse {
    static func fixture(
        masterPasswordAuthenticationData: MasterPasswordAuthenticationData = MasterPasswordAuthenticationData(
            kdf: .pbkdf2(iterations: 600_000),
            salt: "AUTHENTICATION_SALT",
            masterPasswordAuthenticationHash: "MASTER_PASSWORD_AUTHENTICATION_HASH",
        ),
        masterPasswordUnlockData: MasterPasswordUnlockData = MasterPasswordUnlockData(
            kdf: .pbkdf2(iterations: 600_000),
            masterKeyWrappedUserKey: "MASTER_KEY_WRAPPED_USER_KEY",
            salt: "UNLOCK_SALT",
            containedKeyId: "0123456789abcdef0123456789abcdef",
        ),
        oldMasterPasswordAuthenticationData: MasterPasswordAuthenticationData = MasterPasswordAuthenticationData(
            kdf: .pbkdf2(iterations: 600_000),
            salt: "OLD_SALT",
            masterPasswordAuthenticationHash: "OLD_MASTER_PASSWORD_AUTHENTICATION_HASH",
        ),
    ) -> UpdateKdfResponse {
        UpdateKdfResponse(
            masterPasswordAuthenticationData: masterPasswordAuthenticationData,
            masterPasswordUnlockData: masterPasswordUnlockData,
            oldMasterPasswordAuthenticationData: oldMasterPasswordAuthenticationData,
        )
    }
}

extension BitwardenSdk.Fido2CredentialAutofillView {
    static let defaultRpId = "myApp.com"

    static func fixture(
        credentialId: Data = Data(capacity: 16),
        cipherId: String = "1",
        rpId: String = defaultRpId,
        userNameForUi: String? = nil,
        userHandle: Data = Data(capacity: 64),
        hasCounter: Bool = false,
    ) -> BitwardenSdk.Fido2CredentialAutofillView {
        .init(
            credentialId: credentialId,
            cipherId: cipherId,
            rpId: rpId,
            userNameForUi: userNameForUi,
            userHandle: userHandle,
            hasCounter: hasCounter,
        )
    }
}

extension BitwardenSdk.Fido2CredentialNewView {
    static let defaultRpId = "myApp.com"

    static func fixture(
        credentialId: String = "",
        keyType: String = "",
        keyAlgorithm: String = "",
        keyCurve: String = "",
        rpId: String = defaultRpId,
        userHandle: String? = nil,
        userName: String? = nil,
        counter: String = "0",
        rpName: String? = nil,
        userDisplayName: String? = nil,
        creationDate: DateTime = DateTime.distantPast,
    ) -> BitwardenSdk.Fido2CredentialNewView {
        .init(
            credentialId: credentialId,
            keyType: keyType,
            keyAlgorithm: keyAlgorithm,
            keyCurve: keyCurve,
            rpId: rpId,
            userHandle: userHandle,
            userName: userName,
            counter: counter,
            rpName: rpName,
            userDisplayName: userDisplayName,
            creationDate: creationDate,
        )
    }
}

extension WrappedAccountCryptographicState {
    static func fixtureV2(
        privateKey: String = "WRAPPED_PRIVATE_KEY",
        signedPublicKey: String = "SIGNED_PUBLIC_KEY",
        signingKey: String = "WRAPPED_SIGNING_KEY",
        securityState: String = "SECURITY_STATE",
    ) -> WrappedAccountCryptographicState {
        .v2(
            privateKey: privateKey,
            signedPublicKey: signedPublicKey,
            signingKey: signingKey,
            securityState: securityState,
        )
    }
}
