import BitwardenKit
import BitwardenKitMocks
import struct BitwardenSdk.EnrollPinResponse
import struct BitwardenSdk.ServerCommunicationConfig
import struct BitwardenSdk.V2UpgradeToken
import enum BitwardenSdk.WrappedAccountCryptographicState
import Combine
import Foundation

@testable import BitwardenShared
@testable import BitwardenSharedMocks

class MockStateService: StateService, ActiveAccountStateProvider, AutofillStateService, ServerCommunicationConfigStateService { // swiftlint:disable:this type_body_length line_length
    var accessTokenExpirationDateByUserId = [String: Date]()
    var accountCryptographicStates = [String: WrappedAccountCryptographicState]()
    var accountSetupAutofill = [String: AccountSetupProgress]()
    var accountSetupAutofillError: Error?
    var accountSetupImportLogins = [String: AccountSetupProgress]()
    var accountSetupImportLoginsError: Error?
    var accountSetupVaultUnlock = [String: AccountSetupProgress]()
    var accountTokens: Account.AccountTokens?
    var accountVolatileData: [String: AccountVolatileData] = [:]
    var accountsAdded = [Account]()
    var accountsLoggedOut = [String]()
    var activeAccount: Account?
    var accounts: [Account]?
    var addFillAssistDebugRuleCalled = false
    var addFillAssistDebugRuleDomain: String?
    var addFillAssistDebugRulePasswordId: String?
    var addFillAssistDebugRuleResult: Result<Void, Error> = .success(())
    var addFillAssistDebugRuleUsernameId: String?
    var addSitePromptShown = false
    var allowSyncOnRefresh = [String: Bool]()
    var allowUniversalClipboard = [String: Bool]()
    var appLanguage: LanguageOption = .default
    var appRehydrationState = [String: AppRehydrationState]()
    var appTheme: AppTheme?
    var archiveOnboardingShown = false
    var autofillActionCardDismissedSubject = CurrentValueSubject<Date?, Never>(nil)

    var autofillActionCardOptedOut: Bool {
        get { autofillActionCardOptedOutSubject.value }
        set { autofillActionCardOptedOutSubject.send(newValue) }
    }

