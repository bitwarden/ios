import BitwardenKit
import Foundation

@testable import BitwardenShared

extension Account {
    static func fixture(
        profile: AccountProfile = .fixture(),
        settings: AccountSettings = .fixture(),
        tokens: AccountTokens? = nil,
    ) -> Account {
        Account(
            profile: profile,
            settings: settings,
            _tokens: tokens,
        )
    }

    static func fixtureAccountLogin() -> Account {
        Account.fixture(
            profile: Account.AccountProfile.fixture(
                emailVerified: nil,
                hasPremiumPersonally: false,
                name: "Bitwarden User",
                stamp: nil,
                userDecryptionOptions: UserDecryptionOptions(
                    hasMasterPassword: true,
                    keyConnectorOption: nil,
                    trustedDeviceOption: nil,
                ),
                userId: "13512467-9cfe-43b0-969f-07534084764b",
            ),
            settings: Account.AccountSettings(
                environmentUrls: EnvironmentURLData(base: URL(string: "https://vault.bitwarden.com")!),
            ),
            tokens: nil,
        )
    }

    static func fixtureWithMasterPasswordUnlock(
        masterPasswordUnlock: MasterPasswordUnlockResponseModel = .fixture(),
    ) -> Account {
        Account.fixture(
            profile: Account.AccountProfile.fixture(
                userDecryptionOptions: UserDecryptionOptions(
                    hasMasterPassword: true,
                    masterPasswordUnlock: masterPasswordUnlock,
                    keyConnectorOption: nil,
                    trustedDeviceOption: nil,
                ),
            ),
        )
    }

    static func fixtureWithTDE() -> Account {
        Account.fixture(
            profile: Account.AccountProfile.fixture(
                userDecryptionOptions: UserDecryptionOptions(
                    hasMasterPassword: true,
                    masterPasswordUnlock: .fixture(),
                    keyConnectorOption: nil,
                    trustedDeviceOption: TrustedDeviceUserDecryptionOption(
                        encryptedPrivateKey: "PRIVATE_KEY",
                        encryptedUserKey: "USER_KEY",
                        hasAdminApproval: true,
                        hasLoginApprovingDevice: true,
                        hasManageResetPasswordPermission: false,
                    ),
                ),
            ),
            settings: .fixture(),
            tokens: nil,
        )
    }

    static func fixtureWithTdeNoPassword() -> Account {
        Account.fixture(
            profile: Account.AccountProfile.fixture(
                userDecryptionOptions: UserDecryptionOptions(
                    hasMasterPassword: false,
                    masterPasswordUnlock: nil,
                    keyConnectorOption: nil,
                    trustedDeviceOption: TrustedDeviceUserDecryptionOption(
                        encryptedPrivateKey: "PRIVATE_KEY",
                        encryptedUserKey: "USER_KEY",
                        hasAdminApproval: true,
                        hasLoginApprovingDevice: true,
                        hasManageResetPasswordPermission: false,
                    ),
                ),
            ),
            settings: .fixture(),
            tokens: nil,
        )
    }
}

extension Account.AccountProfile {
    static func fixture(
        avatarColor: String? = nil,
        creationDate: Date? = nil,
        email: String = "user@bitwarden.com",
        emailVerified: Bool? = true,
        forcePasswordResetReason: ForcePasswordResetReason? = nil,
        hasPremiumPersonally: Bool? = true,
        kdfIterations: Int? = 600_000,
        kdfMemory: Int? = nil,
        kdfParallelism: Int? = nil,
        kdfType: KdfType? = .pbkdf2sha256,
        name: String? = nil,
        orgIdentifier: String? = nil,
        premiumTrialEndDate: Date? = nil,
        stamp: String? = "stamp",
        twoFactorEnabled: Bool? = nil,
        userDecryptionOptions: UserDecryptionOptions? = nil,
        userId: String = "1",
    ) -> Account.AccountProfile {
        Account.AccountProfile(
            avatarColor: avatarColor,
            creationDate: creationDate,
            email: email,
            emailVerified: emailVerified,
            forcePasswordResetReason: forcePasswordResetReason,
            hasPremiumPersonally: hasPremiumPersonally,
            kdfIterations: kdfIterations,
            kdfMemory: kdfMemory,
            kdfParallelism: kdfParallelism,
            kdfType: kdfType,
            name: name,
            orgIdentifier: orgIdentifier,
            premiumTrialEndDate: premiumTrialEndDate,
            stamp: stamp,
            twoFactorEnabled: twoFactorEnabled,
            userDecryptionOptions: userDecryptionOptions,
            userId: userId,
        )
    }
}

extension Account.AccountSettings {
    static func fixture(
        environmentURLs: EnvironmentURLData? = .fixture(),
    ) -> Account.AccountSettings {
        Account.AccountSettings(
            environmentUrls: environmentURLs,
        )
    }
}

extension MasterPasswordUnlockResponseModel {
    static func fixture(
        containedKeyId: String? = nil,
        kdfType: KdfType = .pbkdf2sha256,
        iterations: Int = Constants.pbkdf2Iterations,
        masterKeyEncryptedUserKey: String = "MASTER_KEY_ENCRYPTED_USER_KEY",
        salt: String = "SALT",
    ) -> MasterPasswordUnlockResponseModel {
        MasterPasswordUnlockResponseModel(
            containedKeyId: containedKeyId,
            kdf: KdfConfig(
                kdfType: kdfType,
                iterations: iterations,
            ),
            masterKeyEncryptedUserKey: masterKeyEncryptedUserKey,
            salt: salt,
        )
    }
}
