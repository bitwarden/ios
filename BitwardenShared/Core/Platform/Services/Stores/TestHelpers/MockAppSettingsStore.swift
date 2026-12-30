import BitwardenKit
import BitwardenSdk
import Combine
import Foundation

@testable import BitwardenShared

// swiftlint:disable file_length

class MockAppSettingsStore: AppSettingsStore { // swiftlint:disable:this type_body_length
    var accessTokenExpirationDateByUserId = [String: Date]()
    var accountCryptographicStates = [String: WrappedAccountCryptographicState]()
    var accountSetupAutofill = [String: AccountSetupProgress]()
    var accountSetupImportLogins = [String: AccountSetupProgress]()
    var accountSetupVaultUnlock = [String: AccountSetupProgress]()
    var addSitePromptShown = false
    var allowSyncOnRefreshes = [String: Bool]()
    var allowUniversalClipboardByUserId = [String: Bool]()
    var appId: String?
    var appLocale: String?
    var appRehydrationState = [String: AppRehydrationState]()
    var appTheme: String?
    var archiveOnboardingShown = false
    var autofillActionCardDismissedDateValue: Date?
    var autofillActionCardOptedOutValue = false
    var cachedActiveUserId: String?
    var disableWebIcons = false
    var flightRecorderData: FlightRecorderData?
    var introCarouselShown = false
    var lastUserShouldConnectToWatch = false
    var learnGeneratorActionCardStatus: AccountSetupProgress = .incomplete
    var learnNewLoginActionCardStatus: AccountSetupProgress = .incomplete
    var loginRequest: LoginRequestNotification?
    var migrationVersion = 0
    var overrideDebugFeatureFlagCalled = false
    var pendingAppIntentActions: [PendingAppIntentAction]?
    var preAuthEnvironmentURLs: EnvironmentURLData?
    var preAuthServerConfig: ServerConfig?
    var rememberedEmail: String?
    var rememberedOrgIdentifier: String?
    var reviewPromptData: BitwardenShared.ReviewPromptData?

    var biometricAuthenticationEnabled = [String: Bool?]()
    var clearClipboardValues = [String: ClearClipboardValue]()
    var collapsedVaultListSectionIdsByUserId = [String: [String]]()
    var connectToWatchByUserId = [String: Bool]()
    var defaultItemCollectionIdByUserId = [String: String]()
    var defaultItemOrganizationIdByUserId = [String: String]()
    var defaultUriMatchTypeByUserId = [String: BitwardenShared.UriMatchType]()
    var disableAutoTotpCopyByUserId = [String: Bool]()
    var encryptedPinByUserId = [String: String]()
    var eventsByUserId = [String: [EventData]]()
    var featureFlags = [String: Bool]()
    var fillAssistCachedDataByUserId = [String: FillAssistCachedData]()
    var fillAssistEnabledByUserId = [String: Bool]()
    var fillAssistLastFetchTimestampByUserId = [String: Date]()
    var hasPerformedSyncAfterLogin = [String: Bool]()
    var hasPersonalSubscriptionByUserId = [String: Bool]()
    var lastActiveTime = [String: Date]()
    var lastRequestToTurnOnCredentialProviderDate: Date? // swiftlint:disable:this identifier_name
    var lastSyncMonotonicTimeByUserId = [String: TimeInterval?]()
    var lastSyncTimeByUserId = [String: Date]()
    var manuallyLockedAccounts = [String: Bool]()
    var masterPasswordHashes = [String: String]()
    var notificationsLastRegistrationDates = [String: Date]()
    // swiftlint:disable:next identifier_name
    var organizationUserNotificationBannerDismissals = [String: OrganizationUserNotificationBannerDismissal]()
    var passwordGenerationOptions = [String: PasswordGenerationOptions]()
    var pendingAccountSetupOnboarding = [String: Bool]()
    var pinProtectedUserKey = [String: String]()
    var pinProtectedUserKeyEnvelope = [String: String]()
    var planBadgeDismissedByUserId = [String: Bool]()
    var premiumTrialEndAcknowledgedByUserId = [String: Bool]()
    var premiumTrialLastDayAlertShownByUserId = [String: Bool]()
    var premiumTrialWelcomeShownByUserId = [String: Bool]()
    var premiumUpgradeBannerDismissedByUserId = [String: Bool]()
    var premiumUpgradePendingByUserId = [String: Bool]()
    var previousPersonalPremiumByUserId = [String: Bool]()
    var subscriptionAttentionCardVisibleByUserId = [String: Bool]()
    var upgradedToPremiumCardVisibleByUserId = [String: Bool]()
    var accountCreationEnvironmentURLs = [String: EnvironmentURLData]()
    var serverConfig = [String: ServerConfig]()
    var shouldTrustDevice = [String: Bool?]()
    var siriAndShortcutsAccess = [String: Bool]()
    var syncToAuthenticatorByUserId = [String: Bool]()
    var timeoutAction = [String: Int]()
    var twoFactorTokens = [String: String]()
    var userKeyIdByUserId = [String: String]()
    var usesKeyConnector = [String: Bool]()
    var v2EncryptedMigrationsGracePeriodStarts = [String: V2EncryptedMigrationsGracePeriodStart]()
    var v2UpgradeTokenByUserId = [String: V2UpgradeToken]()
    var vaultTimeout = [String: Int]()
    var state: State? {
        didSet {
            activeIdSubject.send(state?.activeUserId)
        }
    }