    var autofillActionCardOptedOutSubject = CurrentValueSubject<Bool, Never>(false)
    var biometricsEnabled = [String: Bool]()
    var capturedUserId: String?
    var clearClipboardValues = [String: ClearClipboardValue]()
    var clearClipboardResult: Result<Void, Error> = .success(())
    var clearFillAssistCacheCalled = false
    var clearFillAssistCacheResult: Result<Void, Error> = .success(())
    // swiftlint:disable:next identifier_name
    var clearMasterPasswordUnlockForActiveAccountCalled = false
    // swiftlint:disable:next identifier_name
    var clearMasterPasswordUnlockForActiveAccountResult: Result<Void, Error> = .success(())
    var collapsedVaultListSectionIds = [String: [String]]()
    var connectToWatchByUserId = [String: Bool]()
    var connectToWatchResult: Result<Void, Error> = .success(())
    var connectToWatchSubject = CurrentValueSubject<(String?, Bool), Never>((nil, false))
    var timeProvider = MockTimeProvider(.currentTime)
    var defaultUriMatchTypeByUserId = [String: UriMatchType]()
    var didAccountSwitchInExtensionResult: Result<Bool, Error> = .success(false)
    var disableAutoTotpCopyByUserId = [String: Bool]()
    var doesAccountHavePremiumBeyondTrialByUserId = [String: Bool]() // swiftlint:disable:this identifier_name
    var doesAccountHavePremiumByUserId = [String: Bool]()
    var doesAccountHavePremiumPersonallyByUserId = [String: Bool]()
    var doesActiveAccountHavePremiumCalled = false
    var fillAssistEnabledByUserId = [String: Bool]()
    var getFillAssistEnabledError: Error?
    var setFillAssistEnabledError: Error?
    var doesActiveAccountHavePremiumBeyondTrialResult: Bool = true // swiftlint:disable:this identifier_name
    var doesActiveAccountHavePremiumResult: Bool = true
    var doesActiveAccountHavePremiumPersonallyCalled = false // swiftlint:disable:this identifier_name
    var doesActiveAccountHavePremiumPersonallyResult: Bool = true // swiftlint:disable:this identifier_name
    var encryptedPinByUserId = [String: String]()
    var eventsResult: Result<Void, Error> = .success(())
    var events = [String: [EventData]]()
    var flightRecorderData: FlightRecorderData?
    var forcePasswordResetReason = [String: ForcePasswordResetReason]()
    var getHasPerformedSyncAfterLoginError: Error?
    var getPendingAccountSetupOnboardingError: Error?
    var hasPerformedSyncAfterLogin = [String: Bool]()
    var introCarouselShown = false
    var isAuthenticated = [String: Bool]()
    var isAuthenticatedError: Error?
    var isInitialSyncRequiredByUserId = [String: Bool]()
    var learnGeneratorActionCardStatus: AccountSetupProgress?
    var learnNewLoginActionCardStatus: AccountSetupProgress?
    var loginRequest: LoginRequestNotification?
    var logoutAccountUserInitiated = false
    var getAccountCryptographicStateError: Error?
    // swiftlint:disable:next identifier_name
    var getAccountHasBeenUnlockedInteractivelyResult: Result<Bool, Error> = .success(false)
    var getActiveAccountIdError: Error?
    var getBiometricAuthenticationEnabledResult: Result<Void, Error> = .success(())
    var lastRequestToTurnOnCredentialProvider: Date?
    var lastSyncMonotonicTimeByUserId = [String: TimeInterval?]()
    var lastSyncTimeByUserId = [String: Date]()
    var lastSyncTimeSubject = CurrentValueSubject<Date?, Never>(nil)
    var lastUserShouldConnectToWatch = false
    var manuallyLockedAccounts = [String: Bool]()
    // swiftlint:disable:next identifier_name
    var markAccountSetupOnboardingPendingForActiveAccountCalled = false
    // swiftlint:disable:next identifier_name
    var markAccountSetupOnboardingPendingForActiveAccountResult: Result<Void, Error> = .success(())
    var masterPasswordHashes = [String: String]()
    var masterPasswordUnlockByUserId = [String: MasterPasswordUnlockResponseModel]()
    var notificationsLastRegistrationDates = [String: Date]()
    var notificationsLastRegistrationError: Error?
    // swiftlint:disable:next identifier_name
    var organizationUserNotificationBannerDismissals = [String: OrganizationUserNotificationBannerDismissal]()
    var passwordGenerationOptions = [String: PasswordGenerationOptions]()
    var pendingAccountSetupOnboarding = [String: Bool]()
    var pendingAppIntentActions: [PendingAppIntentAction]?
    var pendingAppIntentActionsSubject = CurrentValueSubject<[PendingAppIntentAction]?, Never>(nil)
    var pinProtectedUserKeyError: Error?
    var pinProtectedUserKeyValue = [String: String]()
    var pinProtectedUserKeyEnvelopeError: Error?
    var pinProtectedUserKeyEnvelopeValue = [String: String]()
    var pinUnlockRequiresPasswordAfterRestartValue = false // swiftlint:disable:this identifier_name
    var accountCreationEnvironmentURLs = [String: EnvironmentURLData]()
    var preAuthServerConfig: ServerConfig?
    var rememberedOrgIdentifier: String?
    // swiftlint:disable:next identifier_name
    var resetPremiumTrialNoticesForActiveAccountCalled = false
    // swiftlint:disable:next identifier_name
    var resetPremiumTrialNoticesForActiveAccountResult: Result<Void, Error> = .success(())
    var reviewPromptData: ReviewPromptData?
    var setHasPerformedSyncAfterLoginError: Error?
    var setManuallyLockedAccountError: Error?
    var setPendingAccountSetupOnboardingError: Error?
    var showWebIcons = true
    var showWebIconsSubject = CurrentValueSubject<Bool, Never>(true)
    var siriAndShortcutsAccess = [String: Bool]()
    var timeoutAction = [String: SessionTimeoutAction]()
    var serverCommunicationConfigs = [String: BitwardenSdk.ServerCommunicationConfig]()
    var getServerCommunicationConfigError: Error?
    var setServerCommunicationConfigError: Error?
    var serverConfig = [String: ServerConfig]()
    var setAccountHasBeenUnlockedInteractivelyHasBeenCalled = false // swiftlint:disable:this identifier_name
    // swiftlint:disable:next identifier_name
    var setAccountHasBeenUnlockedInteractivelyResult: Result<Void, Error> = .success(())
    var setAccountKdfByUserId = [String: KdfConfig]()
    var setAccountSetupAutofillCalled = false
    var setAppRehydrationStateError: Error?
    var setBiometricAuthenticationEnabledResult: Result<Void, Error> = .success(())
    var settingsBadgeSubject = CurrentValueSubject<SettingsBadgeState, Never>(.fixture())
    var shouldTrustDevice = [String: Bool?]()
    var syncToAuthenticatorByUserId = [String: Bool]()
    var syncToAuthenticatorResult: Result<Void, Error> = .success(())
    var syncToAuthenticatorSubject = CurrentValueSubject<(String?, Bool), Never>((nil, false))
    var twoFactorTokens = [String: String]()
    var updateProfileIsPremiumTrialEnabled: Bool?
    var updateProfileResponse: ProfileResponseModel?
    var updateProfileUserId: String?
    var userHasMasterPassword = [String: Bool]()
    var userHasMasterPasswordError: Error?
    var userIds = [String]()
    var usernameGenerationOptions = [String: UsernameGenerationOptions]()
    var usesKeyConnector = [String: Bool]()
    var v2UpgradeTokens = [String: V2UpgradeToken]()

    lazy var activeIdSubject = CurrentValueSubject<String?, Never>(self.activeAccount?.profile.userId)
    lazy var appThemeSubject = CurrentValueSubject<AppTheme, Never>(self.appTheme ?? .default)

    func addAccount(_ account: Account) async {
        accountsAdded.append(account)
        activeAccount = account
    }

    func addFillAssistDebugRule(
        domain: String,
        usernameFieldId: String,
        passwordFieldId: String,
    ) async throws {
        addFillAssistDebugRuleCalled = true
        addFillAssistDebugRuleDomain = domain
        addFillAssistDebugRuleUsernameId = usernameFieldId
        addFillAssistDebugRulePasswordId = passwordFieldId
        try addFillAssistDebugRuleResult.get()
    }

    func clearAutofillActionCardDismissal() async {
        autofillActionCardDismissedSubject.send(nil)
    }

