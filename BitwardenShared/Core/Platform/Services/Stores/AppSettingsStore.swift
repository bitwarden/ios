import BitwardenKit
import BitwardenSdk
import Combine
import Foundation
import OSLog

// MARK: - AppSettingsStore

// swiftlint:disable file_length

/// A protocol for an object that persists app setting values.
///
protocol AppSettingsStore: AnyObject {
    /// Whether the autofill info prompt has been shown.
    var addSitePromptShown: Bool { get set }

    /// The app's locale.
    var appLocale: String? { get set }

    /// The app's theme.
    var appTheme: String? { get set }

    /// Whether the archive onboarding has been shown.
    var archiveOnboardingShown: Bool { get set }

    /// The last published active user ID by `activeAccountIdPublisher` in the current process.
    /// If this is different than the active user ID in the `State`, the active user was likely
    /// switched in an extension and the main app should update accordingly.
    var cachedActiveUserId: String? { get }

    /// Whether to disable the website icons.
    var disableWebIcons: Bool { get set }

    /// The data used by the flight recorder for the active and any inactive logs.
    var flightRecorderData: FlightRecorderData? { get set }

    /// Whether the intro carousel screen has been shown.
    var introCarouselShown: Bool { get set }

    /// The last value of the connect to watch setting, ignoring the user id. Used for
    /// sending the status to the watch if the user is logged out.
    var lastUserShouldConnectToWatch: Bool { get set }

    /// The status of the learn generator action card.
    var learnGeneratorActionCardStatus: AccountSetupProgress { get set }

    /// The status of the learn new login action card.
    var learnNewLoginActionCardStatus: AccountSetupProgress { get set }

    /// The login request information received from a push notification.
    var loginRequest: LoginRequestNotification? { get set }

    /// The app's last data migration version.
    var migrationVersion: Int { get set }

    /// The pending actions to be executed after triggering an `AppIntent`.
    var pendingAppIntentActions: [PendingAppIntentAction]? { get set }

    /// The environment URLs used prior to user authentication.
    var preAuthEnvironmentURLs: EnvironmentURLData? { get set }

    /// The server config used prior to user authentication.
    var preAuthServerConfig: ServerConfig? { get set }

    /// The email being remembered on the landing screen.
    var rememberedEmail: String? { get set }

    /// The organization identifier being remembered on the single-sign on screen.
    var rememberedOrgIdentifier: String? { get set }

    /// The review prompt data.
    var reviewPromptData: ReviewPromptData? { get set }

    /// The app's account state.
    var state: State? { get set }

    /// The user's access token expiration date.
    ///
    /// - Parameter userId: The user ID associated with the access token expiration date.
    /// - Returns: The user's access token expiration date.
    ///
    func accessTokenExpirationDate(userId: String) -> Date?

    /// The cryptographic state required to initialize the user's vault encryption.
    ///
    /// - Parameter userId: The user ID associated with the stored cryptographic state.
    /// - Returns: The cryptographic state, or `nil` if not yet stored.
    ///
    func accountCryptographicState(userId: String) -> WrappedAccountCryptographicState?

    /// The user's progress for setting up autofill.
    ///
    /// - Parameter userId: The user ID associated with the stored autofill setup progress.
    /// - Returns: The user's autofill setup progress.
    ///
    func accountSetupAutofill(userId: String) -> AccountSetupProgress?

    /// The user's progress for importing logins.
    ///
    /// - Parameter userId: The user ID associated with the stored import logins setup progress.
    /// - Returns: The user's import logins setup progress.
    ///
    func accountSetupImportLogins(userId: String) -> AccountSetupProgress?

    /// The user's progress for setting up vault unlock.
    ///
    /// - Parameter userId: The user ID associated with the stored vault unlock setup progress.
    /// - Returns: The user's vault unlock setup progress.
    ///
    func accountSetupVaultUnlock(userId: String) -> AccountSetupProgress?

    /// Whether the vault should sync on refreshing.
    ///
    /// - Parameter userId: The user ID associated with the sync on refresh setting.
    ///
    /// - Returns: Whether the vault should sync on refreshing.
    ///
    func allowSyncOnRefresh(userId: String) -> Bool

    /// Indicates whether the vault content should be copied to the Universal Clipboard.
    ///
    /// - Parameter userId: The user ID associated with the Universal Clipboard setting.
    /// - Returns: A Boolean value indicating whether the vault content should be copied to the Universal Clipboard.
    ///
    func allowUniversalClipboard(userId: String) -> Bool

    /// Gets the app rehydration state.
    /// - Parameter userId: The user ID associated with this state.
    /// - Returns: The rehydration state.
    func appRehydrationState(userId: String) -> AppRehydrationState?

    /// The time the user last dismissed the vault's autofill action card. This applies to all
    /// accounts on the device.
    ///
    /// - Returns: The time the autofill action card was dismissed, or `nil` if it hasn't been.
    ///
    func autofillActionCardDismissedDate() -> Date?

    /// Whether the user has opted out of the vault's autofill action card. This applies to all
    /// accounts on the device.
    ///
    /// - Returns: `true` if the user tapped "Don't remind me again" on the autofill action card.
    ///
    func autofillActionCardOptedOut() -> Bool

    /// Gets the time after which the clipboard should be cleared.
    ///
    /// - Parameter userId: The user ID associated with the clipboard clearing time.
    ///
    /// - Returns: The time after which the clipboard should be cleared.
    ///
    func clearClipboardValue(userId: String) -> ClearClipboardValue

    /// Gets the IDs of the collapsed vault list sections for a user ID.
    ///
    /// - Parameter userId: The user ID associated with the collapsed vault list section IDs.
    /// - Returns: The IDs of the vault list sections that are currently collapsed.
    ///
    func collapsedVaultListSectionIds(userId: String) -> [String]

    /// Gets the connect to watch setting for the user.
    ///
    /// - Parameter userId: The user ID associated with the connect to watch value.
    ///
    /// - Returns: Whether to connect to the watch app.
    ///
    func connectToWatch(userId: String) -> Bool

    /// Gets the default item collection ID for the user ID.
    ///
    /// - Parameter userId: The user ID associated with the default item collection ID.
    /// - Returns: The default item collection ID, or `nil` if none is set.
    ///
    func defaultItemCollectionId(userId: String) -> String?

    /// Gets the default item organization ID for the user ID.
    ///
    /// - Parameter userId: The user ID associated with the default item organization ID.
    /// - Returns: The default item organization ID, or `nil` if none is set.
    ///
    func defaultItemOrganizationId(userId: String) -> String?

    /// Gets the default URI match type.
    ///
    /// - Parameter userId: The user ID associated with the default URI match type.
    /// - Returns: The default URI match type.
    ///
    func defaultUriMatchType(userId: String) -> UriMatchType?

    /// Gets the disable auto-copy TOTP value for the user ID.
    ///
    /// - Parameter userId: The user ID associated with the disable auto-copy TOTP value.
    ///
    func disableAutoTotpCopy(userId: String) -> Bool

    /// The user's pin protected by their user key.
    ///
    /// - Parameter userId: The user ID associated with the encrypted pin.
    /// - Returns: The user's pin protected by their user key.
    ///
    func encryptedPin(userId: String) -> String?

    /// The user's events to be uploaded.
    ///
    /// - Parameters:
    ///   - userId: The user ID associated with the events.
    /// - Returns: The user's events.
    ///
    func events(userId: String) -> [EventData]

    /// Gets the cached Fill-Assist rules data for the user ID.
    ///
    /// - Parameter userId: The user ID associated with the cached data.
    /// - Returns: The cached `FillAssistCachedData`, or `nil` if not cached.
    ///
    func fillAssistCachedData(userId: String) -> FillAssistCachedData?

    /// Gets whether the Fill Assist feature is enabled for the user ID.
    ///
    /// - Parameter userId: The user ID associated with the Fill Assist enabled value.
    ///
    func fillAssistEnabled(userId: String) -> Bool

    /// Gets the timestamp of the last successful fill-assist manifest check for the user ID.
    ///
    /// - Parameter userId: The user ID associated with the timestamp.
    /// - Returns: The `Date` of the last fetch, or `nil` if never fetched.
    ///
    func fillAssistLastFetchTimestamp(userId: String) -> Date?

    /// Gets whether a sync has been done successfully after login. This is particular useful to trigger logic that
    /// needs to be executed right after login in and after the first successful sync.
    ///
    /// - Parameter userId: The user ID associated with the sync after login.
    /// - Returns: `true` if sync has already been done after login, `false` otherwise.
    ///
    func hasPerformedSyncAfterLogin(userId: String) -> Bool

    /// Gets whether the given user has a Stripe subscription for personal Premium, as last reported
    /// by the server.
    ///
    /// - Parameters:
    ///   - userId: The user ID.
    /// - Returns: Whether the user has a Stripe subscription, or `nil` if the server hasn't yet
    ///   answered.
    ///
    func hasPersonalSubscription(userId: String) -> Bool?