    var unsuccessfulUnlockAttempts = [String: Int]()
    var usernameGenerationOptions = [String: UsernameGenerationOptions]()

    var activeIdSubject = CurrentValueSubject<String?, Never>(nil)

    func accessTokenExpirationDate(userId: String) -> Date? {
        accessTokenExpirationDateByUserId[userId]
    }

    func accountCryptographicState(userId: String) -> WrappedAccountCryptographicState? {
        accountCryptographicStates[userId]
    }

    func accountSetupAutofill(userId: String) -> AccountSetupProgress? {
        accountSetupAutofill[userId]
    }

    func accountSetupImportLogins(userId: String) -> AccountSetupProgress? {
        accountSetupImportLogins[userId]
    }

    func accountSetupVaultUnlock(userId: String) -> AccountSetupProgress? {
        accountSetupVaultUnlock[userId]
    }

    func allowSyncOnRefresh(userId: String) -> Bool {
        allowSyncOnRefreshes[userId] ?? false
    }

    func allowUniversalClipboard(userId: String) -> Bool {
        allowUniversalClipboardByUserId[userId] ?? false
    }

    func appRehydrationState(userId: String) -> BitwardenShared.AppRehydrationState? {
        appRehydrationState[userId]
    }

    func autofillActionCardDismissedDate() -> Date? {
        autofillActionCardDismissedDateValue
    }

    func autofillActionCardOptedOut() -> Bool {
        autofillActionCardOptedOutValue
    }

    func clearClipboardValue(userId: String) -> ClearClipboardValue {
        clearClipboardValues[userId] ?? .never
    }

    func collapsedVaultListSectionIds(userId: String) -> [String] {
        collapsedVaultListSectionIdsByUserId[userId] ?? []
    }

    func connectToWatch(userId: String) -> Bool {
        connectToWatchByUserId[userId] ?? false
    }

    func debugFeatureFlag(name: String) -> Bool? {
        featureFlags[name]
    }

    func defaultItemCollectionId(userId: String) -> String? {
        defaultItemCollectionIdByUserId[userId]
    }

    func defaultItemOrganizationId(userId: String) -> String? {
        defaultItemOrganizationIdByUserId[userId]
    }

    func defaultUriMatchType(userId: String) -> BitwardenShared.UriMatchType? {
        defaultUriMatchTypeByUserId[userId]
    }

    func disableAutoTotpCopy(userId: String) -> Bool {
        disableAutoTotpCopyByUserId[userId] ?? false
    }

    func encryptedPin(userId: String) -> String? {
        encryptedPinByUserId[userId]
    }

    func events(userId: String) -> [EventData] {
        eventsByUserId[userId] ?? []
    }