    func clearAutofillActionCardOptOut() async {
        autofillActionCardOptedOut = false
    }

    func clearFillAssistCache() async throws {
        clearFillAssistCacheCalled = true
        try clearFillAssistCacheResult.get()
    }

    func clearMasterPasswordUnlockForActiveAccount() async throws {
        clearMasterPasswordUnlockForActiveAccountCalled = true
        try clearMasterPasswordUnlockForActiveAccountResult.get()
    }

    func clearPins(userId: String?) async throws {
        let userId = try unwrapUserId(userId)
        accountVolatileData.removeValue(forKey: userId)
        pinProtectedUserKeyValue[userId] = nil
        encryptedPinByUserId[userId] = nil
        pinProtectedUserKeyEnvelopeValue[userId] = nil
    }

    func updateProfile(from response: ProfileResponseModel, isPremiumTrialEnabled: Bool, userId: String) async {
        updateProfileIsPremiumTrialEnabled = isPremiumTrialEnabled
        updateProfileResponse = response
        updateProfileUserId = userId
    }

    func deleteAccount() async throws {
        accounts?.removeAll(where: { account in
            account == activeAccount
        })
    }

    func getAccessTokenExpirationDate(userId: String) async -> Date? {
        accessTokenExpirationDateByUserId[userId]
    }

    func didAccountSwitchInExtension() async throws -> Bool {
        try didAccountSwitchInExtensionResult.get()
    }

    func doesAccountHavePremium(userId: String?) async -> Bool {
        guard let userId else {
            doesActiveAccountHavePremiumCalled = true
            return doesActiveAccountHavePremiumResult
        }
        return doesAccountHavePremiumByUserId[userId] ?? doesActiveAccountHavePremiumResult
    }

    func doesAccountHavePremiumBeyondTrial(userId: String?) async -> Bool {
        guard let userId else { return doesActiveAccountHavePremiumBeyondTrialResult }
        return doesAccountHavePremiumBeyondTrialByUserId[userId] ?? doesActiveAccountHavePremiumBeyondTrialResult
    }

    func doesAccountHavePremiumPersonally(userId: String?) async -> Bool {
        guard let userId else {
            doesActiveAccountHavePremiumPersonallyCalled = true
            return doesActiveAccountHavePremiumPersonallyResult
        }
        return doesAccountHavePremiumPersonallyByUserId[userId] ?? doesActiveAccountHavePremiumPersonallyResult
    }

    func getAccountCryptographicState(userId: String?) async throws -> WrappedAccountCryptographicState {
        if let error = getAccountCryptographicStateError {
            throw error
        }
        let id = try await getAccountIdOrActiveId(userId: userId)
        guard let cryptographicState = accountCryptographicStates[id]
        else {
            throw StateServiceError.noActiveAccount
        }
        return cryptographicState
    }

    func getAccountHasBeenUnlockedInteractively(userId: String?) async throws -> Bool {
        try getAccountHasBeenUnlockedInteractivelyResult.get()
    }

    func getAccount(userId: String?) async throws -> BitwardenShared.Account {
        let id = try await getAccountIdOrActiveId(userId: userId)
        if let activeAccount,
           activeAccount.profile.userId == id {
            return activeAccount
        }
        guard let knownAccounts = accounts,
              let match = knownAccounts.first(where: { $0.profile.userId == id }) else {
            throw StateServiceError.noAccounts
        }
        return match
    }

    func getAccounts() async throws -> [Account] {
        guard let accounts else {
            throw StateServiceError.noAccounts
        }
        return accounts
    }

    func getAccountSetupAutofill(userId: String) async -> AccountSetupProgress? {
        accountSetupAutofill[userId]
    }

    func getAccountSetupImportLogins(userId: String) async -> AccountSetupProgress? {
        accountSetupImportLogins[userId]
    }

    func getAccountSetupVaultUnlock(userId: String) async -> AccountSetupProgress? {
        accountSetupVaultUnlock[userId]
    }

    func getAccountIdOrActiveId(userId: String?) async throws -> String {
        if let userId {
            return userId
        }
        return try await getActiveAccountId()
    }

    func getActiveAccountId() async throws -> String {
        if let getActiveAccountIdError { throw getActiveAccountIdError }
        guard let activeAccount else { throw StateServiceError.noActiveAccount }
        return activeAccount.profile.userId
    }

    func getAddSitePromptShown() async -> Bool {
        addSitePromptShown
    }

    func getAllowSyncOnRefresh(userId: String?) async throws -> Bool {
        let userId = try unwrapUserId(userId)
        return allowSyncOnRefresh[userId] ?? false
    }

    func getAllowUniversalClipboard(userId: String?) async throws -> Bool {
        let userId = try unwrapUserId(userId)
        return allowUniversalClipboard[userId] ?? false
    }

    func getAppRehydrationState(userId: String?) async throws -> BitwardenShared.AppRehydrationState? {
        let userId = try unwrapUserId(userId)
        return appRehydrationState[userId]
    }

    func getAppTheme() async -> AppTheme {
        appTheme ?? .default
    }

    func getArchiveOnboardingShown() async -> Bool {
        archiveOnboardingShown
    }

    func getClearClipboardValue(userId: String?) async throws -> ClearClipboardValue {
        try clearClipboardResult.get()
        let userId = try unwrapUserId(userId)
        return clearClipboardValues[userId] ?? .never
    }