    /// Get the user's Biometric Authentication Preference.
    ///
    /// - Parameter userId: The user ID associated with the biometric authentication preference.
    ///
    /// - Returns: A `Bool` indicating the user's preference for using biometric authentication.
    ///     If `true`, the device should attempt biometric authentication for authorization events.
    ///     If `false`, the device should not attempt biometric authentication for authorization events.
    ///
    func isBiometricAuthenticationEnabled(userId: String) -> Bool

    /// Gets the time of the last request to turn on credential provider.
    ///
    /// - Returns: The time of the last request to turn on credential provider.
    ///
    func lastRequestToTurnOnCredentialProvider() -> Date?

    /// Gets the time of the last sync for the user ID.
    ///
    /// - Parameter userId: The user ID associated with the last sync time.
    /// - Returns: The time of the last sync for the user.
    ///
    func lastSyncTime(userId: String) -> Date?

    /// Gets the monotonic time of the last sync for the user ID.
    ///
    /// - Parameter userId: The user ID associated with the last sync monotonic time.
    /// - Returns: The monotonic time of the last sync for the user as a `TimeInterval` since system boot.
    ///
    func lastSyncMonotonicTime(userId: String) -> TimeInterval?

    /// Gets whether the account belonging to the user Id has been manually locked.
    /// - Parameter userId: The user ID associated with the account.
    /// - Returns: `true` if manually locked, `false` otherwise.
    func manuallyLockedAccount(userId: String) -> Bool

    /// Gets the master password hash for the user ID.
    ///
    /// - Parameter userId: The user ID associated with the master password hash.
    /// - Returns: The master password hash for the user.
    ///
    func masterPasswordHash(userId: String) -> String?

    /// Gets the last date the user successfully registered for push notifications.
    ///
    /// - Parameter userId: The user ID associated with the last notifications registration date.
    /// - Returns: The last notifications registration date for the user.
    ///
    func notificationsLastRegistrationDate(userId: String) -> Date?

    /// Gets the organization user notification banner dismissal record for a user ID.
    ///
    /// - Parameter userId: The user ID associated with the dismissal record.
    /// - Returns: The organization user notification banner dismissal record for the user ID.
    ///
    func organizationUserNotificationBannerDismissal(userId: String) -> OrganizationUserNotificationBannerDismissal?

    /// Gets the password generation options for a user ID.
    ///
    /// - Parameter userId: The user ID associated with the password generation options.
    /// - Returns: The password generation options for the user ID.
    ///
    func passwordGenerationOptions(userId: String) -> PasswordGenerationOptions?

    /// Gets the user's account setup onboarding state on this device. This is set to `true` when the
    /// user logs in or creates an account on this device and no value is stored yet, and to `false`
    /// once the account setup onboarding has been evaluated, so it's only shown once per account per
    /// device.
    ///
    /// - Parameter userId: The user ID associated with the pending account setup onboarding.
    /// - Returns: `true` if account setup onboarding is pending for the user, `false` if it has already
    ///     been evaluated, or `nil` if the user hasn't logged in on this device since this value was
    ///     introduced. This includes existing users who were already logged in before updating; they're
    ///     marked as pending on their next login.
    ///
    func pendingAccountSetupOnboarding(userId: String) -> Bool?

    /// The pin protected user key.
    ///
    /// - Note: This is being replaced by ``pinProtectedUserKeyEnvelope(userId:)``.
    ///
    /// - Parameter userId: The user ID associated with the pin protected user key.
    /// - Returns: The pin protected user key.
    ///
    func pinProtectedUserKey(userId: String) -> String?

    /// The pin protected user key envelope.
    ///
    /// - Parameter userId: The user ID associated with the pin protected user key.
    /// - Returns: The pin protected user key envelope.
    ///
    func pinProtectedUserKeyEnvelope(userId: String) -> String?

    /// Whether the Plan badge has been dismissed for the user.
    ///
    /// - Parameters:
    ///   - userId: The user ID associated with the Plan badge dismissed value.
    /// - Returns: Whether the Plan badge has been dismissed. Defaults to `false` if no value has
    ///   been stored.
    ///
    func planBadgeDismissed(userId: String) -> Bool

    /// Whether the user has acknowledged the end of their reverse Premium trial.
    ///
    /// - Parameter userId: The user ID associated with the acknowledged value.
    /// - Returns: Whether the user has acknowledged the end of their reverse Premium trial.
    ///
    func premiumTrialEndAcknowledged(userId: String) -> Bool

    /// Whether the reverse Premium trial last day alert has been shown to the user.
    ///
    /// - Parameter userId: The user ID associated with the last day alert shown value.
    /// - Returns: Whether the reverse Premium trial last day alert has been shown.
    ///
    func premiumTrialLastDayAlertShown(userId: String) -> Bool

    /// Whether the reverse Premium trial welcome has been shown to the user.
    ///
    /// - Parameter userId: The user ID associated with the welcome shown value.
    /// - Returns: Whether the reverse Premium trial welcome has been shown.
    ///
    func premiumTrialWelcomeShown(userId: String) -> Bool

    /// Whether the Premium upgrade banner has been dismissed for the user.
    ///
    /// - Parameter userId: The user ID associated with the Premium upgrade banner dismissed value.
    /// - Returns: Whether the Premium upgrade banner has been dismissed.
    ///
    func premiumUpgradeBannerDismissed(userId: String) -> Bool

    /// Gets whether a Premium upgrade is pending for the given user.
    ///
    /// - Parameters:
    ///   - userId: The user ID.
    /// - Returns: Whether a Premium upgrade is pending.
    ///
    func premiumUpgradePending(userId: String) -> Bool

    /// Gets the personal Premium value last recorded for the given user.
    ///
    /// - Parameters:
    ///   - userId: The user ID.
    /// - Returns: The personal Premium value last recorded, or `nil` if no value has been recorded
    ///   for the user.
    ///
    func previousPersonalPremium(userId: String) -> Bool?

    /// Gets whether the "subscription needs attention" action card should be shown for the given user.
    ///
    /// - Parameter userId: The user ID.
    /// - Returns: Whether the action card should be shown.
    ///
    func subscriptionAttentionCardVisible(userId: String) -> Bool

    /// Gets whether the "Upgraded to Premium" action card should be shown for the given user.
    ///
    /// - Parameter userId: The user ID.
    /// - Returns: Whether the action card should be shown.
    ///
    func upgradedToPremiumActionCardVisible(userId: String) -> Bool

    /// Gets the environment URLs used to start the account creation flow.
    ///
    /// - Parameters:
    ///  - email: The email used to start the account creation.
    /// - Returns: The environment URLs used prior to start the account creation.
    ///
    func accountCreationEnvironmentURLs(email: String) -> EnvironmentURLData?

    /// The server configuration.
    ///
    /// - Parameter userId: The user ID associated with the server config.
    /// - Returns: The server config for that user ID.
    func serverConfig(userId: String) -> ServerConfig?

    /// Sets the user's access token expiration date
    ///
    /// - Parameters:
    ///   - expirationDate: The user's access token expiration date
    ///   - userId: The user ID associated with the access token expiration date.
    ///
    func setAccessTokenExpirationDate(_ expirationDate: Date?, userId: String)

    /// Sets the user's cryptographic state for a user ID.
    ///
    /// - Parameters:
    ///   - state: The user's cryptographic state to store.
    ///   - userId: The user ID associated with the cryptographic state.
    ///
    func setAccountCryptographicState(_ state: WrappedAccountCryptographicState?, userId: String)

    /// Sets the user's progress for autofill setup.
    ///
    /// - Parameters:
    ///   - autofillSetup: The user's autofill setup progress.
    ///   - userId: The user ID associated with the stored autofill setup progress.
    ///
    func setAccountSetupAutofill(_ autofillSetup: AccountSetupProgress?, userId: String)

    /// Sets the user's progress for import logins setup.
    ///
    /// - Parameters:
    ///   - autofillSetup: The user's import logins setup progress.
    ///   - userId: The user ID associated with the stored import logins setup progress.
    ///
    func setAccountSetupImportLogins(_ importLoginsSetup: AccountSetupProgress?, userId: String)

    /// Sets the user's progress for vault unlock setup.
    ///
    /// - Parameters:
    ///   - vaultUnlockSetup: The user's vault unlock setup progress.
    ///   - userId: The user ID associated with the stored autofill setup progress.
    ///
    func setAccountSetupVaultUnlock(_ vaultUnlockSetup: AccountSetupProgress?, userId: String)

    /// Sets the app rehydration state to be used after timeout lock and user unlock.
    /// - Parameters:
    ///   - state: The state to save.
    ///   - userId: The user ID the state belongs to.
    func setAppRehydrationState(_ state: AppRehydrationState?, userId: String)

    /// Sets the time the user last dismissed the vault's autofill action card. This applies to all
    /// accounts on the device.
    ///
    /// - Parameter date: The time the autofill action card was dismissed, or `nil` to clear it.
    ///
    func setAutofillActionCardDismissedDate(_ date: Date?)

    /// Sets whether the user has opted out of the vault's autofill action card. This applies to
    /// all accounts on the device.
    ///
    /// - Parameter optedOut: Whether the user opted out of the autofill action card.
    ///
    func setAutofillActionCardOptedOut(_ optedOut: Bool)