    func fillAssistCachedData(userId: String) -> FillAssistCachedData? {
        fillAssistCachedDataByUserId[userId]
    }

    func fillAssistEnabled(userId: String) -> Bool {
        fillAssistEnabledByUserId[userId] ?? false
    }

    func fillAssistLastFetchTimestamp(userId: String) -> Date? {
        fillAssistLastFetchTimestampByUserId[userId]
    }

    func hasPerformedSyncAfterLogin(userId: String) -> Bool {
        hasPerformedSyncAfterLogin[userId] ?? false
    }

    func hasPersonalSubscription(userId: String) -> Bool? {
        hasPersonalSubscriptionByUserId[userId]
    }

    func lastActiveTime(userId: String) -> Date? {
        lastActiveTime[userId]
    }

    func lastRequestToTurnOnCredentialProvider() -> Date? {
        lastRequestToTurnOnCredentialProviderDate
    }

    func lastSyncTime(userId: String) -> Date? {
        lastSyncTimeByUserId[userId]
    }

    func lastSyncMonotonicTime(userId: String) -> TimeInterval? {
        lastSyncMonotonicTimeByUserId[userId] ?? nil
    }

    func manuallyLockedAccount(userId: String) -> Bool {
        manuallyLockedAccounts[userId] ?? false
    }

    func masterPasswordHash(userId: String) -> String? {
        masterPasswordHashes[userId]
    }

    func notificationsLastRegistrationDate(userId: String) -> Date? {
        notificationsLastRegistrationDates[userId]
    }

    func organizationUserNotificationBannerDismissal(
        userId: String,
    ) -> OrganizationUserNotificationBannerDismissal? {
        organizationUserNotificationBannerDismissals[userId]
    }

    func overrideDebugFeatureFlag(name: String, value: Bool?) {
        overrideDebugFeatureFlagCalled = true
        featureFlags[name] = value
    }

    func passwordGenerationOptions(userId: String) -> PasswordGenerationOptions? {
        passwordGenerationOptions[userId]
    }

    func pendingAccountSetupOnboarding(userId: String) -> Bool? {
        pendingAccountSetupOnboarding[userId]
    }

    func pinProtectedUserKey(userId: String) -> String? {
        pinProtectedUserKey[userId]
    }

    func pinProtectedUserKeyEnvelope(userId: String) -> String? {
        pinProtectedUserKeyEnvelope[userId]
    }

    func planBadgeDismissed(userId: String) -> Bool {
        planBadgeDismissedByUserId[userId] ?? false
    }

    func premiumTrialEndAcknowledged(userId: String) -> Bool {
        premiumTrialEndAcknowledgedByUserId[userId] ?? false
    }

    func premiumTrialLastDayAlertShown(userId: String) -> Bool {
        premiumTrialLastDayAlertShownByUserId[userId] ?? false
    }

    func premiumTrialWelcomeShown(userId: String) -> Bool {
        premiumTrialWelcomeShownByUserId[userId] ?? false
    }

    func premiumUpgradeBannerDismissed(userId: String) -> Bool {
        premiumUpgradeBannerDismissedByUserId[userId] ?? false
    }

    func premiumUpgradePending(userId: String) -> Bool {
        premiumUpgradePendingByUserId[userId] ?? false
    }

    func previousPersonalPremium(userId: String) -> Bool? {
        previousPersonalPremiumByUserId[userId]
    }

    func subscriptionAttentionCardVisible(userId: String) -> Bool {
        subscriptionAttentionCardVisibleByUserId[userId] ?? false
    }

    func upgradedToPremiumActionCardVisible(userId: String) -> Bool {
        upgradedToPremiumCardVisibleByUserId[userId] ?? false
    }

    func accountCreationEnvironmentURLs(email: String) -> EnvironmentURLData? {
        accountCreationEnvironmentURLs[email]
    }

    func twoFactorToken(email: String) -> String? {
        twoFactorTokens[email]
    }

    func serverConfig(userId: String) -> ServerConfig? {
        serverConfig[userId]
    }