    func getCollapsedVaultListSectionIds(userId: String?) async throws -> [String] {
        let userId = try unwrapUserId(userId)
        return collapsedVaultListSectionIds[userId] ?? []
    }

    func getConnectToWatch(userId: String?) async throws -> Bool {
        try connectToWatchResult.get()
        let userId = try unwrapUserId(userId)
        return connectToWatchByUserId[userId] ?? false
    }

    func getDefaultUriMatchType(userId: String?) async -> UriMatchType {
        guard let userId = try? unwrapUserId(userId) else {
            return .domain
        }
        return defaultUriMatchTypeByUserId[userId] ?? .domain
    }

    func getDisableAutoTotpCopy(userId: String?) async throws -> Bool {
        let userId = try unwrapUserId(userId)
        return disableAutoTotpCopyByUserId[userId] ?? false
    }

    func getEncryptedPin(userId: String?) async throws -> String? {
        let userId = try unwrapUserId(userId)
        return encryptedPinByUserId[userId] ?? nil
    }

    func getEvents(userId: String?) async throws -> [EventData] {
        try eventsResult.get()
        let userId = try unwrapUserId(userId)
        return events[userId] ?? []
    }

    func getFillAssistEnabled(userId: String?) async throws -> Bool {
        if let getFillAssistEnabledError {
            throw getFillAssistEnabledError
        }
        let userId = try unwrapUserId(userId)
        return fillAssistEnabledByUserId[userId] ?? false
    }

    func getFlightRecorderData() async -> FlightRecorderData? {
        flightRecorderData
    }

    func getHasPerformedSyncAfterLogin(userId: String?) async throws -> Bool {
        if let getHasPerformedSyncAfterLoginError {
            throw getHasPerformedSyncAfterLoginError
        }
        let userId = try unwrapUserId(userId)
        return hasPerformedSyncAfterLogin[userId] ?? false
    }

    func getIntroCarouselShown() async -> Bool {
        introCarouselShown
    }

    func getLearnNewLoginActionCardStatus() async -> AccountSetupProgress? {
        learnNewLoginActionCardStatus
    }

    func getLastRequestToTurnOnCredentialProvider() async -> Date? {
        lastRequestToTurnOnCredentialProvider
    }

    func getLastSyncTime(userId: String?) async throws -> Date? {
        let userId = try unwrapUserId(userId)
        return lastSyncTimeByUserId[userId]
    }

    func getLastSyncMonotonicTime(userId: String?) async throws -> TimeInterval? {
        let userId = try unwrapUserId(userId)
        return lastSyncMonotonicTimeByUserId[userId] ?? nil
    }

    func getLearnGeneratorActionCardStatus() async -> AccountSetupProgress? {
        learnGeneratorActionCardStatus
    }

    func getLoginRequest() async -> LoginRequestNotification? {
        loginRequest
    }

    func getManuallyLockedAccount(userId: String?) async throws -> Bool {
        let userId = try unwrapUserId(userId)
        return manuallyLockedAccounts[userId] ?? false
    }

    func getMasterPasswordHash(userId: String?) async throws -> String? {
        let userId = try unwrapUserId(userId)
        return masterPasswordHashes[userId]
    }

    func getNotificationsLastRegistrationDate(userId: String?) async throws -> Date? {
        if let notificationsLastRegistrationError {
            throw notificationsLastRegistrationError
        }
        let userId = try unwrapUserId(userId)
        return notificationsLastRegistrationDates[userId]
    }

    func getOrganizationUserNotificationBannerDismissal(
        userId: String?,
    ) async throws -> OrganizationUserNotificationBannerDismissal? {
        let userId = try unwrapUserId(userId)
        return organizationUserNotificationBannerDismissals[userId]
    }

    func getPasswordGenerationOptions(userId: String?) async throws -> PasswordGenerationOptions? {
        let userId = try unwrapUserId(userId)
        return passwordGenerationOptions[userId]
    }

    func getPendingAccountSetupOnboarding(userId: String?) async throws -> Bool? {
        if let getPendingAccountSetupOnboardingError {
            throw getPendingAccountSetupOnboardingError
        }
        let userId = try unwrapUserId(userId)
        return pendingAccountSetupOnboarding[userId]
    }

    func getPendingAppIntentActions() async -> [PendingAppIntentAction]? {
        pendingAppIntentActions
    }

    func getAccountCreationEnvironmentURLs(email: String) async -> EnvironmentURLData? {
        accountCreationEnvironmentURLs[email]
    }

    func getPreAuthServerConfig() async -> ServerConfig? {
        preAuthServerConfig
    }

    func getReviewPromptData() async -> BitwardenShared.ReviewPromptData? {
        reviewPromptData
    }

    func getServerCommunicationConfig(hostname: String) async throws -> BitwardenSdk.ServerCommunicationConfig? {
        if let getServerCommunicationConfigError { throw getServerCommunicationConfigError }
        return serverCommunicationConfigs[hostname]
    }

    func getServerConfig(userId: String?) async throws -> ServerConfig? {
        let userId = try unwrapUserId(userId)
        return serverConfig[userId]
    }

    func getShouldTrustDevice(userId: String) async -> Bool? {
        shouldTrustDevice[userId] ?? false
    }

    func getShowWebIcons() async -> Bool {
        showWebIcons
    }