    /// Whether the vault should sync on refreshing.
    ///
    /// - Parameters:
    ///   - allowSyncOnRefresh: Whether the vault should sync on refreshing.
    ///   - userId: The user ID associated with the sync on refresh setting.
    ///
    func setAllowSyncOnRefresh(_ allowSyncOnRefresh: Bool?, userId: String)

    /// Sets whether the vault content should be copied to the Universal Clipboard when copying.
    ///
    /// - Parameters:
    ///   - allowUniversalClipboard: A value indicating whether the content should be copied to the Universal Clipboard.
    ///   - userId: The user ID associated with the Universal Clipboard setting.
    ///
    func setAllowUniversalClipboard(_ allowUniversalClipboard: Bool?, userId: String)

    /// Sets the user's Biometric Authentication Preference.
    ///
    /// - Parameters:
    ///   - isEnabled: A `Bool` indicating the user's preference for using biometric authentication.
    ///     If `true`, the device should attempt biometric authentication for authorization events.
    ///     If `false`, the device should not attempt biometric authentication for authorization events.
    ///   - userId: The user ID associated with the biometric authentication preference.
    ///
    func setBiometricAuthenticationEnabled(_ isEnabled: Bool?, for userId: String)

    /// Sets the time after which the clipboard should be cleared.
    ///
    /// - Parameters:
    ///   - clearClipboardValue: The time after which the clipboard should be cleared.
    ///   - userId: The user ID associated with the clipboard clearing time.
    ///
    /// - Returns: The time after which the clipboard should be cleared.
    ///
    func setClearClipboardValue(_ clearClipboardValue: ClearClipboardValue?, userId: String)

    /// Sets the IDs of the collapsed vault list sections for a user ID.
    ///
    /// - Parameters:
    ///   - ids: The IDs of the vault list sections that are currently collapsed.
    ///   - userId: The user ID associated with the collapsed vault list section IDs.
    ///
    func setCollapsedVaultListSectionIds(_ ids: [String], userId: String)

    /// Sets the connect to watch setting for the user.
    ///
    /// - Parameters:
    ///   - connectToWatch: Whether to connect to the watch app.
    ///   - userId: The user ID associated with the connect to watch value.
    ///
    func setConnectToWatch(_ connectToWatch: Bool, userId: String)

    /// Sets the default item collection ID for a user ID.
    ///
    /// - Parameters:
    ///   - collectionId: The default item collection ID, or `nil` to clear it.
    ///   - userId: The user ID associated with the default item collection ID.
    ///
    func setDefaultItemCollectionId(_ collectionId: String?, userId: String)

    /// Sets the default item organization ID for a user ID.
    ///
    /// - Parameters:
    ///   - organizationId: The default item organization ID, or `nil` to clear it.
    ///   - userId: The user ID associated with the default item organization ID.
    ///
    func setDefaultItemOrganizationId(_ organizationId: String?, userId: String)

    /// Sets the default URI match type.
    ///
    /// - Parameters:
    ///   - uriMatchType: The default URI match type.
    ///   - userId: The user ID associated with the default URI match type.
    ///
    func setDefaultUriMatchType(_ uriMatchType: UriMatchType?, userId: String)

    /// Sets the disable auto-copy TOTP value for a user ID.
    ///
    /// - Parameters:
    ///   - disableAutoTotpCopy: The user's disable auto-copy TOTP value.
    ///   - userId: The user ID associated with the disable auto-copy TOTP value.
    ///
    func setDisableAutoTotpCopy(_ disableAutoTotpCopy: Bool?, userId: String)

    /// Sets the user's pin protected by their user key.
    ///
    /// - Parameters:
    ///   - encryptedPin: The user's pin protected by their user key.
    ///   - userId: The user ID.
    ///
    func setEncryptedPin(_ encryptedPin: String?, userId: String)

    /// Sets the user's events for a user ID.
    ///
    /// - Parameters:
    ///   - events: The user's events.
    ///   - userId: The user ID associated with the events.
    ///
    func setEvents(_ events: [EventData], userId: String)

    /// Sets the cached Fill-Assist rules data for the user ID.
    ///
    /// - Parameters:
    ///   - data: The `FillAssistCachedData` to cache, or `nil` to clear.
    ///   - userId: The user ID associated with the cached data.
    ///
    func setFillAssistCachedData(_ data: FillAssistCachedData?, userId: String)

    /// Sets whether the Fill Assist feature is enabled for the user ID.
    ///
    /// - Parameters:
    ///   - fillAssistEnabled: The value to set, or `nil` to clear.
    ///   - userId: The user ID associated with the Fill Assist enabled value.
    ///
    func setFillAssistEnabled(_ fillAssistEnabled: Bool?, userId: String)

    /// Sets the timestamp of the last successful fill-assist manifest check for the user ID.
    ///
    /// - Parameters:
    ///   - timestamp: The `Date` to store, or `nil` to clear.
    ///   - userId: The user ID associated with the timestamp.
    ///
    func setFillAssistLastFetchTimestamp(_ timestamp: Date?, userId: String)

    /// Sets whether a sync has been done successfully after login. This is particular useful to trigger logic that
    /// needs to be executed right after login in and after the first successful sync.
    ///
    /// - Parameters:
    ///   - hasBeenPerformed: Whether a sync has been performed after login.
    ///   - userId: The user ID associated with the sync after login.
    func setHasPerformedSyncAfterLogin(_ hasBeenPerformed: Bool?, userId: String)

    /// Sets whether the given user has a Stripe subscription for personal Premium.
    ///
    /// - Parameters:
    ///   - hasPersonalSubscription: Whether the user has a Stripe subscription, or `nil` to clear
    ///     the stored value.
    ///   - userId: The user ID.
    ///
    func setHasPersonalSubscription(_ hasPersonalSubscription: Bool?, userId: String)

    /// Sets the time of the last request to turn on credential provider for the user ID.
    ///
    /// - Parameter date: The time of the last request to turn on credential provider.
    ///
    func setLastRequestToTurnOnCredentialProvider(_ date: Date?)

    /// Sets the time of the last sync for the user ID.
    ///
    /// - Parameters:
    ///   - date: The time of the last sync.
    ///   - userId: The user ID associated with the last sync time.
    ///
    func setLastSyncTime(_ date: Date?, userId: String)

    /// Sets the monotonic time of the last sync for the user ID.
    ///
    /// - Parameters:
    ///   - monotonicTime: The monotonic time of the last sync as a `TimeInterval` since system boot.
    ///   - userId: The user ID associated with the last sync monotonic time.
    ///
    func setLastSyncMonotonicTime(_ monotonicTime: TimeInterval?, userId: String)

    /// Sets whether the account belonging to the user Id has been manually locked.
    /// - Parameters
    ///   - isLocked: Whether the account has been locked manually.
    ///   - userId: The user ID associated with the account.
    func setManuallyLockedAccount(_ isLocked: Bool, userId: String)

    /// Sets the master password hash for a user ID.
    ///
    /// - Parameters:
    ///   - hash: The user's master password hash.
    ///   - userId: The user ID associated with the master password hash.
    ///
    func setMasterPasswordHash(_ hash: String?, userId: String)

    /// Sets the last notifications registration date for a user ID.
    ///
    /// - Parameters:
    ///   - date: The last notifications registration date.
    ///   - userId: The user ID associated with the last notifications registration date.
    ///
    func setNotificationsLastRegistrationDate(_ date: Date?, userId: String)

    /// Sets the organization user notification banner dismissal record for a user ID.
    ///
    /// - Parameters:
    ///   - dismissal: The dismissal record to store, or `nil` to clear it.
    ///   - userId: The user ID associated with the dismissal record.
    ///
    func setOrganizationUserNotificationBannerDismissal(
        _ dismissal: OrganizationUserNotificationBannerDismissal?,
        userId: String,
    )

    /// Sets the password generation options for a user ID.
    ///
    /// - Parameters:
    ///   - options: The user's password generation options.
    ///   - userId: The user ID associated with the password generation options.
    ///
    func setPasswordGenerationOptions(_ options: PasswordGenerationOptions?, userId: String)

    /// Sets the user's account setup onboarding state on this device. This is set to `true` when the
    /// user logs in or creates an account on this device and no value is stored yet, and to `false`
    /// once the account setup onboarding has been evaluated, so it's only shown once per account per
    /// device.
    ///
    /// - Parameters:
    ///   - isPending: `true` if account setup onboarding is pending for the user, `false` if it has
    ///     already been evaluated, or `nil` to remove the value.
    ///   - userId: The user ID associated with the pending account setup onboarding.
    ///
    func setPendingAccountSetupOnboarding(_ isPending: Bool?, userId: String)

    /// Sets the pin protected user key.
    ///
    /// - Note: This is being replaced by ``setPinProtectedUserKeyEnvelope(userId:)``.
    ///
    /// - Parameters:
    ///  - key: A pin protected user key derived from the user's pin.
    ///   - userId: The user ID.
    ///
    func setPinProtectedUserKey(key: String?, userId: String)

    /// Sets the pin protected user key envelope.
    ///
    /// - Parameters:
    ///  - key: A pin protected user key envelope derived from the user's pin.
    ///   - userId: The user ID.
    ///
    func setPinProtectedUserKeyEnvelope(key: String?, userId: String)