    func setAccessTokenExpirationDate(_ expirationDate: Date?, userId: String) {
        accessTokenExpirationDateByUserId[userId] = expirationDate
    }

    func setAccountCryptographicState(_ state: WrappedAccountCryptographicState?, userId: String) {
        guard let state else {
            accountCryptographicStates.removeValue(forKey: userId)
            return
        }
        accountCryptographicStates[userId] = state
    }

    func setAccountSetupAutofill(_ autofillSetup: AccountSetupProgress?, userId: String) {
        accountSetupAutofill[userId] = autofillSetup
    }

    func setAccountSetupImportLogins(_ importLoginsSetup: AccountSetupProgress?, userId: String) {
        accountSetupImportLogins[userId] = importLoginsSetup
    }

    func setAccountSetupVaultUnlock(_ vaultUnlockSetup: AccountSetupProgress?, userId: String) {
        accountSetupVaultUnlock[userId] = vaultUnlockSetup
    }

    func setAllowSyncOnRefresh(_ allowSyncOnRefresh: Bool?, userId: String) {
        allowSyncOnRefreshes[userId] = allowSyncOnRefresh
    }

    func setAllowUniversalClipboard(_ allowUniversalClipboard: Bool?, userId: String) {
        allowUniversalClipboardByUserId[userId] = allowUniversalClipboard
    }

    func setAppRehydrationState(_ state: BitwardenShared.AppRehydrationState?, userId: String) {
        guard state != nil else {
            appRehydrationState.removeValue(forKey: userId)
            return
        }
        appRehydrationState[userId] = state
    }

    func setAutofillActionCardDismissedDate(_ date: Date?) {
        autofillActionCardDismissedDateValue = date
    }

    func setAutofillActionCardOptedOut(_ optedOut: Bool) {
        autofillActionCardOptedOutValue = optedOut
    }

    func setClearClipboardValue(_ clearClipboardValue: ClearClipboardValue?, userId: String) {
        clearClipboardValues[userId] = clearClipboardValue
    }

    func setCollapsedVaultListSectionIds(_ ids: [String], userId: String) {
        collapsedVaultListSectionIdsByUserId[userId] = ids
    }

    func setConnectToWatch(_ connectToWatch: Bool, userId: String) {
        connectToWatchByUserId[userId] = connectToWatch
    }

    func setDefaultItemCollectionId(_ collectionId: String?, userId: String) {
        defaultItemCollectionIdByUserId[userId] = collectionId
    }

    func setDefaultItemOrganizationId(_ organizationId: String?, userId: String) {
        defaultItemOrganizationIdByUserId[userId] = organizationId
    }

    func setDefaultUriMatchType(_ uriMatchType: BitwardenShared.UriMatchType?, userId: String) {
        defaultUriMatchTypeByUserId[userId] = uriMatchType
    }

    func setDisableAutoTotpCopy(_ disableAutoTotpCopy: Bool?, userId: String) {
        disableAutoTotpCopyByUserId[userId] = disableAutoTotpCopy
    }

    func setEncryptedPin(_ encryptedPin: String?, userId: String) {
        encryptedPinByUserId[userId] = encryptedPin
    }

    func setEvents(_ events: [EventData], userId: String) {
        eventsByUserId[userId] = events
    }

    func setFillAssistCachedData(_ data: FillAssistCachedData?, userId: String) {
        fillAssistCachedDataByUserId[userId] = data
    }

    func setFillAssistEnabled(_ fillAssistEnabled: Bool?, userId: String) {
        fillAssistEnabledByUserId[userId] = fillAssistEnabled
    }

    func setFillAssistLastFetchTimestamp(_ timestamp: Date?, userId: String) {
        fillAssistLastFetchTimestampByUserId[userId] = timestamp
    }

    func setHasPerformedSyncAfterLogin(_ hasBeenPerformed: Bool?, userId: String) {
        guard let hasBeenPerformed else {
            hasPerformedSyncAfterLogin.removeValue(forKey: userId)
            return
        }
        hasPerformedSyncAfterLogin[userId] = hasBeenPerformed
    }