    func getSiriAndShortcutsAccess(userId: String?) async throws -> Bool {
        let userId = try unwrapUserId(userId)
        return siriAndShortcutsAccess[userId] ?? false
    }

    func getSyncToAuthenticator(userId: String?) async throws -> Bool {
        try syncToAuthenticatorResult.get()
        let userId = try unwrapUserId(userId)
        return syncToAuthenticatorByUserId[userId] ?? false
    }

    func getTimeoutAction(userId: String?) async throws -> SessionTimeoutAction {
        let userId = try unwrapUserId(userId)
        return timeoutAction[userId] ?? .lock
    }

    func getTwoFactorToken(email: String) async -> String? {
        twoFactorTokens[email]
    }

    func getUserHasMasterPassword(userId: String?) async throws -> Bool {
        if let userHasMasterPasswordError { throw userHasMasterPasswordError }
        let userId = try unwrapUserId(userId)
        return userHasMasterPassword[userId] ?? true
    }

    func getUserIds(email: String) async -> [String] {
        userIds
    }

    func getUsernameGenerationOptions(userId: String?) async throws -> UsernameGenerationOptions? {
        let userId = try unwrapUserId(userId)
        return usernameGenerationOptions[userId]
    }

    func getUsesKeyConnector(userId: String?) async throws -> Bool {
        let userId = try unwrapUserId(userId)
        return usesKeyConnector[userId] ?? false
    }

    func getV2UpgradeToken(userId: String) async -> V2UpgradeToken? {
        v2UpgradeTokens[userId]
    }

    func isAuthenticated(userId: String?) async throws -> Bool {
        let userId = try unwrapUserId(userId)
        if let isAuthenticatedError { throw isAuthenticatedError }
        return isAuthenticated[userId] ?? false
    }

    func isInitialSyncRequired(userId: String?) async -> Bool {
        guard let userId = try? unwrapUserId(userId) else { return false }
        return isInitialSyncRequiredByUserId[userId] ?? false
    }

    func logoutAccount(userId: String?, userInitiated: Bool) async throws {
        let userId = try unwrapUserId(userId)
        accountsLoggedOut.append(userId)
        logoutAccountUserInitiated = userInitiated
    }

    func markAccountSetupOnboardingPendingForActiveAccount() async throws {
        markAccountSetupOnboardingPendingForActiveAccountCalled = true
        try markAccountSetupOnboardingPendingForActiveAccountResult.get()
    }

    func pinProtectedUserKey(userId: String?) async throws -> String? {
        if let pinProtectedUserKeyError { throw pinProtectedUserKeyError }
        let userId = try unwrapUserId(userId)
        return pinProtectedUserKeyValue[userId] ?? nil
    }

    func pinProtectedUserKeyEnvelope(userId: String?) async throws -> String? {
        if let pinProtectedUserKeyEnvelopeError { throw pinProtectedUserKeyEnvelopeError }
        let userId = try unwrapUserId(userId)
        return pinProtectedUserKeyEnvelopeValue[userId] ?? nil
    }

    func pinUnlockRequiresPasswordAfterRestart() async throws -> Bool {
        pinUnlockRequiresPasswordAfterRestartValue
    }

    func resetPremiumTrialNoticesForActiveAccount() async throws {
        resetPremiumTrialNoticesForActiveAccountCalled = true
        try resetPremiumTrialNoticesForActiveAccountResult.get()
    }

    func setAccessTokenExpirationDate(_ expirationDate: Date?, userId: String) async {
        accessTokenExpirationDateByUserId[userId] = expirationDate
    }

    func setAccountCryptographicState(
        _ cryptographicState: WrappedAccountCryptographicState,
        userId: String?,
    ) async throws {
        let userId = try unwrapUserId(userId)
        accountCryptographicStates[userId] = cryptographicState
    }

    func setAccountHasBeenUnlockedInteractively(userId: String?, value: Bool) async throws {
        setAccountHasBeenUnlockedInteractivelyHasBeenCalled = true
        try setAccountHasBeenUnlockedInteractivelyResult.get()
    }

    func setAccountKdf(_ kdfConfig: KdfConfig, userId: String) async throws {
        setAccountKdfByUserId[userId] = kdfConfig
    }

    func setAccountMasterPasswordUnlock(
        _ masterPasswordUnlock: MasterPasswordUnlockResponseModel,
        userId: String,
    ) async {
        masterPasswordUnlockByUserId[userId] = masterPasswordUnlock
    }

    func setAccountSetupAutofill(_ autofillSetup: AccountSetupProgress?, userId: String?) async throws {
        setAccountSetupAutofillCalled = true
        let userId = try unwrapUserId(userId)
        if let accountSetupAutofillError {
            throw accountSetupAutofillError
        }
        accountSetupAutofill[userId] = autofillSetup
    }

    func setAccountSetupImportLogins(_ importLoginsSetup: AccountSetupProgress?, userId: String?) async throws {
        let userId = try unwrapUserId(userId)
        if let accountSetupImportLoginsError {
            throw accountSetupImportLoginsError
        }
        accountSetupImportLogins[userId] = importLoginsSetup
    }

    func setAccountSetupVaultUnlock(_ vaultUnlockSetup: AccountSetupProgress?, userId: String?) async throws {
        let userId = try unwrapUserId(userId)
        accountSetupVaultUnlock[userId] = vaultUnlockSetup
    }