    /// Sets whether the Plan badge has been dismissed for the user.
    ///
    /// - Parameters:
    ///   - dismissed: Whether the Plan badge has been dismissed.
    ///   - userId: The user ID associated with the Plan badge dismissed value.
    ///
    func setPlanBadgeDismissed(_ dismissed: Bool, userId: String)

    /// Sets whether the user has acknowledged the end of their reverse Premium trial.
    ///
    /// - Parameters:
    ///   - acknowledged: Whether the user has acknowledged the end of their reverse Premium trial.
    ///   - userId: The user ID associated with the acknowledged value.
    ///
    func setPremiumTrialEndAcknowledged(_ acknowledged: Bool, userId: String)

    /// Sets whether the reverse Premium trial last day alert has been shown to the user.
    ///
    /// - Parameters:
    ///   - shown: Whether the reverse Premium trial last day alert has been shown.
    ///   - userId: The user ID associated with the last day alert shown value.
    ///
    func setPremiumTrialLastDayAlertShown(_ shown: Bool, userId: String)

    /// Sets whether the reverse Premium trial welcome has been shown to the user.
    ///
    /// - Parameters:
    ///   - shown: Whether the reverse Premium trial welcome has been shown.
    ///   - userId: The user ID associated with the welcome shown value.
    ///
    func setPremiumTrialWelcomeShown(_ shown: Bool, userId: String)

    /// Sets whether the Premium upgrade banner has been dismissed for the user.
    ///
    /// - Parameters:
    ///   - dismissed: Whether the Premium upgrade banner has been dismissed.
    ///   - userId: The user ID associated with the Premium upgrade banner dismissed value.
    ///
    func setPremiumUpgradeBannerDismissed(_ dismissed: Bool, userId: String)

    /// Sets whether a Premium upgrade is pending for the given user.
    ///
    /// - Parameters:
    ///   - pending: Whether a Premium upgrade is pending.
    ///   - userId: The user ID.
    ///
    func setPremiumUpgradePending(_ pending: Bool, userId: String)

    /// Sets the personal Premium value last recorded for the given user.
    ///
    /// - Parameters:
    ///   - previousPersonalPremium: The personal Premium value to record, or `nil` to clear the
    ///     recorded value.
    ///   - userId: The user ID.
    ///
    func setPreviousPersonalPremium(_ previousPersonalPremium: Bool?, userId: String)

    /// Sets whether the "subscription needs attention" action card should be shown for the given user.
    ///
    /// - Parameters:
    ///   - visible: Whether the action card should be shown.
    ///   - userId: The user ID.
    ///
    func setSubscriptionAttentionCardVisible(_ visible: Bool, userId: String)

    /// Sets whether the "Upgraded to Premium" action card should be shown for the given user.
    ///
    /// - Parameters:
    ///   - visible: Whether the action card should be shown.
    ///   - userId: The user ID.
    ///
    func setUpgradedToPremiumActionCardVisible(_ visible: Bool, userId: String)

    /// Sets the environment URLs used to start the account creation flow.
    ///
    /// - Parameters:
    ///  - email: The user's email address.
    ///  - environmentURLData: The environment data to be saved.
    ///
    func setAccountCreationEnvironmentURLs(environmentURLData: EnvironmentURLData, email: String)

    /// Sets the server config.
    ///
    /// - Parameters:
    ///   - config: The server config for the user
    ///   - userId: The user ID.
    ///
    func setServerConfig(_ config: ServerConfig?, userId: String)

    /// Set whether to trust the device.
    ///
    /// - Parameter shouldTrustDevice: Whether to trust the device.
    ///
    func setShouldTrustDevice(shouldTrustDevice: Bool?, userId: String)

    /// Sets the Siri & Shortcuts access setting for the user.
    ///
    /// - Parameters:
    ///   - siriAndShortcutsAccess: Whether the Siri & Shortcuts access is enabled.
    ///   - userId: The user ID.
    ///
    func setSiriAndShortcutsAccess(_ siriAndShortcutsAccess: Bool, userId: String)

    /// Sets the sync to Authenticator setting for the user.
    ///
    /// - Parameters:
    ///   - syncToAuthenticator: Whether to sync TOTP codes to the Authenticator app.
    ///   - userId: The user ID associated with the sync to Authenticator value.
    ///
    func setSyncToAuthenticator(_ syncToAuthenticator: Bool, userId: String)

    /// Sets the user's timeout action.
    ///
    /// - Parameters:
    ///   - key: The action taken when a session has timed out.
    ///   - userId: The user ID associated with the session timeout action.
    ///
    func setTimeoutAction(key: SessionTimeoutAction, userId: String)

    /// Sets the two-factor token.
    ///
    /// - Parameters:
    ///   - token: The two-factor token.
    ///   - email: The user's email address.
    ///
    func setTwoFactorToken(_ token: String?, email: String)

    /// Sets the ID of the user's active symmetric encryption key.
    ///
    /// - Parameters:
    ///   - keyId: The ID of the user's active symmetric encryption key, or `nil` to clear it.
    ///   - userId: The user ID associated with the user key ID.
    ///
    func setUserKeyId(_ keyId: String?, userId: String)

    /// Sets whether the user uses key connector.
    ///
    /// - Parameters:
    ///   - usesKeyConnector: Whether the user uses key connector.
    ///   - userId: The user ID to set whether they use key connector.
    ///
    func setUsesKeyConnector(_ usesKeyConnector: Bool, userId: String)

    /// Sets the username generation options for a user ID.
    ///
    /// - Parameters:
    ///   - options: The user's username generation options.
    ///   - userId: The user ID associated with the username generation options.
    ///
    func setUsernameGenerationOptions(_ options: UsernameGenerationOptions?, userId: String)

    /// Sets the time the v2 encrypted migrations grace period started for the user. The SDK owns
    /// writing this value, the app should only clear it to intentionally reset the window.
    ///
    /// - Parameters:
    ///   - date: The time the grace period started, or `nil` to clear it.
    ///   - userId: The user ID.
    ///
    func setV2EncryptedMigrationsGracePeriodStart(_ date: V2EncryptedMigrationsGracePeriodStart?, userId: String)

    /// Sets the user's V2 encryption upgrade token.
    ///
    /// - Parameters:
    ///   - token: The user's V2 encryption upgrade token.
    ///   - userId: The user ID.
    ///
    func setV2UpgradeToken(_ token: V2UpgradeToken?, userId: String)

    /// Get whether the device should be trusted.
    ///
    /// - Returns: Whether to trust the device.
    ///
    func shouldTrustDevice(userId: String) -> Bool?

    /// Gets the Siri & Shortcuts access setting for the user.
    ///
    /// - Parameter userId: The user ID.
    /// - Returns: Whether Siri & Shortcuts access is enabled.
    ///
    func siriAndShortcutsAccess(userId: String) -> Bool

    /// Gets the sync to Authenticator setting for the user.
    ///
    /// - Parameter userId: The user ID associated with the sync to Authenticator value.
    ///
    /// - Returns: Whether to sync TOTP codes with the Authenticator app.
    ///
    func syncToAuthenticator(userId: String) -> Bool

    /// Returns the action taken upon a session timeout.
    ///
    /// - Parameter userId: The user ID associated with the session timeout action.
    /// - Returns: The  user's session timeout action.
    ///
    func timeoutAction(userId: String) -> Int?

    /// Get the two-factor token associated with a user's email.
    ///
    /// - Parameter email: The user's email.
    /// - Returns: The two-factor token.
    ///
    func twoFactorToken(email: String) -> String?

    /// The ID of the user's active symmetric encryption key.
    ///
    /// - Parameter userId: The user ID associated with the stored user key ID.
    /// - Returns: The user key ID, or `nil` if not yet stored.
    ///
    func userKeyId(userId: String) -> String?

    /// Gets the username generation options for a user ID.
    ///
    /// - Parameter userId: The user ID associated with the username generation options.
    /// - Returns: The username generation options for the user ID.
    ///
    func usernameGenerationOptions(userId: String) -> UsernameGenerationOptions?

    /// Gets whether the user uses key connector.
    ///
    /// - Parameter userId: The user ID to check if they use key connector.
    /// - Returns: Whether the user uses key connector.
    ///
    func usesKeyConnector(userId: String) -> Bool

    /// The time the SDK first checked whether the user could be prompted to migrate to v2
    /// encryption, anchoring the two-week grace period before that prompt may be shown.
    ///
    /// - Parameter userId: The user ID associated with the V2 encrypted migrations grace period start.
    /// - Returns: The time the grace period started, or `nil` if the SDK hasn't checked yet.
    ///
    func v2EncryptedMigrationsGracePeriodStart(userId: String) -> V2EncryptedMigrationsGracePeriodStart?

    /// The user's V2 encryption upgrade token.
    ///
    /// - Parameter userId: The user ID associated with the V2 upgrade token.
    /// - Returns: The user's V2 encryption upgrade token.
    ///
    func v2UpgradeToken(userId: String) -> V2UpgradeToken?

    // MARK: Publishers

    /// A publisher for the active account id
    ///
    /// - Returns: The userId `String` of the active account
    ///
    func activeAccountIdPublisher() -> AnyPublisher<String?, Never>
}