    func setHasPersonalSubscription(_ hasPersonalSubscription: Bool?, userId: String) {
        hasPersonalSubscriptionByUserId[userId] = hasPersonalSubscription
    }

    func setLastActiveTime(_ date: Date?, userId: String) {
        lastActiveTime[userId] = date
    }

    func setLastRequestToTurnOnCredentialProvider(_ date: Date?) {
        lastRequestToTurnOnCredentialProviderDate = date
    }

    func setLastSyncTime(_ date: Date?, userId: String) {
        lastSyncTimeByUserId[userId] = date
    }

    func setLastSyncMonotonicTime(_ monotonicTime: TimeInterval?, userId: String) {
        lastSyncMonotonicTimeByUserId[userId] = monotonicTime
    }

    func setManuallyLockedAccount(_ isLocked: Bool, userId: String) {
        manuallyLockedAccounts[userId] = isLocked
    }

    func setMasterPasswordHash(_ hash: String?, userId: String) {
        masterPasswordHashes[userId] = hash
    }

    func setNotificationsLastRegistrationDate(_ date: Date?, userId: String) {
        notificationsLastRegistrationDates[userId] = date
    }

    func setOrganizationUserNotificationBannerDismissal(
        _ dismissal: OrganizationUserNotificationBannerDismissal?,
        userId: String,
    ) {
        guard let dismissal else {
            organizationUserNotificationBannerDismissals.removeValue(forKey: userId)
            return
        }
        organizationUserNotificationBannerDismissals[userId] = dismissal
    }

    func setPasswordGenerationOptions(_ options: PasswordGenerationOptions?, userId: String) {
        guard let options else {
            passwordGenerationOptions.removeValue(forKey: userId)
            return
        }
        passwordGenerationOptions[userId] = options
    }

    func setPendingAccountSetupOnboarding(_ isPending: Bool?, userId: String) {
        guard let isPending else {
            pendingAccountSetupOnboarding.removeValue(forKey: userId)
            return
        }
        pendingAccountSetupOnboarding[userId] = isPending
    }

    func setPinProtectedUserKey(key: String?, userId: String) {
        pinProtectedUserKey[userId] = key
    }

    func setPinProtectedUserKeyEnvelope(key: String?, userId: String) {
        pinProtectedUserKeyEnvelope[userId] = key
    }

    func setPlanBadgeDismissed(_ dismissed: Bool, userId: String) {
        planBadgeDismissedByUserId[userId] = dismissed
    }

    func setPremiumTrialEndAcknowledged(_ acknowledged: Bool, userId: String) {
        premiumTrialEndAcknowledgedByUserId[userId] = acknowledged
    }

    func setPremiumTrialLastDayAlertShown(_ shown: Bool, userId: String) {
        premiumTrialLastDayAlertShownByUserId[userId] = shown
    }

    func setPremiumTrialWelcomeShown(_ shown: Bool, userId: String) {
        premiumTrialWelcomeShownByUserId[userId] = shown
    }

    func setPremiumUpgradeBannerDismissed(_ dismissed: Bool, userId: String) {
        premiumUpgradeBannerDismissedByUserId[userId] = dismissed
    }

    func setPremiumUpgradePending(_ pending: Bool, userId: String) {
        premiumUpgradePendingByUserId[userId] = pending
    }

    func setPreviousPersonalPremium(_ previousPersonalPremium: Bool?, userId: String) {
        previousPersonalPremiumByUserId[userId] = previousPersonalPremium
    }

    func setSubscriptionAttentionCardVisible(_ visible: Bool, userId: String) {
        subscriptionAttentionCardVisibleByUserId[userId] = visible
    }

    func setUpgradedToPremiumActionCardVisible(_ visible: Bool, userId: String) {
        upgradedToPremiumCardVisibleByUserId[userId] = visible
    }

    func setAccountCreationEnvironmentURLs(environmentURLData: EnvironmentURLData, email: String) {
        accountCreationEnvironmentURLs[email] = environmentURLData
    }

    func setServerConfig(_ config: ServerConfig?, userId: String) {
        serverConfig[userId] = config
    }

