// swiftlint:disable:this file_name

import BitwardenSdk
import Testing

@testable import BitwardenShared
@testable import BitwardenSharedMocks

// MARK: - CryptoSyncDataExtensionsTests

struct CryptoSyncDataExtensionsTests {
    // MARK: Tests - CryptoSyncData

    /// `CryptoSyncData(responseModel:)` maps the user decryption options and the profile's account
    /// cryptographic state.
    @Test
    func init_responseModel() {
        let userDecryption = UserDecryptionResponseModel(
            masterPasswordUnlock: nil,
            userKeyId: "USER_KEY_ID",
            v2UpgradeToken: nil,
        )
        let subject = CryptoSyncData(
            responseModel: .fixture(
                profile: .fixture(privateKey: "PRIVATE_KEY"),
                userDecryption: userDecryption,
            ),
        )

        #expect(
            subject == CryptoSyncData(
                userDecryption: CryptoSyncUserDecryption(responseModel: userDecryption),
                accountCryptographicState: .v1(privateKey: "PRIVATE_KEY"),
            ),
        )
    }

    /// `CryptoSyncData(responseModel:)` returns `nil` values when the response has no user
    /// decryption options or profile.
    @Test
    func init_responseModel_empty() {
        let subject = CryptoSyncData(responseModel: .fixture())

        #expect(subject == CryptoSyncData(userDecryption: nil, accountCryptographicState: nil))
    }

    // MARK: Tests - CryptoSyncUserDecryption

    /// `CryptoSyncUserDecryption(responseModel:)` maps each of the user decryption options.
    @Test
    func userDecryption_init_responseModel() {
        let v2UpgradeToken = V2UpgradeToken(wrappedUserKey1: "WRAPPED_1", wrappedUserKey2: "WRAPPED_2")
        let subject = CryptoSyncUserDecryption(
            responseModel: UserDecryptionResponseModel(
                masterPasswordUnlock: .fixture(),
                userKeyId: "USER_KEY_ID",
                v2UpgradeToken: v2UpgradeToken,
            ),
        )

        #expect(
            subject == CryptoSyncUserDecryption(
                masterPasswordUnlock: MasterPasswordUnlockData(responseModel: .fixture()),
                v2UpgradeToken: v2UpgradeToken,
                webAuthnPrfOptions: nil,
                userKeyId: "USER_KEY_ID",
            ),
        )
    }

    /// `CryptoSyncUserDecryption(responseModel:)` returns `nil` values for missing options.
    @Test
    func userDecryption_init_responseModel_empty() {
        let subject = CryptoSyncUserDecryption(
            responseModel: UserDecryptionResponseModel(
                masterPasswordUnlock: nil,
                userKeyId: nil,
                v2UpgradeToken: nil,
            ),
        )

        #expect(
            subject == CryptoSyncUserDecryption(
                masterPasswordUnlock: nil,
                v2UpgradeToken: nil,
                webAuthnPrfOptions: nil,
                userKeyId: nil,
            ),
        )
    }
}