    func setActiveAccount(userId: String) async throws {
        guard let accounts,
              let match = accounts.first(where: { account in
                  account.profile.userId == userId
              }) else {
            throw StateServiceError.noAccounts
        }
        activeAccount = match
    }

    func setAddSitePromptShown(_ shown: Bool) async {
        addSitePromptShown = shown
    }

    func setAllowSyncOnRefresh(_ allowSyncOnRefresh: Bool, userId: String?) async throws {
        let userId = try unwrapUserId(userId)
        self.allowSyncOnRefresh[userId] = allowSyncOnRefresh
    }

    func setAllowUniversalClipboard(_ allowUniversalClipboard: Bool, userId: String?) async throws {
        let userId = try unwrapUserId(userId)
        self.allowUniversalClipboard[userId] = allowUniversalClipboard
    }

    func setAppRehydrationState(
        _ rehydrationState: BitwardenShared.AppRehydrationState?,
        userId: String?,
    ) async throws {
        if let setAppRehydrationStateError {
            throw setAppRehydrationStateError
        }

        let userId = try unwrapUserId(userId)
        guard let rehydrationState else {
            appRehydrationState.removeValue(forKey: userId)
            return
        }
        appRehydrationState[userId] = rehydrationState
    }

    func setAppTheme(_ appTheme: AppTheme) async {
        self.appTheme = appTheme
    }

    func setArchiveOnboardingShown(_ shown: Bool) async {
        archiveOnboardingShown = shown
    }

    func setClearClipboardValue(_ clearClipboardValue: ClearClipboardValue?, userId: String?) async throws {
        try clearClipboardResult.get()
        let userId = try unwrapUserId(userId)
        clearClipboardValues[userId] = clearClipboardValue
    }

    @MainActor
    func setCollapsedVaultListSectionIds(_ ids: [String], userId: String?) async throws {
        // `@MainActor` isolates the write below: callers await this from processor code that isn't
        // itself actor-isolated, so without this the mutation runs on a background thread and races
        // with tests polling `collapsedVaultListSectionIds` from the main thread via `waitFor`.
        let userId = try unwrapUserId(userId)
        collapsedVaultListSectionIds[userId] = ids
    }

    func setConnectToWatch(_ connectToWatch: Bool, userId: String?) async throws {
        try connectToWatchResult.get()
        let userId = try unwrapUserId(userId)
        connectToWatchByUserId[userId] = connectToWatch
    }

    func setDefaultUriMatchType(_ defaultUriMatchType: UriMatchType?, userId: String?) async throws {
        let userId = try unwrapUserId(userId)
        defaultUriMatchTypeByUserId[userId] = defaultUriMatchType
    }

    func setDisableAutoTotpCopy(_ disableAutoTotpCopy: Bool, userId: String?) async throws {
        let userId = try unwrapUserId(userId)
        disableAutoTotpCopyByUserId[userId] = disableAutoTotpCopy
    }

    func setEncryptedPin(_ pin: String) async throws {
        let userId = try unwrapUserId(nil)
        accountVolatileData[userId, default: AccountVolatileData()].pinProtectedUserKey = pin
    }

    func setEvents(_ events: [EventData], userId: String?) async throws {
        let userId = try unwrapUserId(userId)
        self.events[userId] = events
    }

    @MainActor
    func setFillAssistEnabled(_ fillAssistEnabled: Bool, userId: String?) async throws {
        // `@MainActor` isolates the write below for the same reason as `setCollapsedVaultListSectionIds`
        // above: it keeps this mutation serialized with tests polling `fillAssistEnabledByUserId` from
        // the main thread via `waitFor`, rather than racing with it from a background thread.
        if let setFillAssistEnabledError {
            throw setFillAssistEnabledError
        }
        let userId = try unwrapUserId(userId)
        fillAssistEnabledByUserId[userId] = fillAssistEnabled
    }

    func setFlightRecorderData(_ data: FlightRecorderData?) async {
        flightRecorderData = data
    }

    func setForcePasswordResetReason(_ reason: ForcePasswordResetReason?, userId: String?) async throws {
        let userId = try unwrapUserId(userId)
        forcePasswordResetReason[userId] = reason
    }

    func setHasPerformedSyncAfterLogin(_ hasBeenPerformed: Bool, userId: String?) async throws {
        if let setHasPerformedSyncAfterLoginError {
            throw setHasPerformedSyncAfterLoginError
        }
        let userId = try unwrapUserId(userId)
        hasPerformedSyncAfterLogin[userId] = hasBeenPerformed
    }

    func setIntroCarouselShown(_ shown: Bool) async {
        introCarouselShown = shown
    }

    func setIsAuthenticated() {
        let account = Account.fixture()
        activeAccount = account
        isAuthenticated[account.profile.userId] = true
    }

    func setLearnNewLoginActionCardStatus(_ status: AccountSetupProgress) async {
        learnNewLoginActionCardStatus = status
    }

    func autofillActionCardDismissedDatePublisher() async -> AnyPublisher<Date?, Never> {
        autofillActionCardDismissedSubject.eraseToAnyPublisher()
    }

    func autofillActionCardOptedOutPublisher() async -> AnyPublisher<Bool, Never> {
        autofillActionCardOptedOutSubject.eraseToAnyPublisher()
    }

    func setAutofillActionCardDismissedDate(_ date: Date?) async {
        autofillActionCardDismissedSubject.send(date)
    }