// MARK: - DefaultAppSettingsStore

/// A default `AppSettingsStore` which persists app settings in `UserDefaults`.
///
class DefaultAppSettingsStore {
    // MARK: Properties

    /// The `UserDefaults` instance to persist settings.
    let userDefaults: UserDefaults

    /// A subject containing a `String?` for the userId of the active account.
    lazy var activeAccountIdSubject = CurrentValueSubject<String?, Never>(state?.activeUserId)

    /// The bundleId used to set values that are bundleId dependent.
    var bundleId: String {
        Bundle.main.bundleIdentifier ?? Bundle.main.appIdentifier
    }

    // MARK: Initialization

    /// Initialize a `DefaultAppSettingsStore`.
    ///
    /// - Parameter userDefaults: The `UserDefaults` instance to persist settings.
    ///
    init(userDefaults: UserDefaults) {
        self.userDefaults = userDefaults
    }

    // MARK: Private

    /// Fetches a `Bool` for the given key from `UserDefaults`.
    ///
    /// - Parameter key: The key used to store the value.
    /// - Returns: The value associated with the given key.
    ///
    private func fetch(for key: Keys) -> Bool {
        userDefaults.bool(forKey: key.storageKey)
    }

    /// Fetches a `Int` for the given key from `UserDefaults`.
    ///
    /// - Parameter key: The key used to store the value.
    /// - Returns: The value associated with the given key.
    ///
    private func fetch(for key: Keys) -> Int {
        userDefaults.integer(forKey: key.storageKey)
    }

    /// Fetches a `String` for the given key from `UserDefaults`.
    ///
    /// - Parameter key: The key used to store the value.
    /// - Returns: The value associated with the given key.
    ///
    private func fetch(for key: Keys) -> String? {
        userDefaults.string(forKey: key.storageKey)
    }

    /// Fetches and decodes a JSON encoded object for the given key from `UserDefaults`.
    ///
    /// - Parameters:
    ///   - key: The key used to store the value.
    ///   - decoder: The `JSONDecoder` used to decode JSON into the object type.
    /// - Returns: The value associated with the given key, decoded from JSON.
    ///
    private func fetch<T: Codable>(for key: Keys, decoder: JSONDecoder = JSONDecoder()) -> T? {
        guard let string = userDefaults.string(forKey: key.storageKey) else {
            return nil
        }

        do {
            return try decoder.decode(T.self, from: Data(string.utf8))
        } catch {
            Logger.application.error("Error fetching \(key.storageKey) from UserDefaults: \(error)")
            return nil
        }
    }

    /// Stores a `String` associated with the given key in `UserDefaults`.
    ///
    /// - Parameters:
    ///   - value: The value to store associated with the key.
    ///   - key: The key to associate with the value for retrieving it later.
    ///
    private func store(_ value: String?, for key: Keys) {
        userDefaults.set(value, forKey: key.storageKey)
    }

    /// Stores a JSON encoded object associated with the given key in `UserDefaults`.
    ///
    /// - Parameters:
    ///   - value: The value to store as JSON encoded data associated with the key.
    ///   - key:  The key to associate with the value for retrieving it later.
    ///   - encoder: The `JSONEncoder` used to encode the value as JSON.
    ///
    private func store<T: Codable>(_ value: T?, for key: Keys, encoder: JSONEncoder = JSONEncoder()) {
        guard let value else {
            userDefaults.removeObject(forKey: key.storageKey)
            return
        }

        do {
            let data = try encoder.encode(value)
            userDefaults.set(String(data: data, encoding: .utf8), forKey: key.storageKey)
        } catch {
            Logger.application.error(
                "Error storing \(key.storageKey): \(String(describing: value)) to UserDefaults: \(error)",
            )
        }
    }
}

extension DefaultAppSettingsStore: AppSettingsStore, ConfigSettingsStore {
    /// The keys used to store their associated values.
    ///
    enum Keys {
        case accessTokenExpirationDate(userId: String)
        case accountCryptographicState(userId: String)
        case accountSetupAutofill(userId: String)
        case accountSetupImportLogins(userId: String)
        case accountSetupVaultUnlock(userId: String)
        case addSitePromptShown
        case allowSyncOnRefresh(userId: String)
        case allowUniversalClipboard(userId: String)
        case appID
        case appLocale
        case appRehydrationState(userId: String)
        case appTheme
        case archiveOnboardingShown
        case autofillActionCardDismissedDate
        case autofillActionCardOptedOut
        case biometricAuthEnabled(userId: String)
        case clearClipboardValue(userId: String)
        case collapsedVaultListSectionIds(userId: String)
        case connectToWatch(userId: String)
        case debugFeatureFlag(name: String)
        case defaultItemCollectionId(userId: String)
        case defaultItemOrganizationId(userId: String)
        case defaultUriMatch(userId: String)
        case disableAutoTotpCopy(userId: String)
        case disableWebIcons
        case encryptedPin(userId: String)
        case events(userId: String)
        case fillAssistCachedData(userId: String)
        case fillAssistEnabled(userId: String)
        case fillAssistLastFetchTimestamp(userId: String)
        case flightRecorderData
        case hasPerformedSyncAfterLogin(userId: String)
        case hasPersonalSubscription(userId: String)
        case introCarouselShown
        case learnNewLoginActionCardStatus
        case lastRequestToTurnOnCredentialProvider
        case lastSync(userId: String)
        case lastSyncMonotonic(userId: String)
        case lastUserShouldConnectToWatch
        case learnGeneratorActionCardStatus
        case loginRequest
        case manuallyLockedAccount(userId: String)
        case masterPasswordHash(userId: String)
        case migrationVersion
        case notificationsLastRegistrationDate(userId: String)
        // swiftlint:disable:next identifier_name
        case organizationUserNotificationBannerDismissal(userId: String)
        case passwordGenerationOptions(userId: String)
        case pendingAccountSetupOnboarding(userId: String)
        case pendingAppIntentActions
        case pinProtectedUserKey(userId: String) // Replaced by `pinProtectedUserKeyEnvelope`.
        case pinProtectedUserKeyEnvelope(userId: String)
        case planBadgeDismissed(userId: String)
        case preAuthEnvironmentURLs
        case accountCreationEnvironmentURLs(email: String)
        case preAuthServerConfig
        case premiumTrialEndAcknowledged(userId: String)
        case premiumTrialLastDayAlertShown(userId: String)
        case premiumTrialWelcomeShown(userId: String)
        case premiumUpgradeBannerDismissed(userId: String)
        case premiumUpgradePending(userId: String)
        case previousPersonalPremium(userId: String)
        case rememberedEmail
        case rememberedOrgIdentifier
        case reviewPromptData
        case serverConfig(userId: String)
        case shouldTrustDevice(userId: String)
        case siriAndShortcutsAccess(userId: String)
        case syncToAuthenticator(userId: String)
        case state
        case subscriptionAttentionCardVisible(userId: String)
        case twoFactorToken(email: String)
        case upgradedToPremiumActionCardVisible(userId: String)
        case userKeyId(userId: String)
        case usernameGenerationOptions(userId: String)
        case usesKeyConnector(userId: String)
        case v2EncryptedMigrationsGracePeriodStart(userId: String)
        case v2UpgradeToken(userId: String)
        case vaultTimeoutAction(userId: String)