    func setShouldTrustDevice(shouldTrustDevice: Bool?, userId: String) {
        self.shouldTrustDevice[userId] = shouldTrustDevice
    }

    func setSiriAndShortcutsAccess(_ siriAndShortcutsAccess: Bool, userId: String) {
        self.siriAndShortcutsAccess[userId] = siriAndShortcutsAccess
    }

    func setSyncToAuthenticator(_ syncToAuthenticator: Bool, userId: String) {
        syncToAuthenticatorByUserId[userId] = syncToAuthenticator
    }

    func setTimeoutAction(key: SessionTimeoutAction, userId: String) {
        timeoutAction[userId] = key.rawValue
    }

    func setTwoFactorToken(_ token: String?, email: String) {
        twoFactorTokens[email] = token
    }

    func setUnsuccessfulUnlockAttempts(_ attempts: Int, userId: String) {
        unsuccessfulUnlockAttempts[userId] = attempts
    }

    func setUserKeyId(_ keyId: String?, userId: String) {
        guard let keyId else {
            userKeyIdByUserId.removeValue(forKey: userId)
            return
        }
        userKeyIdByUserId[userId] = keyId
    }

    func setUsernameGenerationOptions(_ options: UsernameGenerationOptions?, userId: String) {
        guard let options else {
            usernameGenerationOptions.removeValue(forKey: userId)
            return
        }
        usernameGenerationOptions[userId] = options
    }

    func setUsesKeyConnector(_ usesKeyConnector: Bool, userId: String) {
        self.usesKeyConnector[userId] = usesKeyConnector
    }

    func setV2EncryptedMigrationsGracePeriodStart(_ date: V2EncryptedMigrationsGracePeriodStart?, userId: String) {
        v2EncryptedMigrationsGracePeriodStarts[userId] = date
    }

    func setV2UpgradeToken(_ token: V2UpgradeToken?, userId: String) {
        v2UpgradeTokenByUserId[userId] = token
    }

    func setVaultTimeout(minutes: Int, userId: String) {
        vaultTimeout[userId] = minutes
    }

    func shouldTrustDevice(userId: String) -> Bool? {
        shouldTrustDevice[userId] ?? false
    }

    func siriAndShortcutsAccess(userId: String) -> Bool {
        siriAndShortcutsAccess[userId] ?? false
    }

    func syncToAuthenticator(userId: String) -> Bool {
        syncToAuthenticatorByUserId[userId] ?? false
    }

    func timeoutAction(userId: String) -> Int? {
        timeoutAction[userId]
    }

    func unsuccessfulUnlockAttempts(userId: String) -> Int {
        unsuccessfulUnlockAttempts[userId] ?? 0
    }

    func userKeyId(userId: String) -> String? {
        userKeyIdByUserId[userId]
    }

    func usernameGenerationOptions(userId: String) -> UsernameGenerationOptions? {
        usernameGenerationOptions[userId]
    }

    func usesKeyConnector(userId: String) -> Bool {
        usesKeyConnector[userId] ?? false
    }

    func v2EncryptedMigrationsGracePeriodStart(userId: String) -> V2EncryptedMigrationsGracePeriodStart? {
        v2EncryptedMigrationsGracePeriodStarts[userId]
    }

    func v2UpgradeToken(userId: String) -> V2UpgradeToken? {
        v2UpgradeTokenByUserId[userId]
    }

    func vaultTimeout(userId: String) -> Int? {
        vaultTimeout[userId]
    }

    func activeAccountIdPublisher() -> AnyPublisher<String?, Never> {
        activeIdSubject.eraseToAnyPublisher()
    }
}

// MARK: Biometrics

extension MockAppSettingsStore {
    func isBiometricAuthenticationEnabled(userId: String) -> Bool {
        (biometricAuthenticationEnabled[userId] ?? false) ?? false
    }

    func setBiometricAuthenticationEnabled(_ isEnabled: Bool?, for userId: String) {
        guard isEnabled != nil else {
            biometricAuthenticationEnabled.removeValue(forKey: userId)
            return
        }
        biometricAuthenticationEnabled[userId] = isEnabled
    }
}
