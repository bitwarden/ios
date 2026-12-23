import BitwardenKit
import Foundation

// MARK: - FeatureFlag

/// An enum to represent a feature flag sent by the server
extension FeatureFlag: @retroactive CaseIterable {
    /// A feature flag to enable/disable V2 account encryption for JIT password registration.
    static let accountEncryptionV2JITPassword = FeatureFlag(
        rawValue: "enable-account-encryption-v2-jit-password-registration",
    )

    /// A feature flag to enable/disable V2 account encryption for Key Connector.
    static let accountEncryptionV2KeyConnector = FeatureFlag(
        rawValue: "enable-account-encryption-v2-key-connector-registration",
    )

    /// Flag to enable/disable V2 password-based registration using the SDK registration client.
    static let accountEncryptionV2PasswordRegistration = FeatureFlag(rawValue: "pm-27278-v2-password-registration")

    /// A feature flag to enable/disable V2 account encryption for TDE.
    static let accountEncryptionV2TDE = FeatureFlag(rawValue: "pm-27279-v2-registration-tde-jit")

    /// A feature flag to enable/disable showing account setup onboarding after signing in, in
    /// addition to after creating an account. When enabled, each onboarding step is only shown if
    /// what it sets up is currently off, and the unlock step only offers biometric unlock.
    static let accountSetupOnboardingOnSignIn = FeatureFlag(
        rawValue: "pm-44455-account-setup-onboarding-on-sign-in",
    )

    /// Flag to enable/disable the autofill action card, which is shown whenever autofill is off and
    /// helps the user turn it back on.
    static let autofillOffActionCard = FeatureFlag(rawValue: "pm-42672-autofill-off-banner")

    /// A feature flag to enable/disable scanning a card to autocomplete its details in add/edit cipher.
    static let cardScanner = FeatureFlag(rawValue: "pm-34171-card-scanner")

    /// Debug flag to disable self-hosted checks in Premium upgrade flows for QA testing.
    static let debugDisableSelfHostPremiumCheck = FeatureFlag(
        rawValue: "debug-disable-self-host-premium-check",
    )

    /// Flag to enable/disable Device Auth Key flows.
    static let deviceAuthKey = FeatureFlag(rawValue: "pm-27581-device-auth-key")

    /// An SDK flag that enables individual cipher encryption.
    static let enableCipherKeyEncryption = FeatureFlag(rawValue: "enableCipherKeyEncryption")

    /// A feature flag to enable/disable the FedRAMP (.gov) region in the region picker.
    static let fedrampGovRegion = FeatureFlag(rawValue: "fedramp-gov-region")

    /// Flag to enable/disable Fill-Assist targeting rules.
    static let fillAssistTargetingRules = FeatureFlag(rawValue: "fill-assist-targeting-rules")

    /// Feature flag for device management screen.
    static let manageDevices = FeatureFlag(rawValue: "pm-4516-devices-add-last-activity-date")

    /// An SDK flag that allows creating ML-DSA passkeys.
    static let mlDsaPasskeys = FeatureFlag(rawValue: "ml-dsa-passkeys")

    /// An SDK flag that allows creating ES384 (P-384) passkeys.
    static let p384Passkeys = FeatureFlag(rawValue: "p384-passkeys")

    /// An SDK flag that allows creating ES512 (P-521) passkeys.
    static let p521Passkeys = FeatureFlag(rawValue: "p521-passkeys")

    /// Flag to enable/disable the new vault item types (Bank Account, Driver's License, Passport).
    static let newItemTypes = FeatureFlag(rawValue: "pm-32009-new-item-types")

    /// Flag to enable/disable not logging out when a user's KDF settings are changed.
    static let noLogoutOnKdfChange = FeatureFlag(rawValue: "pm-23995-no-logout-on-kdf-change")

    /// Flag to enable/disable the organization user notification banner policy.
    static let organizationUserNotificationBanner = FeatureFlag(rawValue: "pm-31948-org-user-notification-banner")