        /// Returns the key used to store the data under for retrieving it later.
        var storageKey: String {
            let key = switch self {
            case let .accessTokenExpirationDate(userId):
                "accessTokenExpirationDate_\(userId)"
            case let .accountCryptographicState(userId):
                "accountCryptographicState_\(userId)"
            case let .accountSetupAutofill(userId):
                "accountSetupAutofill_\(userId)"
            case let .accountSetupImportLogins(userId):
                "accountSetupImportLogins_\(userId)"
            case let .accountSetupVaultUnlock(userId):
                "accountSetupVaultUnlock_\(userId)"
            case .addSitePromptShown:
                "addSitePromptShown"
            case let .allowSyncOnRefresh(userId):
                "syncOnRefresh_\(userId)"
            case let .allowUniversalClipboard(userId):
                "allowUniversalClipboard_\(userId)"
            case .appID:
                "appId"
            case .appLocale:
                "appLocale"
            case let .appRehydrationState(userId):
                "appRehydrationState_\(userId)"
            case .appTheme:
                "theme"
            case .archiveOnboardingShown:
                "archiveOnboardingShown"
            case .autofillActionCardDismissedDate:
                "autofillActionCardDismissedDate"
            case .autofillActionCardOptedOut:
                "autofillActionCardOptedOut"
            case let .biometricAuthEnabled(userId):
                "biometricUnlock_\(userId)"
            case let .clearClipboardValue(userId):
                "clearClipboard_\(userId)"
            case let .collapsedVaultListSectionIds(userId):
                "collapsedVaultListSectionIds_\(userId)"
            case let .connectToWatch(userId):
                "shouldConnectToWatch_\(userId)"
            case let .debugFeatureFlag(name):
                "debugFeatureFlag_\(name)"
            case let .defaultItemCollectionId(userId):
                "defaultItemCollectionId_\(userId)"
            case let .defaultItemOrganizationId(userId):
                "defaultItemOrganizationId_\(userId)"
            case let .defaultUriMatch(userId):
                "defaultUriMatch_\(userId)"
            case let .disableAutoTotpCopy(userId):
                "disableAutoTotpCopy_\(userId)"
            case .disableWebIcons:
                "disableFavicon"
            case let .encryptedPin(userId):
                "protectedPin_\(userId)"
            case let .events(userId):
                "events_\(userId)"
            case let .fillAssistCachedData(userId):
                "fillAssistCachedData_\(userId)"
            case let .fillAssistEnabled(userId):
                "fillAssistEnabled_\(userId)"
            case let .fillAssistLastFetchTimestamp(userId):
                "fillAssistLastFetchTimestamp_\(userId)"
            case .flightRecorderData:
                "flightRecorderData"
            case let .hasPerformedSyncAfterLogin(userId):
                "hasPerformedSyncAfterLogin_\(userId)"
            case let .hasPersonalSubscription(userId):
                "hasPersonalSubscription_\(userId)"
            case .introCarouselShown:
                "introCarouselShown"
            case .learnNewLoginActionCardStatus:
                "learnNewLoginActionCardStatus"
            case .lastRequestToTurnOnCredentialProvider:
                "lastRequestToTurnOnCredentialProvider"
            case let .lastSync(userId):
                "lastSync_\(userId)"
            case let .lastSyncMonotonic(userId):
                "lastSyncMonotonic_\(userId)"
            case .learnGeneratorActionCardStatus:
                "learnGeneratorActionCardStatus"
            case .lastUserShouldConnectToWatch:
                "lastUserShouldConnectToWatch"
            case .loginRequest:
                "passwordlessLoginNotificationKey"
            case let .manuallyLockedAccount(userId):
                "manuallyLockedAccount_\(userId)"
            case let .masterPasswordHash(userId):
                "keyHash_\(userId)"
            case .migrationVersion:
                "migrationVersion"
            case let .notificationsLastRegistrationDate(userId):
                "pushLastRegistrationDate_\(userId)"
            case let .organizationUserNotificationBannerDismissal(userId):
                "organizationUserNotificationBannerDismissal_\(userId)"
            case let .passwordGenerationOptions(userId):
                "passwordGenerationOptions_\(userId)"
            case let .pendingAccountSetupOnboarding(userId):
                "pendingAccountSetupOnboarding_\(userId)"
            case .pendingAppIntentActions:
                "pendingAppIntentActions"
            case let .pinProtectedUserKey(userId):
                "pinKeyEncryptedUserKey_\(userId)"
            case let .pinProtectedUserKeyEnvelope(userId):
                "pinProtectedUserKeyEnvelope_\(userId)"
            case let .planBadgeDismissed(userId):
                "planBadgeDismissed_\(userId)"
            case .preAuthEnvironmentURLs:
                "preAuthEnvironmentUrls"
            case let .accountCreationEnvironmentURLs(email):
                "accountCreationEnvironmentUrls_\(email)"
            case .preAuthServerConfig:
                "preAuthServerConfig"
            case let .premiumTrialEndAcknowledged(userId):
                "premiumTrialEndAcknowledged_\(userId)"
            case let .premiumTrialLastDayAlertShown(userId):
                "premiumTrialLastDayAlertShown_\(userId)"
            case let .premiumTrialWelcomeShown(userId):
                "premiumTrialWelcomeShown_\(userId)"
            case let .premiumUpgradeBannerDismissed(userId):
                "premiumUpgradeBannerDismissed_\(userId)"
            case let .premiumUpgradePending(userId):
                "premiumUpgradePending_\(userId)"
            case let .previousPersonalPremium(userId):
                "previousPersonalPremium_\(userId)"
            case .rememberedEmail:
                "rememberedEmail"
            case .rememberedOrgIdentifier:
                "rememberedOrgIdentifier"
            case .reviewPromptData:
                "reviewPromptData"
            case let .serverConfig(userId):
                "serverConfig_\(userId)"
            case let .shouldTrustDevice(userId):
                "shouldTrustDevice_\(userId)"
            case .state:
                "state"
            case let .siriAndShortcutsAccess(userId):
                "siriAndShortcutsAccess_\(userId)"
            case let .subscriptionAttentionCardVisible(userId):
                "subscriptionAttentionCardVisible_\(userId)"
            case let .syncToAuthenticator(userId):
                "shouldSyncToAuthenticator_\(userId)"
            case let .twoFactorToken(email):
                "twoFactorToken_\(email)"
            case let .upgradedToPremiumActionCardVisible(userId):
                "upgradedToPremiumActionCardVisible_\(userId)"
            case let .userKeyId(userId):
                "userKeyId_\(userId)"
            case let .usernameGenerationOptions(userId):
                "usernameGenerationOptions_\(userId)"
            case let .usesKeyConnector(userId):
                "usesKeyConnector_\(userId)"
            case let .v2EncryptedMigrationsGracePeriodStart(userId):
                "v2EncryptedMigrationsGracePeriodStart_\(userId)"
            case let .v2UpgradeToken(userId):
                "v2UpgradeToken_\(userId)"
            case let .vaultTimeoutAction(userId):
                "vaultTimeoutAction_\(userId)"
            }
            return "bwPreferencesStorage:\(key)"
        }
    }

    var addSitePromptShown: Bool {
        get { fetch(for: .addSitePromptShown) }
        set { store(newValue, for: .addSitePromptShown) }
    }

    var appLocale: String? {
        get { fetch(for: .appLocale) }
        set { store(newValue, for: .appLocale) }
    }

    var appTheme: String? {
        get { fetch(for: .appTheme) }
        set { store(newValue, for: .appTheme) }
    }

    var archiveOnboardingShown: Bool {
        get { fetch(for: .archiveOnboardingShown) }
        set { store(newValue, for: .archiveOnboardingShown) }
    }

    var cachedActiveUserId: String? {
        activeAccountIdSubject.value
    }

    var disableWebIcons: Bool {
        get { fetch(for: .disableWebIcons) }
        set { store(newValue, for: .disableWebIcons) }
    }

    var flightRecorderData: FlightRecorderData? {
        get { fetch(for: .flightRecorderData) }
        set { store(newValue, for: .flightRecorderData) }
    }

    var introCarouselShown: Bool {
        get { fetch(for: .introCarouselShown) }
        set { store(newValue, for: .introCarouselShown) }
    }

    var learnNewLoginActionCardStatus: AccountSetupProgress {
        get { fetch(for: .learnNewLoginActionCardStatus) ?? .incomplete }
        set { store(newValue, for: .learnNewLoginActionCardStatus) }
    }

    var lastUserShouldConnectToWatch: Bool {
        get { fetch(for: .lastUserShouldConnectToWatch) }
        set { store(newValue, for: .lastUserShouldConnectToWatch) }
    }

    var learnGeneratorActionCardStatus: AccountSetupProgress {
        get { fetch(for: .learnGeneratorActionCardStatus) ?? .incomplete }
        set { store(newValue, for: .learnGeneratorActionCardStatus) }
    }

    var loginRequest: LoginRequestNotification? {
        get { fetch(for: .loginRequest) }
        set { store(newValue, for: .loginRequest) }
    }

    var migrationVersion: Int {
        get { fetch(for: .migrationVersion) }
        set { store(newValue, for: .migrationVersion) }
    }

    var pendingAppIntentActions: [PendingAppIntentAction]? {
        get { fetch(for: .pendingAppIntentActions) }
        set { store(newValue, for: .pendingAppIntentActions) }
    }

    var preAuthEnvironmentURLs: EnvironmentURLData? {
        get { fetch(for: .preAuthEnvironmentURLs) }
        set { store(newValue, for: .preAuthEnvironmentURLs) }
    }

    var preAuthServerConfig: ServerConfig? {
        get { fetch(for: .preAuthServerConfig) }
        set { store(newValue, for: .preAuthServerConfig) }
    }

    var rememberedEmail: String? {
        get { fetch(for: .rememberedEmail) }
        set { store(newValue, for: .rememberedEmail) }
    }

    var rememberedOrgIdentifier: String? {
        get { fetch(for: .rememberedOrgIdentifier) }
        set { store(newValue, for: .rememberedOrgIdentifier) }
    }

    var reviewPromptData: ReviewPromptData? {
        get { fetch(for: .reviewPromptData) }
        set { store(newValue, for: .reviewPromptData) }
    }

    var state: State? {
        get { fetch(for: .state) }
        set {
            activeAccountIdSubject.send(newValue?.activeUserId)
            return store(newValue, for: .state)
        }
    }

    func accessTokenExpirationDate(userId: String) -> Date? {
        fetch(for: .accessTokenExpirationDate(userId: userId))
    }

    func accountCryptographicState(userId: String) -> WrappedAccountCryptographicState? {
        fetch(for: .accountCryptographicState(userId: userId))
    }

    func accountSetupAutofill(userId: String) -> AccountSetupProgress? {
        fetch(for: .accountSetupAutofill(userId: userId))
    }

    func accountSetupImportLogins(userId: String) -> AccountSetupProgress? {
        fetch(for: .accountSetupImportLogins(userId: userId))
    }