    func setAutofillActionCardOptedOut(_ optedOut: Bool) async {
        autofillActionCardOptedOut = optedOut
    }

    func setLastRequestToTurnOnCredentialProvider(_ date: Date?) async {
        lastRequestToTurnOnCredentialProvider = date
    }

    func setLastSyncMonotonicTime(_ monotonicTime: TimeInterval?, userId: String?) async throws {
        let userId = try unwrapUserId(userId)
        lastSyncMonotonicTimeByUserId[userId] = monotonicTime
    }

    func setLastSyncTime(_ date: Date?, userId: String?) async throws {
        let userId = try unwrapUserId(userId)
        lastSyncTimeByUserId[userId] = date
    }

    func getLastUserShouldConnectToWatch() async -> Bool {
        lastUserShouldConnectToWatch
    }

    func setLearnGeneratorActionCardStatus(_ status: AccountSetupProgress) async {
        learnGeneratorActionCardStatus = status
    }

    func setLoginRequest(_ loginRequest: LoginRequestNotification?) async {
        self.loginRequest = loginRequest
    }

    func setManuallyLockedAccount(_ isLocked: Bool, userId: String?) async throws {
        if let setManuallyLockedAccountError {
            throw setManuallyLockedAccountError
        }

        let userId = try unwrapUserId(userId)
        manuallyLockedAccounts[userId] = isLocked
    }

    func setMasterPasswordHash(_ hash: String?, userId: String?) async throws {
        let userId = try unwrapUserId(userId)
        masterPasswordHashes[userId] = hash
    }

    func setNotificationsLastRegistrationDate(_ date: Date?, userId: String?) async throws {
        let userId = try unwrapUserId(userId)
        notificationsLastRegistrationDates[userId] = date
    }

    func setOrganizationUserNotificationBannerDismissal(
        _ dismissal: OrganizationUserNotificationBannerDismissal?,
        userId: String?,
    ) async throws {
        let userId = try unwrapUserId(userId)
        organizationUserNotificationBannerDismissals[userId] = dismissal
    }

    func setPasswordGenerationOptions(_ options: PasswordGenerationOptions?, userId: String?) async throws {
        let userId = try unwrapUserId(userId)
        passwordGenerationOptions[userId] = options
    }

    func setPendingAccountSetupOnboarding(_ isPending: Bool?, userId: String?) async throws {
        if let setPendingAccountSetupOnboardingError {
            throw setPendingAccountSetupOnboardingError
        }
        let userId = try unwrapUserId(userId)
        pendingAccountSetupOnboarding[userId] = isPending
    }

    func setPendingAppIntentActions(actions: [PendingAppIntentAction]?) async {
        pendingAppIntentActions = actions
    }

    func setPinKeys(enrollPinResponse: EnrollPinResponse, requirePasswordAfterRestart: Bool) async throws {
        let userId = try unwrapUserId(nil)
        pinProtectedUserKeyEnvelopeValue[userId] = enrollPinResponse.pinProtectedUserKeyEnvelope
        encryptedPinByUserId[userId] = enrollPinResponse.userKeyEncryptedPin

        if requirePasswordAfterRestart {
            accountVolatileData[
                userId,
                default: AccountVolatileData(),
            ].pinProtectedUserKey = enrollPinResponse.pinProtectedUserKeyEnvelope
        }
    }

    func setPinProtectedUserKeyToMemory(_ pin: String) async throws {
        let userId = try unwrapUserId(nil)
        accountVolatileData[
            userId,
            default: AccountVolatileData(),
        ].pinProtectedUserKey = pin
    }

    func setAccountCreationEnvironmentURLs(urls: EnvironmentURLData, email: String) async {
        accountCreationEnvironmentURLs[email] = urls
    }

    func setPreAuthServerConfig(config: ServerConfig) async {
        preAuthServerConfig = config
    }

    func setReviewPromptData(_ data: BitwardenShared.ReviewPromptData) async {
        reviewPromptData = data
    }

    func setServerCommunicationConfig(
        _ config: BitwardenSdk.ServerCommunicationConfig?,
        hostname: String,
    ) async throws {
        if let setServerCommunicationConfigError { throw setServerCommunicationConfigError }
        serverCommunicationConfigs[hostname] = config
    }

    func setServerConfig(_ config: ServerConfig?, userId: String?) async throws {
        let userId = try unwrapUserId(userId)
        serverConfig[userId] = config
    }

    func setShouldTrustDevice(_ shouldTrustDevice: Bool?, userId: String) async {
        self.shouldTrustDevice[userId] = shouldTrustDevice
    }

    func setShowWebIcons(_ showWebIcons: Bool) async {
        self.showWebIcons = showWebIcons
    }

    func setSiriAndShortcutsAccess(_ siriAndShortcutsAccess: Bool, userId: String?) async throws {
        let userId = try unwrapUserId(userId)
        self.siriAndShortcutsAccess[userId] = siriAndShortcutsAccess
    }

    func setSyncToAuthenticator(_ syncToAuthenticator: Bool, userId: String?) async throws {
        try syncToAuthenticatorResult.get()
        let userId = try unwrapUserId(userId)
        syncToAuthenticatorByUserId[userId] = syncToAuthenticator
    }

    func setTimeoutAction(action: SessionTimeoutAction, userId: String?) async throws {
        let userId = try unwrapUserId(userId)
        timeoutAction[userId] = action
    }