    /// Flag to enable/disable routing password prelogin through the SDK.
    ///
    /// When enabled, `AuthService.loginWithMasterPassword` calls the SDK's
    /// `LoginClientProtocol.getPasswordPrelogin(email:)` instead of the `/prelogin` REST endpoint.
    static let passwordPreloginFromSdk = FeatureFlag(rawValue: "pm-27060-password-prelogin-from-sdk")

    /// Flag to enable/disable the reverse Premium trial.
    static let reversePremiumTrial = FeatureFlag(rawValue: "pm-35254-reverse-premium-trial")

    /// Flag to enable/disable routing cipher operations through the SDK.
    ///
    /// When enabled, creating, editing, deleting, restoring, and sharing ciphers, updating cipher
    /// collections, and creating and deleting attachments are sent to the server and persisted
    /// to local storage by the SDK's `CiphersClient` and `AttachmentsClient` instead of the app.
    /// This is a mobile-only flag that must remain disabled until the SDK supports mTLS client
    /// certificates (PM-39915).
    static let sdkCipherOperations = FeatureFlag(rawValue: "pm-44389-mobile-sdk-cipher-operations")

    /// Flag to enable/disable routing sync crypto state through the SDK.
    ///
    /// When enabled, `SyncService` passes the synced user decryption options and account
    /// cryptographic state to the SDK's `CryptoSyncHandlerClient`, which persists them, instead of
    /// the app storing them directly.
    static let sdkCryptoSyncHandler = FeatureFlag(rawValue: "pm-30377-crypto-sync-handler")

    /// Flag to enable/disable SDK-managed PIN unlock.
    ///
    /// When enabled, PIN unlock, enrollment, and validation route through the Bitwarden SDK's
    /// client-managed PIN state (`InitUserCryptoMethod.pinState`, `PinSettingsClient`) instead
    /// of the legacy iOS-managed PIN-protected key envelope.
    static let sdkManagedPinUnlock = FeatureFlag(rawValue: "pm-31059-sdk-pin-unlock")

    /// Flag to enable/disable the Send Controls policy, which supersedes the `disableSend` and
    /// `sendOptions` policies when active.
    static let sendControls = FeatureFlag(rawValue: "pm-31885-send-controls")

    /// Flag for the VFO1 terminology-alignment foundation work (vault/organization renames).
    static let vfo1Foundation = FeatureFlag(rawValue: "vfo1-foundation")

    /// Flag for the Windows desktop Autotype GA release. On mobile, it enables support for the
    /// desktop app URIs that pair logins with apps on the Bitwarden desktop app: they're shown as
    /// desktop apps and never used to autofill. When disabled, desktop app URIs are handled like
    /// any other URI, as they were before this support was added.
    static let windowsDesktopAutotypeGA = FeatureFlag(rawValue: "windows-desktop-autotype-ga")

    public static var allCases: [FeatureFlag] {
        [
            .accountEncryptionV2JITPassword,
            .accountEncryptionV2KeyConnector,
            .accountEncryptionV2PasswordRegistration,
            .accountEncryptionV2TDE,
            .accountSetupOnboardingOnSignIn,
            .autofillOffActionCard,
            .cardScanner,
            .debugDisableSelfHostPremiumCheck,
            .deviceAuthKey,
            .enableCipherKeyEncryption,
            .fedrampGovRegion,
            .fillAssistTargetingRules,
            .manageDevices,
            .mlDsaPasskeys,
            .newItemTypes,
            .noLogoutOnKdfChange,
            .organizationUserNotificationBanner,
            .p384Passkeys,
            .p521Passkeys,
            .passwordPreloginFromSdk,
            .reversePremiumTrial,
            .sdkCipherOperations,
            .sdkCryptoSyncHandler,
            .sdkManagedPinUnlock,
            .sendControls,
            .vfo1Foundation,
            .windowsDesktopAutotypeGA,
        ]
    }
}
