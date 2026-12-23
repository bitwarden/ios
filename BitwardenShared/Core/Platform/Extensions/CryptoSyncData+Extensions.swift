import BitwardenSdk

// MARK: - CryptoSyncData

extension CryptoSyncData {
    /// Initializes a `CryptoSyncData` for the SDK's crypto sync handler from a sync response.
    ///
    /// - Parameter responseModel: The sync response.
    ///
    init(responseModel: SyncResponseModel) {
        self.init(
            userDecryption: responseModel.userDecryption.map { userDecryption in
                CryptoSyncUserDecryption(responseModel: userDecryption)
            },
            accountCryptographicState: responseModel.profile.flatMap { profile in
                WrappedAccountCryptographicState(responseModel: profile)
            },
        )
    }
}

// MARK: - CryptoSyncUserDecryption

extension CryptoSyncUserDecryption {
    /// Initializes a `CryptoSyncUserDecryption` for the SDK's crypto sync handler from the user
    /// decryption options in a sync response.
    ///
    /// - Parameter responseModel: The user decryption options from the sync response.
    ///
    init(responseModel: UserDecryptionResponseModel) {
        self.init(
            masterPasswordUnlock: responseModel.masterPasswordUnlock.map { masterPasswordUnlock in
                MasterPasswordUnlockData(responseModel: masterPasswordUnlock)
            },
            v2UpgradeToken: responseModel.v2UpgradeToken,
            // Vault unlock via WebAuthn PRF isn't supported by the app, so these options aren't needed.
            webAuthnPrfOptions: nil,
            userKeyId: responseModel.userKeyId,
        )
    }
}