    func setTokens(accessToken: String, refreshToken: String, userId _: String?) async throws {
        accountTokens = Account.AccountTokens(accessToken: accessToken, refreshToken: refreshToken)
    }

    func setTwoFactorToken(_ token: String?, email: String) async {
        twoFactorTokens[email] = token
    }

    func setUserHasMasterPassword(_ hasMasterPassword: Bool) async throws {
        let userId = try unwrapUserId(nil)
        userHasMasterPassword[userId] = hasMasterPassword
    }

    func setUsernameGenerationOptions(_ options: UsernameGenerationOptions?, userId: String?) async throws {
        let userId = try unwrapUserId(userId)
        usernameGenerationOptions[userId] = options
    }

    func setUsesKeyConnector(_ usesKeyConnector: Bool, userId: String?) async throws {
        let userId = try unwrapUserId(userId)
        self.usesKeyConnector[userId] = usesKeyConnector
    }

    func setV2UpgradeToken(_ token: V2UpgradeToken?, userId: String) async {
        v2UpgradeTokens[userId] = token
    }

    /// Attempts to convert a possible user id into an account, or returns the active account.
    ///
    /// - Parameter userId: If nil, the active account is returned. Otherwise, retrieve an account for the id.
    ///
    func unwrapAccount(_ userId: String?) throws -> Account {
        if let userId,
           let activeAccount,
           activeAccount.profile.userId == userId {
            return activeAccount
        } else if let userId,
                  let match = accounts?.first(where: { userId == $0.profile.userId }) {
            return match
        } else if let activeAccount,
                  userId == nil {
            return activeAccount
        } else {
            throw StateServiceError.noAccounts
        }
    }

    /// Attempts to convert a possible user id into a known account id.
    ///
    /// - Parameter userId: If nil, the active account id is returned. Otherwise, validate the id.
    ///
    func unwrapUserId(_ userId: String?) throws -> String {
        if let userId {
            return userId
        } else if let activeAccount {
            return activeAccount.profile.userId
        } else {
            throw StateServiceError.noActiveAccount
        }
    }

    func activeAccountIdPublisher() async -> AnyPublisher<String?, Never> {
        activeIdSubject.eraseToAnyPublisher()
    }

    func appThemePublisher() async -> AnyPublisher<AppTheme, Never> {
        appThemeSubject.eraseToAnyPublisher()
    }

    func connectToWatchPublisher() async -> AnyPublisher<(String?, Bool), Never> {
        connectToWatchSubject.eraseToAnyPublisher()
    }

    func lastSyncTimePublisher() async throws -> AnyPublisher<Date?, Never> {
        lastSyncTimeSubject.eraseToAnyPublisher()
    }

    func pendingAppIntentActionsPublisher() async -> AnyPublisher<[PendingAppIntentAction]?, Never> {
        pendingAppIntentActionsSubject.eraseToAnyPublisher()
    }

    func settingsBadgePublisher() async throws -> AnyPublisher<SettingsBadgeState, Never> {
        _ = try unwrapUserId(nil)
        return settingsBadgeSubject.eraseToAnyPublisher()
    }

    func showWebIconsPublisher() async -> AnyPublisher<Bool, Never> {
        showWebIconsSubject.eraseToAnyPublisher()
    }

    func syncToAuthenticatorPublisher() async -> AnyPublisher<(String?, Bool), Never> {
        syncToAuthenticatorSubject.eraseToAnyPublisher()
    }
}

// MARK: Biometrics

extension MockStateService {
    func getBiometricAuthenticationEnabled(userId: String?) async throws -> Bool {
        let userId = try unwrapUserId(userId)
        try getBiometricAuthenticationEnabledResult.get()
        return biometricsEnabled[userId] ?? false
    }

    func setBiometricAuthenticationEnabled(_ isEnabled: Bool?, userId: String?) async throws {
        let userId = try unwrapUserId(userId)
        try setBiometricAuthenticationEnabledResult.get()
        biometricsEnabled[userId] = isEnabled
    }
}

// MARK: Premium

extension MockStateService {
    /// Sets both the personal and inclusive Premium results for the active account, so the mock
    /// can't report personal Premium without Premium.
    ///
    /// These results are also the fallback for any account without its own per-user value, so
    /// this sets Premium status for those accounts too.
    ///
    /// - Parameters:
    ///   - hasPremium: Whether the account has personally-purchased Premium.
    ///
    func setActiveAccountPersonalPremium(_ hasPremium: Bool) {
        doesActiveAccountHavePremiumBeyondTrialResult = hasPremium
        doesActiveAccountHavePremiumPersonallyResult = hasPremium
        doesActiveAccountHavePremiumResult = hasPremium
    }

    /// Sets both the personal and inclusive Premium values for an account, so the mock can't
    /// report personal Premium without Premium.
    ///
    /// - Parameters:
    ///   - hasPremium: Whether the account has personally-purchased Premium.
    ///   - userId: The account to set Premium status for.
    ///
    func setPersonalPremium(_ hasPremium: Bool, userId: String) {
        doesAccountHavePremiumBeyondTrialByUserId[userId] = hasPremium
        doesAccountHavePremiumPersonallyByUserId[userId] = hasPremium
        doesAccountHavePremiumByUserId[userId] = hasPremium
    }
} // swiftlint:disable:this file_length