    func accountSetupVaultUnlock(userId: String) -> AccountSetupProgress? {
        fetch(for: .accountSetupVaultUnlock(userId: userId))
    }

    func allowSyncOnRefresh(userId: String) -> Bool {
        fetch(for: .allowSyncOnRefresh(userId: userId))
    }

    func allowUniversalClipboard(userId: String) -> Bool {
        fetch(for: .allowUniversalClipboard(userId: userId))
    }

    func appRehydrationState(userId: String) -> AppRehydrationState? {
        fetch(for: .appRehydrationState(userId: userId))
    }

    func autofillActionCardDismissedDate() -> Date? {
        fetch(for: .autofillActionCardDismissedDate).map { Date(timeIntervalSince1970: $0) }
    }

    func autofillActionCardOptedOut() -> Bool {
        fetch(for: .autofillActionCardOptedOut)
    }

    func clearClipboardValue(userId: String) -> ClearClipboardValue {
        if let rawValue: Int = fetch(for: .clearClipboardValue(userId: userId)),
           let value = ClearClipboardValue(rawValue: rawValue) {
            return value
        }
        return .never
    }

    func collapsedVaultListSectionIds(userId: String) -> [String] {
        fetch(for: .collapsedVaultListSectionIds(userId: userId)) ?? []
    }

    func connectToWatch(userId: String) -> Bool {
        fetch(for: .connectToWatch(userId: userId))
    }

    func debugFeatureFlag(name: String) -> Bool? {
        fetch(for: .debugFeatureFlag(name: name))
    }

    func defaultItemCollectionId(userId: String) -> String? {
        fetch(for: .defaultItemCollectionId(userId: userId))
    }

    func defaultItemOrganizationId(userId: String) -> String? {
        fetch(for: .defaultItemOrganizationId(userId: userId))
    }

    func defaultUriMatchType(userId: String) -> UriMatchType? {
        fetch(for: .defaultUriMatch(userId: userId))
    }

    func disableAutoTotpCopy(userId: String) -> Bool {
        fetch(for: .disableAutoTotpCopy(userId: userId))
    }

    func encryptedPin(userId: String) -> String? {
        fetch(for: .encryptedPin(userId: userId))
    }

    func events(userId: String) -> [EventData] {
        fetch(for: .events(userId: userId)) ?? []
    }

    func fillAssistCachedData(userId: String) -> FillAssistCachedData? {
        fetch(for: .fillAssistCachedData(userId: userId))
    }

    func fillAssistEnabled(userId: String) -> Bool {
        fetch(for: .fillAssistEnabled(userId: userId))
    }

    func fillAssistLastFetchTimestamp(userId: String) -> Date? {
        fetch(for: .fillAssistLastFetchTimestamp(userId: userId))
    }

    func hasPerformedSyncAfterLogin(userId: String) -> Bool {
        fetch(for: .hasPerformedSyncAfterLogin(userId: userId))
    }

    func hasPersonalSubscription(userId: String) -> Bool? {
        fetch(for: .hasPersonalSubscription(userId: userId))
    }

    func isBiometricAuthenticationEnabled(userId: String) -> Bool {
        fetch(for: .biometricAuthEnabled(userId: userId))
    }

    func lastRequestToTurnOnCredentialProvider() -> Date? {
        fetch(for: .lastRequestToTurnOnCredentialProvider).map { Date(timeIntervalSince1970: $0) }
    }

    func lastSyncTime(userId: String) -> Date? {
        fetch(for: .lastSync(userId: userId)).map { Date(timeIntervalSince1970: $0) }
    }

    func lastSyncMonotonicTime(userId: String) -> TimeInterval? {
        fetch(for: .lastSyncMonotonic(userId: userId))
    }

    func manuallyLockedAccount(userId: String) -> Bool {
        fetch(for: .manuallyLockedAccount(userId: userId))
    }

    func masterPasswordHash(userId: String) -> String? {
        fetch(for: .masterPasswordHash(userId: userId))
    }

    func notificationsLastRegistrationDate(userId: String) -> Date? {
        fetch(for: .notificationsLastRegistrationDate(userId: userId)).map { Date(timeIntervalSince1970: $0) }
    }

    func organizationUserNotificationBannerDismissal(
        userId: String,
    ) -> OrganizationUserNotificationBannerDismissal? {
        fetch(for: .organizationUserNotificationBannerDismissal(userId: userId))
    }

    func overrideDebugFeatureFlag(name: String, value: Bool?) {
        store(value, for: .debugFeatureFlag(name: name))
    }

    func passwordGenerationOptions(userId: String) -> PasswordGenerationOptions? {
        fetch(for: .passwordGenerationOptions(userId: userId))
    }

    func pendingAccountSetupOnboarding(userId: String) -> Bool? {
        fetch(for: .pendingAccountSetupOnboarding(userId: userId))
    }

    func pinProtectedUserKey(userId: String) -> String? {
        fetch(for: .pinProtectedUserKey(userId: userId))
    }

    func pinProtectedUserKeyEnvelope(userId: String) -> String? {
        fetch(for: .pinProtectedUserKeyEnvelope(userId: userId))
    }

    func planBadgeDismissed(userId: String) -> Bool {
        fetch(for: .planBadgeDismissed(userId: userId))
    }

    func premiumTrialEndAcknowledged(userId: String) -> Bool {
        fetch(for: .premiumTrialEndAcknowledged(userId: userId))
    }

    func premiumTrialLastDayAlertShown(userId: String) -> Bool {
        fetch(for: .premiumTrialLastDayAlertShown(userId: userId))
    }

    func premiumTrialWelcomeShown(userId: String) -> Bool {
        fetch(for: .premiumTrialWelcomeShown(userId: userId))
    }

    func premiumUpgradeBannerDismissed(userId: String) -> Bool {
        fetch(for: .premiumUpgradeBannerDismissed(userId: userId))
    }

    func premiumUpgradePending(userId: String) -> Bool {
        fetch(for: .premiumUpgradePending(userId: userId))
    }

    func previousPersonalPremium(userId: String) -> Bool? {
        fetch(for: .previousPersonalPremium(userId: userId))
    }

    func subscriptionAttentionCardVisible(userId: String) -> Bool {
        fetch(for: .subscriptionAttentionCardVisible(userId: userId))
    }

    func upgradedToPremiumActionCardVisible(userId: String) -> Bool {
        fetch(for: .upgradedToPremiumActionCardVisible(userId: userId))
    }

    func accountCreationEnvironmentURLs(email: String) -> EnvironmentURLData? {
        fetch(
            for: .accountCreationEnvironmentURLs(email: email),
        )
    }

    func serverConfig(userId: String) -> ServerConfig? {
        fetch(for: .serverConfig(userId: userId))
    }

    func setAccessTokenExpirationDate(_ expirationDate: Date?, userId: String) {
        store(expirationDate, for: .accessTokenExpirationDate(userId: userId))
    }

    func setAccountCryptographicState(_ state: WrappedAccountCryptographicState?, userId: String) {
        store(state, for: .accountCryptographicState(userId: userId))
    }

    func setAccountSetupAutofill(_ autofillSetup: AccountSetupProgress?, userId: String) {
        store(autofillSetup, for: .accountSetupAutofill(userId: userId))
    }

    func setAccountSetupImportLogins(_ importLoginsSetup: AccountSetupProgress?, userId: String) {
        store(importLoginsSetup, for: .accountSetupImportLogins(userId: userId))
    }

    func setAccountSetupVaultUnlock(_ vaultUnlockSetup: AccountSetupProgress?, userId: String) {
        store(vaultUnlockSetup, for: .accountSetupVaultUnlock(userId: userId))
    }

    func setAllowSyncOnRefresh(_ allowSyncOnRefresh: Bool?, userId: String) {
        store(allowSyncOnRefresh, for: .allowSyncOnRefresh(userId: userId))
    }

    func setAllowUniversalClipboard(_ allowUniversalClipboard: Bool?, userId: String) {
        store(allowUniversalClipboard, for: .allowUniversalClipboard(userId: userId))
    }

    func setAppRehydrationState(_ state: AppRehydrationState?, userId: String) {
        store(state, for: .appRehydrationState(userId: userId))
    }

    func setAutofillActionCardDismissedDate(_ date: Date?) {
        store(date?.timeIntervalSince1970, for: .autofillActionCardDismissedDate)
    }

    func setAutofillActionCardOptedOut(_ optedOut: Bool) {
        store(optedOut, for: .autofillActionCardOptedOut)
    }

    func setBiometricAuthenticationEnabled(_ isEnabled: Bool?, for userId: String) {
        store(isEnabled, for: .biometricAuthEnabled(userId: userId))
    }

    func setClearClipboardValue(_ clearClipboardValue: ClearClipboardValue?, userId: String) {
        store(clearClipboardValue?.rawValue, for: .clearClipboardValue(userId: userId))
    }

    func setCollapsedVaultListSectionIds(_ ids: [String], userId: String) {
        store(ids, for: .collapsedVaultListSectionIds(userId: userId))
    }

    func setConnectToWatch(_ connectToWatch: Bool, userId: String) {
        store(connectToWatch, for: .connectToWatch(userId: userId))
    }

    func setDefaultItemCollectionId(_ collectionId: String?, userId: String) {
        store(collectionId, for: .defaultItemCollectionId(userId: userId))
    }

    func setDefaultItemOrganizationId(_ organizationId: String?, userId: String) {
        store(organizationId, for: .defaultItemOrganizationId(userId: userId))
    }

    func setDefaultUriMatchType(_ uriMatchType: UriMatchType?, userId: String) {
        store(uriMatchType, for: .defaultUriMatch(userId: userId))
    }

    func setDisableAutoTotpCopy(_ disableAutoTotpCopy: Bool?, userId: String) {
        store(disableAutoTotpCopy, for: .disableAutoTotpCopy(userId: userId))
    }

    func setEncryptedPin(_ encryptedPin: String?, userId: String) {
        store(encryptedPin, for: .encryptedPin(userId: userId))
    }

    func setEvents(_ events: [EventData], userId: String) {
        store(events, for: .events(userId: userId))
    }

    func setFillAssistCachedData(_ data: FillAssistCachedData?, userId: String) {
        store(data, for: .fillAssistCachedData(userId: userId))
    }

    func setFillAssistEnabled(_ fillAssistEnabled: Bool?, userId: String) {
        store(fillAssistEnabled, for: .fillAssistEnabled(userId: userId))
    }

    func setFillAssistLastFetchTimestamp(_ timestamp: Date?, userId: String) {
        store(timestamp, for: .fillAssistLastFetchTimestamp(userId: userId))
    }

    func setHasPerformedSyncAfterLogin(_ hasBeenPerformed: Bool?, userId: String) {
        store(hasBeenPerformed, for: .hasPerformedSyncAfterLogin(userId: userId))
    }

    func setHasPersonalSubscription(_ hasPersonalSubscription: Bool?, userId: String) {
        store(hasPersonalSubscription, for: .hasPersonalSubscription(userId: userId))
    }

    func setLastRequestToTurnOnCredentialProvider(_ date: Date?) {
        store(date?.timeIntervalSince1970, for: .lastRequestToTurnOnCredentialProvider)
    }

    func setLastSyncTime(_ date: Date?, userId: String) {
        store(date?.timeIntervalSince1970, for: .lastSync(userId: userId))
    }

    func setLastSyncMonotonicTime(_ monotonicTime: TimeInterval?, userId: String) {
        store(monotonicTime, for: .lastSyncMonotonic(userId: userId))
    }

    func setManuallyLockedAccount(_ isLocked: Bool, userId: String) {
        store(isLocked, for: .manuallyLockedAccount(userId: userId))
    }

    func setMasterPasswordHash(_ hash: String?, userId: String) {
        store(hash, for: .masterPasswordHash(userId: userId))
    }

    func setNotificationsLastRegistrationDate(_ date: Date?, userId: String) {
        store(date?.timeIntervalSince1970, for: .notificationsLastRegistrationDate(userId: userId))
    }

    func setOrganizationUserNotificationBannerDismissal(
        _ dismissal: OrganizationUserNotificationBannerDismissal?,
        userId: String,
    ) {
        store(dismissal, for: .organizationUserNotificationBannerDismissal(userId: userId))
    }

    func setPasswordGenerationOptions(_ options: PasswordGenerationOptions?, userId: String) {
        store(options, for: .passwordGenerationOptions(userId: userId))
    }

    func setPendingAccountSetupOnboarding(_ isPending: Bool?, userId: String) {
        store(isPending, for: .pendingAccountSetupOnboarding(userId: userId))
    }

    func setPinProtectedUserKey(key: String?, userId: String) {
        store(key, for: .pinProtectedUserKey(userId: userId))
    }

    func setPinProtectedUserKeyEnvelope(key: String?, userId: String) {
        store(key, for: .pinProtectedUserKeyEnvelope(userId: userId))
    }

    func setPlanBadgeDismissed(_ dismissed: Bool, userId: String) {
        store(dismissed, for: .planBadgeDismissed(userId: userId))
    }

    func setPremiumTrialEndAcknowledged(_ acknowledged: Bool, userId: String) {
        store(acknowledged, for: .premiumTrialEndAcknowledged(userId: userId))
    }

    func setPremiumTrialLastDayAlertShown(_ shown: Bool, userId: String) {
        store(shown, for: .premiumTrialLastDayAlertShown(userId: userId))
    }

    func setPremiumTrialWelcomeShown(_ shown: Bool, userId: String) {
        store(shown, for: .premiumTrialWelcomeShown(userId: userId))
    }

    func setPremiumUpgradeBannerDismissed(_ dismissed: Bool, userId: String) {
        store(dismissed, for: .premiumUpgradeBannerDismissed(userId: userId))
    }

    func setPremiumUpgradePending(_ pending: Bool, userId: String) {
        store(pending, for: .premiumUpgradePending(userId: userId))
    }

    func setPreviousPersonalPremium(_ previousPersonalPremium: Bool?, userId: String) {
        store(previousPersonalPremium, for: .previousPersonalPremium(userId: userId))
    }

    func setSubscriptionAttentionCardVisible(_ visible: Bool, userId: String) {
        store(visible, for: .subscriptionAttentionCardVisible(userId: userId))
    }

    func setUpgradedToPremiumActionCardVisible(_ visible: Bool, userId: String) {
        store(visible, for: .upgradedToPremiumActionCardVisible(userId: userId))
    }

    func setAccountCreationEnvironmentURLs(environmentURLData: EnvironmentURLData, email: String) {
        store(environmentURLData, for: .accountCreationEnvironmentURLs(email: email))
    }

    func setServerConfig(_ config: ServerConfig?, userId: String) {
        store(config, for: .serverConfig(userId: userId))
    }

    func setShouldTrustDevice(shouldTrustDevice: Bool?, userId: String) {
        store(shouldTrustDevice, for: .shouldTrustDevice(userId: userId))
    }

    func setSyncToAuthenticator(_ syncToAuthenticator: Bool, userId: String) {
        store(syncToAuthenticator, for: .syncToAuthenticator(userId: userId))
    }

    func setTimeoutAction(key: SessionTimeoutAction, userId: String) {
        store(key, for: .vaultTimeoutAction(userId: userId))
    }

    func setTwoFactorToken(_ token: String?, email: String) {
        store(token, for: .twoFactorToken(email: email))
    }

    func setUserKeyId(_ keyId: String?, userId: String) {
        store(keyId, for: .userKeyId(userId: userId))
    }

    func setUsernameGenerationOptions(_ options: UsernameGenerationOptions?, userId: String) {
        store(options, for: .usernameGenerationOptions(userId: userId))
    }

    func setUsesKeyConnector(_ usesKeyConnector: Bool, userId: String) {
        store(usesKeyConnector, for: .usesKeyConnector(userId: userId))
    }

    func setV2EncryptedMigrationsGracePeriodStart(_ date: V2EncryptedMigrationsGracePeriodStart?, userId: String) {
        store(date?.timeIntervalSince1970, for: .v2EncryptedMigrationsGracePeriodStart(userId: userId))
    }

    func setV2UpgradeToken(_ token: V2UpgradeToken?, userId: String) {
        store(token, for: .v2UpgradeToken(userId: userId))
    }

    func setSiriAndShortcutsAccess(_ siriAndShortcutsAccess: Bool, userId: String) {
        store(siriAndShortcutsAccess, for: .siriAndShortcutsAccess(userId: userId))
    }

    func siriAndShortcutsAccess(userId: String) -> Bool {
        fetch(for: .siriAndShortcutsAccess(userId: userId))
    }

    func syncToAuthenticator(userId: String) -> Bool {
        fetch(for: .syncToAuthenticator(userId: userId))
    }

    func timeoutAction(userId: String) -> Int? {
        fetch(for: .vaultTimeoutAction(userId: userId))
    }

    func twoFactorToken(email: String) -> String? {
        fetch(for: .twoFactorToken(email: email))
    }

    func userKeyId(userId: String) -> String? {
        fetch(for: .userKeyId(userId: userId))
    }

    func usernameGenerationOptions(userId: String) -> UsernameGenerationOptions? {
        fetch(for: .usernameGenerationOptions(userId: userId))
    }

    func usesKeyConnector(userId: String) -> Bool {
        fetch(for: .usesKeyConnector(userId: userId))
    }

    func v2EncryptedMigrationsGracePeriodStart(userId: String) -> V2EncryptedMigrationsGracePeriodStart? {
        fetch(for: .v2EncryptedMigrationsGracePeriodStart(userId: userId)).map { Date(timeIntervalSince1970: $0) }
    }

    func v2UpgradeToken(userId: String) -> V2UpgradeToken? {
        fetch(for: .v2UpgradeToken(userId: userId))
    }

    func activeAccountIdPublisher() -> AnyPublisher<String?, Never> {
        activeAccountIdSubject.eraseToAnyPublisher()
    }

    func shouldTrustDevice(userId: String) -> Bool? {
        fetch(for: .shouldTrustDevice(userId: userId))
    }
}

// MARK: AppIDSettingsStore

extension DefaultAppSettingsStore: AppIDSettingsStore {
    var appID: String? {
        get { fetch(for: .appID) }
        set { store(newValue, for: .appID) }
    }
}
