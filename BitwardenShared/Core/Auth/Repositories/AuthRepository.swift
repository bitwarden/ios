import BitwardenKit
import BitwardenSdk
import Foundation
import LocalAuthentication
import OSLog
import SwiftUI

// swiftlint:disable file_length

/// A protocol for an `AuthRepository` which manages access to the data needed by the UI layer.
///
protocol AuthRepository: AnyObject {
    // MARK: Methods

    /// Enables or disables biometric unlock for the active user.
    ///
    /// - Parameters:
    ///   - enabled: Whether or not the the user wants biometric auth enabled.
    ///     If `true`, the userAuthKey is stored to the keychain and the user preference is set to false.
    ///     If `false`, any userAuthKey is deleted from the keychain and the user preference is set to false.
    ///
    func allowBioMetricUnlock(_ enabled: Bool) async throws

    /// Whether a user account can be locked.
    ///
    /// - Parameter userId: The user Id to be mapped to an account.
    /// - Returns: `true` if the account can be locked, `false` otherwise.
    ///
    func canBeLocked(userId: String?) async -> Bool

    /// Whether master password verification can be done for a userId.
    ///
    /// - Parameter userId:  The user Id to be mapped to an account.
    /// - Returns: `true` if one can verify master password, `false` otherwise.
    ///
    func canVerifyMasterPassword(userId: String?) async throws -> Bool

    /// Checks the session timeout for all accounts, and locks or logs out as needed.
    ///
    /// - Parameters:
    ///   - isAppRestart: Whether the app has been restarted and is checking timeouts on app
    ///     startup. Defaults to false.
    ///   - handleActiveUser: A closure to handle the active user.
    ///
    func checkSessionTimeouts(isAppRestart: Bool, handleActiveUser: ((String) async -> Void)?) async

    /// Clears the pins stored on device and in memory.
    ///
    func clearPins() async throws

    /// Converts a new user to Key Connector and unlocks the vault using the keys obtained during
    /// conversion.
    ///
    /// - Parameters:
    ///   - keyConnectorURL: The URL to the Key Connector API.
    ///   - orgIdentifier: The text identifier for the organization.
    ///
    func convertNewUserToKeyConnector(keyConnectorURL: URL, orgIdentifier: String) async throws

    /// Create new account for a JIT SSO user and unlocks the vault.
    ///
    /// - Parameters:
    ///   - orgIdentifier: The text identifier for the organization.
    ///   - rememberDevice: Whether to trust this device, storing a device key that can be used
    ///     to unlock the vault on future logins without additional verification.
    ///
    func createNewSsoUser(orgIdentifier: String, rememberDevice: Bool) async throws

    /// Deletes the user's account.
    ///
    /// - Parameters:
    ///   - otp: The user's one-time password, if they don't have a master password.
    ///   - passwordText: The password entered by the user, which is used to verify
    ///     their identify before deleting the account.
    ///
    func deleteAccount(otp: String?, passwordText: String?) async throws

    /// Returns the user ID of an existing account that is already logged in on the device matching
    /// the specified email.
    ///
    /// - Parameter email: The email for the account to check.
    /// - Returns: The user ID of the account that is already logged in on the device, or `nil` otherwise.
    ///
    func existingAccountUserId(email: String) async -> String?

    /// Gets the account for a user id.
    ///
    /// - Parameter userId: The user Id to be mapped to an account.
    /// - Returns: The user account.
    ///
    func getAccount(for userId: String?) async throws -> Account

    /// Gets the current account's unique fingerprint phrase.
    ///
    /// - Returns: The account fingerprint phrase.
    ///
    func getFingerprintPhrase() async throws -> String

    /// Gets the organization identifier by email for the single sign on process.
    /// - Parameter email: The email to get the organization identifier.
    /// - Returns: The organization identifier, if any that complies with verified domains. Also `nil` if empty.
    func getSingleSignOnOrganizationIdentifier(email: String) async throws -> String?

    /// Check if the user has a master password
    ///
    func hasMasterPassword() async throws -> Bool

    /// Checks the locked status of a user vault by user id.
    ///
    ///  - Parameter userId: The userId of the account.
    ///  - Returns: Returns: `True` if locked, `false` otherwise.
    ///
    func isLocked(userId: String?) async throws -> Bool

    /// Whether pin unlock is available for a userId.
    ///  - Parameter userId: The userId of the account.
    ///  - Returns: Whether pin unlock is available.
    ///
    func isPinUnlockAvailable(userId: String?) async throws -> Bool

    /// Whether the user is managed by an organization.
    ///
    /// - Returns: `true` user is managed by an organization, `false` otherwise.
    ///
    func isUserManagedByOrganization() async throws -> Bool

    /// Whether the active (or given) user has opted in to sharing their session key across
    /// the app and its extensions.
    ///
    /// - Parameter userId: The userId of the account. Defaults to the active user if nil.
    /// - Returns: `true` if the user has opted in, `false` otherwise (including if no preference
    ///   has been stored yet).
    ///
    func isUserSessionKeySharingEnabled(userId: String?) async throws -> Bool

    /// User leaves organization
    ///
    /// - Parameters:
    ///   - organizationId: The ID of the organization the user is leaving.
    func leaveOrganization(organizationId: String) async throws

    /// Locks all vaults and clears decrypted data from memory
    /// - Parameter isManuallyLocking: Whether the user is manually locking the account.
    ///
    func lockAllVaults(isManuallyLocking: Bool) async throws

    /// Locks the user's vault and clears decrypted data from memory
    /// - Parameters:
    ///   - userId: The userId of the account to lock. Defaults to active account if nil
    ///   - isManuallyLocking: Whether the user is manually locking the account.
    ///
    func lockVault(userId: String?, isManuallyLocking: Bool) async

    /// Logs the user out of the specified account.
    ///
    /// - Parameters
    ///   - userId: The user ID of the account to log out of.
    ///   - userInitiated: Whether the logout was user initiated or a result of a logout timeout action.
    ///
    func logout(userId: String?, userInitiated: Bool) async throws

    /// Migrates the user to Key Connector if a migration is required.
    ///
    /// - Parameter password: The user's master password.
    ///
    func migrateUserToKeyConnector(password: String) async throws

    /// Calculates the password strength of a password.
    ///
    /// - Parameters:
    ///   - email: The user's email.
    ///   - password: The user's password.
    ///   - isPreAuth: Whether the client is being used for a user prior to authentication (when
    ///     the user's ID doesn't yet exist).
    /// - Returns: The password strength of the password.
    ///
    func passwordStrength(email: String, password: String, isPreAuth: Bool) async throws -> UInt8

    /// Purges the `.userSessionKey` Keychain item for any account whose session timeout has
    /// elapsed, without locking or logging out the account.
    ///
    /// This is the narrow, side-effect-free counterpart to
    /// `checkSessionTimeouts(isAppRestart:handleActiveUser:)` that's safe to call from a
    /// background context (e.g. a `BGAppRefreshTask`): it never calls `lockVault` or `logout`,
    /// which `checkSessionTimeouts` can do for non-active accounts depending on org policy.
    /// Full lock/logout handling remains foreground-only, via `checkSessionTimeouts`.
    ///
    func purgeExpiredUserSessionKeys() async

    /// Gets the profiles state for a user.
    ///
    /// - Parameters:
    ///   - allowLockAndLogout: Should the view allow lock & logout?
    ///   - isVisible: Should the state be visible?
    ///   - shouldAlwaysHideAddAccount: Should the state always hide add account?
    ///   - showPlaceholderToolbarIcon: Should the handler replace the toolbar icon with two dots?
    /// - Returns: A ProfileSwitcherState.
    ///
    func getProfilesState(
        allowLockAndLogout: Bool,
        isVisible: Bool,
        shouldAlwaysHideAddAccount: Bool,
        showPlaceholderToolbarIcon: Bool,
    ) async -> ProfileSwitcherState

    /// Requests a one-time password to be sent to the user.
    ///
    func requestOtp() async throws

    /// Revokes the current user's access to an organization.
    ///
    /// - Parameters:
    ///   - organizationId: The ID of the organization the user is revoking access from.
    ///
    func revokeSelfFromOrganization(organizationId: String) async throws

    /// Gets the `SessionTimeoutAction` for a user.
    ///
    ///  - Parameter userId: The userId of the account. Defaults to the active user if nil.
    ///
    func sessionTimeoutAction(userId: String?) async throws -> SessionTimeoutAction

    /// Gets the `SessionTimeoutValue` for a user.
    ///
    ///  - Parameter userId: The userId of the account.
    ///     Defaults to the active user if nil.
    ///
    func sessionTimeoutValue(userId: String?) async throws -> SessionTimeoutValue

    /// Records the current timestamp as the active account's last-active time.
    ///
    func setLastActiveAccountTime() async throws

    /// Sets the encrypted pin and the pin protected user key.
    ///
    /// - Parameters:
    ///   - pin: The user's pin.
    ///   - requirePasswordAfterRestart: Whether to require the password after an app restart.
    ///
    func setPins(_ pin: String, requirePasswordAfterRestart: Bool) async throws

    /// Sets the active account by User Id.
    ///
    /// - Parameter userId: The user Id to be set as active.
    /// - Returns: The new active account.
    ///
    func setActiveAccount(userId: String) async throws -> Account

    /// Sets the user's master password.
    ///
    /// - Parameters:
    ///   - password: The user's master password.
    ///   - masterPasswordHint: The user's password hint.
    ///   - organizationId: The ID of the organization the user is joining.
    ///   - organizationIdentifier: The shorthand organization identifier for the organization.
    ///   - resetPasswordAutoEnroll: Whether to enroll the user in reset password.
    ///
    func setMasterPassword(
        _ password: String,
        masterPasswordHint: String,
        organizationId: String,
        organizationIdentifier: String,
        resetPasswordAutoEnroll: Bool,
    ) async throws

    /// Sets whether the given user opts in to sharing their session key across the app and its
    /// extensions, immediately capturing or purging `.userSessionKey` to match.
    ///
    /// - Parameters:
    ///   - isEnabled: Whether the user opts in to sharing their session key.
    ///   - userId: The userId of the account. Defaults to the active user if nil.
    ///
    func setUserSessionKeySharingEnabled(_ isEnabled: Bool, userId: String?) async throws

    /// Sets the SessionTimeoutValue.
    ///
    /// - Parameters:
    ///   - newValue: The timeout value.
    ///   - userId: The user's ID.
    ///
    func setVaultTimeout(value newValue: SessionTimeoutValue, userId: String?) async throws

    /// Starts observing server config changes to reactively purge `.userSessionKey` items when
    /// `enableUserSessionKeySharing` flips OFF for a server.
    ///
    /// Must be called once at app launch. Safe to call from a synchronous context — starts an
    /// async `Task` internally.
    ///
    func startObservingUserSessionKeyFeatureFlag()

    /// Attempts to unlock the user's vault using information returned from the login with device method.
    ///
    /// - Parameters:
    ///   - privateKey: The private key from the login with device response.
    ///   - key: The returned key from the approved auth request.
    ///
    func unlockVaultFromLoginWithDevice(privateKey: String, key: String) async throws

    /// Attempts to unlock the user's vault with biometrics.
    ///
    func unlockVaultWithBiometrics() async throws

    /// Attempts to unlock the user's vault with the stored device key.
    ///
    func unlockVaultWithDeviceKey() async throws

    /// Attempts to unlock the user's vault with the user's Key Connector key.
    ///
    /// - Parameters:
    ///   - keyConnectorKeyWrappedUserKey: The user key encrypted (wrapped) by the Key Connector key.
    ///   - keyConnectorURL: The URL to the Key Connector API.
    ///
    func unlockVaultWithKeyConnectorKey(
        keyConnectorKeyWrappedUserKey: String,
        keyConnectorURL: URL,
    ) async throws

    /// Attempts to unlock the user's vault with the stored neverlock key.
    ///
    func unlockVaultWithNeverlockKey() async throws

    /// Attempts to unlock the user's vault with their master password.
    ///
    /// - Parameter password: The user's master password to unlock the vault.
    ///
    func unlockVaultWithPassword(password: String) async throws

    /// Unlocks the vault using the PIN.
    ///
    /// - Parameter pin: The user's PIN.
    ///
    func unlockVaultWithPIN(pin: String) async throws

    /// Attempts to unlock the user's vault with the stored user session key.
    ///
    /// - Returns: `true` if the session key was found and the vault was unlocked; `false` if no session key is stored.
    ///
    func unlockVaultWithSessionKey() async throws -> Bool

    /// Updates the user's master password.
    ///
    /// - Parameters:
    ///   - currentPassword: The user's current master password.
    ///   - newPassword: The user's new master password.
    ///   - passwordHint: The user's new password hint.
    ///   - reason: The update password reason.
    ///
    func updateMasterPassword(
        currentPassword: String,
        newPassword: String,
        passwordHint: String,
        reason: ForcePasswordResetReason,
    ) async throws

    /// Validates the user's entered master password to determine if it matches the stored hash.
    ///
    /// - Parameter password: The user's master password.
    /// - Returns: Whether the hash of the password matches the stored hash.
    ///
    func validatePassword(_ password: String) async throws -> Bool

    /// Validates the user's entered PIN.
    /// - Parameter pin: Pin to validate.
    /// - Returns: `true` if valid, `false` otherwise.
    func validatePin(pin: String) async throws -> Bool

    /// Verifies that the entered one-time password matches the one sent to the user.
    ///
    /// - Parameter otp: The user's one-time password to verify.
    ///
    func verifyOtp(_ otp: String) async throws
}

extension AuthRepository {
    /// Checks the session timeout for all accounts, and locks or logs out as needed.
    ///
    /// - Parameter handleActiveUser: A closure to handle the active user.
    ///
    func checkSessionTimeouts(handleActiveUser: ((String) async -> Void)?) async {
        await checkSessionTimeouts(isAppRestart: false, handleActiveUser: handleActiveUser)
    }

    /// Whether active user account can be locked.
    ///
    /// - Returns: `true` if active user account can be locked, `false` otherwise.
    ///
    func canBeLocked() async -> Bool {
        await canBeLocked(userId: nil)
    }

    /// Whether master password verification can be done for the active user.
    ///
    /// - Returns: `true` if active user has master password, `false` otherwise.
    func canVerifyMasterPassword() async throws -> Bool {
        try await canVerifyMasterPassword(userId: nil)
    }

    /// Gets the account for the active user id.
    ///
    /// - Returns: The active user account.
    ///
    func getAccount() async throws -> Account {
        try await getAccount(for: nil)
    }

    /// Gets the active user id.
    ///
    /// - Returns: The active user id.
    ///
    func getUserId() async throws -> String {
        try await getAccount(for: nil).profile.userId
    }

    /// Checks the locked status of a user vault by user id
    ///
    ///  - Returns: A bool, true if locked, false if unlocked.
    ///
    func isLocked() async throws -> Bool {
        try await isLocked(userId: nil)
    }

    /// Whether pin unlock is available for the active user.
    ///
    /// - Returns: `true` if pin unlock is available, `false` otherwise.
    ///
    func isPinUnlockAvailable() async throws -> Bool {
        try await isPinUnlockAvailable(userId: nil)
    }

    /// Whether the active user has opted in to sharing their session key across the app and its
    /// extensions.
    ///
    /// - Returns: `true` if the user has opted in, `false` otherwise.
    ///
    func isUserSessionKeySharingEnabled() async throws -> Bool {
        try await isUserSessionKeySharingEnabled(userId: nil)
    }

    /// Locks the user's vault and clears decrypted data from memory
    /// - Parameters:
    ///   - userId: The userId of the account to lock. Defaults to active account if nil
    func lockVault(userId: String?) async {
        await lockVault(userId: userId, isManuallyLocking: false)
    }

    /// Logs the user out of the active account.
    ///
    /// - Parameter userInitiated: Whether the logout was user initiated or a result of a logout
    ///     timeout action.
    ///
    func logout(userInitiated: Bool) async throws {
        try await logout(userId: nil, userInitiated: userInitiated)
    }

    /// Whether master password reprompt should be performed.
    ///
    /// - Parameter reprompt: Cipher reprompt type to check
    /// - Returns: `true` if master password reprompt should be performed, `false` otherwise.
    func shouldPerformMasterPasswordReprompt(reprompt: BitwardenSdk.CipherRepromptType) async throws -> Bool {
        guard reprompt == .password else {
            return false
        }

        return try await canVerifyMasterPassword()
    }

    /// Gets the `SessionTimeoutAction` for the active account.
    ///
    func sessionTimeoutAction() async throws -> SessionTimeoutAction {
        try await sessionTimeoutAction(userId: nil)
    }

    /// Gets the `SessionTimeoutValue` for the active user.
    ///
    /// - Returns: The session timeout value.
    ///
    func sessionTimeoutValue() async throws -> SessionTimeoutValue {
        try await sessionTimeoutValue(userId: nil)
    }

    /// Sets whether the active user opts in to sharing their session key across the app and its
    /// extensions, immediately capturing or purging `.userSessionKey` to match.
    ///
    /// - Parameter isEnabled: Whether the user opts in to sharing their session key.
    ///
    func setUserSessionKeySharingEnabled(_ isEnabled: Bool) async throws {
        try await setUserSessionKeySharingEnabled(isEnabled, userId: nil)
    }

    /// Sets the SessionTimeoutValue upon the app being backgrounded.
    ///
    /// - Parameter newValue: The timeout value.
    ///
    func setVaultTimeout(value newValue: SessionTimeoutValue) async throws {
        try await setVaultTimeout(value: newValue, userId: nil)
    }
}

// MARK: - DefaultAuthRepository

/// A default implementation of an `AuthRepository`.
///
class DefaultAuthRepository {
    // MARK: Properties

    /// The services used by the application to make account related API requests.
    private let accountAPIService: AccountAPIService

    /// Helper to know about the app context.
    private let appContextHelper: AppContextHelper

    /// The service used by the application to manage the app's ID.
    private let appIDService: AppIDService

    /// The service used that handles some of the auth logic.
    private let authService: AuthService

    /// The service to use system Biometrics for vault unlock.
    let biometricsRepository: BiometricsRepository

    /// The service used to change the user's KDF settings.
    private let changeKdfService: ChangeKdfService

    /// The service used to manage client certificates for mTLS authentication.
    private let clientCertificateService: ClientCertificateService

    /// The service that handles common client functionality such as encryption and decryption.
    private let clientService: ClientService

    /// The service to get server-specified configuration.
    private let configService: ConfigService

    /// Tracks the config-change subscription task started by `startObservingUserSessionKeyFeatureFlag()`.
    private var configSubscriptionTask: Task<Void, Never>?

    /// The service used by the application to manage the environment settings.
    private let environmentService: EnvironmentService

    /// The service used by the application to manage environment URL state.
    private let environmentStateService: EnvironmentStateService

    /// The service used by the application to report non-fatal errors.
    private let errorReporter: ErrorReporter

    /// The repository used to manage cached Fill Assist targeting rules.
    private let fillAssistRepository: FillAssistRepository

    /// The service used by the application for recording temporary debug logs.
    private let flightRecorder: FlightRecorder

    /// Last-seen value of `enableUserSessionKeySharing` per userId, used to detect ON→OFF
    /// transitions (including across app kills, where the value starts as `nil`).
    private var lastKnownUserSessionKeyFlagValues: [String: Bool] = [:]

    /// The keychain service used by this repository.
    private let keychainService: KeychainRepository

    /// The service used by the application to manage Key Connector.
    private let keyConnectorService: KeyConnectorService

    /// The service used by the application to make organization-related API requests.
    private let organizationAPIService: OrganizationAPIService

    /// The service used to manage syncing and updates to the user's organizations.
    private let organizationService: OrganizationService

    /// The service used by the application to make organization user-related API requests.
    private let organizationUserAPIService: OrganizationUserAPIService

    /// The service used by the application to manage the policy.
    private var policyService: PolicyService

    /// The service used by the application to manage account state.
    private let stateService: StateService

    /// The service used by the application to handle syncing vault data with the API.
    private let syncService: SyncService

    /// The service used by the application to manage trust device information.
    private let trustDeviceService: TrustDeviceService

    /// The service used by the application to manage user session state.
    private let userSessionStateService: UserSessionStateService

    /// The service used by the application to manage vault access.
    private let vaultTimeoutService: VaultTimeoutService

    // MARK: Initialization

    /// Initialize a `DefaultAuthRepository`.
    ///
    /// - Parameters:
    ///   - accountAPIService: The services used by the application to make account related API requests.
    ///   - appContextHelper: The helper to know about the app context.
    ///   - appIDService: The service used by the application to manage the app's ID.
    ///   - authService: The service used that handles some of the auth logic.
    ///   - biometricsRepository: The service to use system Biometrics for vault unlock.
    ///   - changeKdfService: The service used to change the user's KDF settings.
    ///   - clientCertificateService: The service used to manage client certificates for mTLS authentication.
    ///   - clientService: The service that handles common client functionality such as encryption and decryption.
    ///   - configService: The service to get server-specified configuration.
    ///   - environmentService: The service used by the application to manage the environment settings.
    ///   - environmentStateService: The service used by the application to manage environment URL state.
    ///   - errorReporter: The service used by the application to report non-fatal errors.
    ///   - fillAssistRepository: The repository used to manage cached Fill Assist targeting rules.
    ///   - flightRecorder: The service used by the application for recording temporary debug logs.
    ///   - keychainService: The keychain service used by the application.
    ///   - keyConnectorService: The service used by the application to manage Key Connector.
    ///   - organizationAPIService: The service used by the application to make organization-related API requests.
    ///   - organizationService: The service used to manage syncing and updates to the user's organizations.
    ///   - organizationUserAPIService: The service used by the application to make organization
    ///     user-related API requests.
    ///   - policyService: The service used by the application to manage the policy.
    ///   - stateService: The service used by the application to manage account state.
    ///   - syncService: The service used by the application to handle syncing vault data with the API.
    ///   - trustDeviceService: The service used by the application to manage trust device information.
    ///   - userSessionStateService: The service used by the application to manage user session state.
    ///   - vaultTimeoutService: The service used by the application to manage vault access.
    ///
    init(
        accountAPIService: AccountAPIService,
        appContextHelper: AppContextHelper,
        appIDService: AppIDService,
        authService: AuthService,
        biometricsRepository: BiometricsRepository,
        changeKdfService: ChangeKdfService,
        clientCertificateService: ClientCertificateService,
        clientService: ClientService,
        configService: ConfigService,
        environmentService: EnvironmentService,
        environmentStateService: EnvironmentStateService,
        errorReporter: ErrorReporter,
        fillAssistRepository: FillAssistRepository,
        flightRecorder: FlightRecorder,
        keychainService: KeychainRepository,
        keyConnectorService: KeyConnectorService,
        organizationAPIService: OrganizationAPIService,
        organizationService: OrganizationService,
        organizationUserAPIService: OrganizationUserAPIService,
        policyService: PolicyService,
        stateService: StateService,
        syncService: SyncService,
        trustDeviceService: TrustDeviceService,
        userSessionStateService: UserSessionStateService,
        vaultTimeoutService: VaultTimeoutService,
    ) {
        self.accountAPIService = accountAPIService
        self.appContextHelper = appContextHelper
        self.appIDService = appIDService
        self.authService = authService
        self.biometricsRepository = biometricsRepository
        self.changeKdfService = changeKdfService
        self.clientCertificateService = clientCertificateService
        self.clientService = clientService
        self.configService = configService
        self.environmentService = environmentService
        self.environmentStateService = environmentStateService
        self.errorReporter = errorReporter
        self.fillAssistRepository = fillAssistRepository
        self.flightRecorder = flightRecorder
        self.keychainService = keychainService
        self.keyConnectorService = keyConnectorService
        self.organizationAPIService = organizationAPIService
        self.organizationService = organizationService
        self.organizationUserAPIService = organizationUserAPIService
        self.policyService = policyService
        self.stateService = stateService
        self.syncService = syncService
        self.trustDeviceService = trustDeviceService
        self.userSessionStateService = userSessionStateService
        self.vaultTimeoutService = vaultTimeoutService
    }
}

// MARK: - AuthRepository

extension DefaultAuthRepository: AuthRepository {
    func allowBioMetricUnlock(_ enabled: Bool) async throws {
        try await biometricsRepository.setBiometricUnlockKey(
            authKey: enabled ? clientService.crypto().getUserEncryptionKey() : nil,
        )
    }

    func canBeLocked(userId: String?) async -> Bool {
        let hasMasterPassword: Bool = await (
            try? canVerifyMasterPassword(userId: userId)
        ) ?? false
        let isUnlockWithPinOn: Bool = await (
            try? isPinUnlockAvailable(userId: userId)
        ) ?? false
        let isUnlockWithBiometricOn: Bool = await (
            try? biometricsRepository.getBiometricUnlockStatus(userId: userId).isEnabled
        ) ?? false
        return hasMasterPassword || isUnlockWithPinOn || isUnlockWithBiometricOn
    }

    func canVerifyMasterPassword(userId: String? = nil) async throws -> Bool {
        try await stateService.getUserHasMasterPassword(userId: userId)
    }

    func checkSessionTimeouts(isAppRestart: Bool = false, handleActiveUser: ((String) async -> Void)? = nil) async {
        do {
            let accounts = try await getAccounts()
            guard !accounts.isEmpty else { return }
            let activeAccount = try await getActiveAccount()
            let activeUserId = activeAccount.userId

            for account in accounts {
                let userId = account.userId

                // Check time-based timeout
                let shouldTimeout = try await vaultTimeoutService.hasPassedSessionTimeout(
                    userId: userId,
                    isAppRestart: isAppRestart,
                )
                // Check if account can't be unlocked after restart (no master password, PIN, or biometrics)
                let shouldLogoutDueToNoUnlockMethod = !account.isUnlocked // Account locked
                    && !account.canBeLocked // Doesn't have an unlock method
                    && !account.isLoggedOut // Isn't already logged out (soft-logout)

                if (shouldTimeout && !account.isLoggedOut) || shouldLogoutDueToNoUnlockMethod {
                    try? await keychainService.deleteUserAuthKey(for: .userSessionKey(userId: userId))
                    if userId == activeUserId {
                        await handleActiveUser?(activeUserId)
                    } else {
                        let timeoutAction = try await sessionTimeoutAction(userId: userId)
                        switch timeoutAction {
                        case .lock:
                            await vaultTimeoutService.lockVault(userId: userId)
                        case .logout:
                            try await logout(userId: userId, userInitiated: false)
                        }
                    }
                }
            }
        } catch StateServiceError.noAccounts, StateServiceError.noActiveAccount {
            // No-op: nothing to do if there's no accounts or an active account.
        } catch {
            errorReporter.log(error: error)
        }
    }

    func convertNewUserToKeyConnector(keyConnectorURL: URL, orgIdentifier: String) async throws {
        let conversionResult = try await keyConnectorService.convertNewUserToKeyConnector(
            keyConnectorUrl: keyConnectorURL,
            orgIdentifier: orgIdentifier,
        )
        try await unlockVault(method: .keyConnector(
            masterKey: conversionResult.masterKey,
            userKey: conversionResult.encryptedUserKey,
        ))
    }

    func createNewSsoUser(orgIdentifier: String, rememberDevice: Bool) async throws {
        let account = try await stateService.getActiveAccount()
        let enrollStatus = try await organizationAPIService.getOrganizationAutoEnrollStatus(identifier: orgIdentifier)
        let organizationKeys = try await organizationAPIService.getOrganizationKeys(organizationId: enrollStatus.id)

        guard await configService.getFeatureFlag(.accountEncryptionV2TDE) else {
            let registrationKeys = try await clientService.auth().makeRegisterTdeKeys(
                email: account.profile.email,
                orgPublicKey: organizationKeys.publicKey,
                rememberDevice: rememberDevice,
            )

            let setAccountKeysResponse = try await accountAPIService.setAccountKeys(
                requestModel: KeysRequestModel(
                    encryptedPrivateKey: registrationKeys.privateKey,
                    publicKey: registrationKeys.publicKey,
                ),
            )

            try await stateService.setAccountCryptographicState(
                .create(
                    accountKeys: setAccountKeysResponse.accountKeys,
                    privateKey: registrationKeys.privateKey,
                ),
            )

            try await organizationUserAPIService.organizationUserResetPasswordEnrollment(
                organizationId: enrollStatus.id,
                requestModel: OrganizationUserResetPasswordEnrollmentRequestModel(
                    masterPasswordHash: nil, resetPasswordKey: registrationKeys.adminReset,
                ),
                userId: account.profile.userId,
            )

            if rememberDevice,
               let trustDeviceResponse = registrationKeys.deviceKey {
                try await trustDeviceService.trustDeviceWithExistingKeys(keys: trustDeviceResponse)
            }
            return
        }

        let appId = await appIDService.getOrCreateAppID()
        let request = TdeRegistrationRequest(
            orgId: enrollStatus.id,
            orgPublicKey: organizationKeys.publicKey,
            userId: account.profile.userId,
            deviceIdentifier: appId,
            trustDevice: rememberDevice,
        )
        let response = try await clientService.auth().registration().postKeysForTdeRegistration(request: request)

        try await stateService.setAccountCryptographicState(response.accountCryptographicState)

        if rememberDevice {
            try await keychainService.setDeviceKey(response.deviceKey, userId: account.profile.userId)
        }

        try await unlockVault(method: .decryptedKey(decryptedUserKey: response.userKey))
    }

    func clearPins() async throws {
        try await clearPins(userId: nil)
    }

    func deleteAccount(otp: String?, passwordText: String?) async throws {
        let hashedPassword: String? = if let passwordText {
            try await authService.hashPassword(password: passwordText, purpose: .serverAuthorization)
        } else {
            nil
        }

        _ = try await accountAPIService.deleteAccount(
            body: DeleteAccountRequestModel(
                masterPasswordHash: hashedPassword,
                otp: otp,
            ),
        )

        let userId = try await stateService.getActiveAccountId()
        await vaultTimeoutService.remove(userId: userId)

        // Delete the account last.
        try await stateService.deleteAccount()
    }

    func existingAccountUserId(email: String) async -> String? {
        let matchingUserIds = await stateService.getUserIds(email: email)
        for userId in matchingUserIds {
            // Skip unauthenticated user accounts, since the user may be trying to log back into an
            // account that was soft logged out.
            do {
                guard try await stateService.isAuthenticated(userId: userId) else { continue }
            } catch {
                errorReporter.log(error: error)
            }

            if let baseURL = try? await environmentStateService.getEnvironmentURLs(userId: userId)?.base,
               baseURL == environmentService.baseURL {
                return userId
            }
        }
        return nil
    }

    func getAccount(for userId: String?) async throws -> Account {
        try await stateService.getAccount(userId: userId)
    }

    func getFingerprintPhrase() async throws -> String {
        let userId = try await stateService.getActiveAccountId()
        return try await clientService.platform().userFingerprint(fingerprintMaterial: userId)
    }

    func getProfilesState(
        allowLockAndLogout: Bool,
        isVisible: Bool,
        shouldAlwaysHideAddAccount: Bool,
        showPlaceholderToolbarIcon: Bool,
    ) async -> ProfileSwitcherState {
        let accounts = await (try? getAccounts()) ?? []
        guard !accounts.isEmpty else { return .empty() }
        let activeAccount = try? await getActiveAccount()
        return ProfileSwitcherState(
            accounts: accounts,
            activeAccountId: activeAccount?.userId,
            allowLockAndLogout: allowLockAndLogout,
            isVisible: isVisible,
            shouldAlwaysHideAddAccount: shouldAlwaysHideAddAccount,
            showPlaceholderToolbarIcon: showPlaceholderToolbarIcon,
        )
    }

    func getSingleSignOnOrganizationIdentifier(email: String) async throws -> String? {
        guard !email.isEmpty else {
            return nil
        }

        let verifiedDomainsResponse = try await organizationAPIService.getSingleSignOnVerifiedDomains(email: email)
        return verifiedDomainsResponse.verifiedDomains?.first?.organizationIdentifier?.nilIfEmpty
    }

    func hasMasterPassword() async throws -> Bool {
        let account = try await getAccount()
        guard let decryptionOptions = account.profile.userDecryptionOptions else { return true }
        return decryptionOptions.hasMasterPassword
    }

    func isLocked(userId: String?) async throws -> Bool {
        try await vaultTimeoutService.isLocked(userId: userIdOrActive(userId))
    }

    func isPinUnlockAvailable(userId: String?) async throws -> Bool {
        try await vaultTimeoutService.isPinUnlockAvailable(userId: userId)
    }

    func isUserManagedByOrganization() async throws -> Bool {
        let orgs = try await organizationService.fetchAllOrganizations()
        return orgs.contains { $0.userIsManagedByOrganization }
    }

    func isUserSessionKeySharingEnabled(userId: String?) async throws -> Bool {
        let id = try await userIdOrActive(userId)
        do {
            let stored = try await keychainService.getUserAuthKeyValue(
                for: .userSessionKeySharingEnabled(userId: id),
            )
            return stored == "true"
        } catch KeychainServiceError.osStatusError(errSecItemNotFound), KeychainServiceError.keyNotFound {
            return false
        }
    }

    func lockAllVaults(isManuallyLocking: Bool) async throws {
        let accounts = try await stateService.getAccounts()
        guard !accounts.isEmpty else {
            return
        }

        for account in accounts {
            await lockVault(userId: account.profile.userId, isManuallyLocking: isManuallyLocking)
        }
    }

    func lockVault(userId: String?, isManuallyLocking: Bool) async {
        await vaultTimeoutService.lockVault(userId: userId)
        if isManuallyLocking {
            do {
                let resolvedId = try await stateService.getAccountIdOrActiveId(userId: userId)
                try? await keychainService.deleteUserAuthKey(for: .userSessionKey(userId: resolvedId))
                try await stateService.setManuallyLockedAccount(true, userId: resolvedId)
            } catch {
                errorReporter.log(error: error)
            }
        }
    }

    func migrateUserToKeyConnector(password: String) async throws {
        try await keyConnectorService.migrateUser(password: password)
    }

    func leaveOrganization(organizationId: String) async throws {
        try await organizationAPIService.leaveOrganization(organizationId: organizationId)
    }

    func logout(userId: String?, userInitiated: Bool) async throws {
        let userId = try await stateService.getAccountIdOrActiveId(userId: userId)

        // Clear all user data.
        try await stateService.setSyncToAuthenticator(false, userId: userId)
        try await keychainService.deleteItems(for: userId)
        try await clientCertificateService.removeCertificate(userId: userId)
        try await fillAssistRepository.clearRules(userId: userId)

        if await policyService.policyAppliesToUser(.removeUnlockWithPin, userId: userId) {
            try await clearPins(userId: userId)
        }

        // Remove the user's SDK client after anything that may use it, so it isn't recreated.
        await vaultTimeoutService.remove(userId: userId)

        // Log the account out last.
        try await stateService.logoutAccount(userId: userId, userInitiated: userInitiated)
    }

    func passwordStrength(email: String, password: String, isPreAuth: Bool) async throws -> UInt8 {
        try await clientService.auth(isPreAuth: isPreAuth)
            .passwordStrength(password: password, email: email, additionalInputs: [])
    }

    func purgeExpiredUserSessionKeys() async {
        do {
            let accounts = try await getAccounts()
            guard !accounts.isEmpty else { return }

            var purgedCount = 0
            for account in accounts {
                let userId = account.userId
                guard !account.isLoggedOut else {
                    await flightRecorder.log("[SessionCleanup] Skipped \(userId): logged out")
                    continue
                }

                // Isolate failures per account so one failing account doesn't skip the rest.
                do {
                    let timeoutValue = try await vaultTimeoutService.sessionTimeoutValue(userId: userId)
                    guard timeoutValue.allowsUserSessionKeySharing else {
                        await flightRecorder.log(
                            "[SessionCleanup] Skipped \(userId): timeout value doesn't share the session key",
                        )
                        continue
                    }

                    let hasTimedOut = try await vaultTimeoutService.hasPassedSessionTimeout(
                        userId: userId,
                        isAppRestart: false,
                    )
                    guard hasTimedOut else {
                        await flightRecorder.log("[SessionCleanup] Skipped \(userId): session timeout not yet elapsed")
                        continue
                    }

                    try await keychainService.deleteUserAuthKey(for: .userSessionKey(userId: userId))
                    purgedCount += 1
                    await flightRecorder.log("[SessionCleanup] Purged expired userSessionKey for \(userId)")
                } catch {
                    await flightRecorder.log("[SessionCleanup] Purge failed for \(userId): \(error)")
                    errorReporter.log(error: error)
                }
            }

            await flightRecorder.log("[SessionCleanup] Finished, purged \(purgedCount) expired userSessionKey item(s)")
        } catch StateServiceError.noAccounts, StateServiceError.noActiveAccount {
            // No-op: nothing to do if there's no accounts.
        } catch {
            errorReporter.log(error: error)
        }
    }

    func sessionTimeoutAction(userId: String?) async throws -> SessionTimeoutAction {
        try await vaultTimeoutService.sessionTimeoutAction(userId: userId)
    }

    func requestOtp() async throws {
        try await accountAPIService.requestOtp()
    }

    func revokeSelfFromOrganization(organizationId: String) async throws {
        try await organizationAPIService.revokeSelfFromOrganization(organizationId: organizationId)
    }

    func sessionTimeoutValue(userId: String?) async throws -> SessionTimeoutValue {
        try await vaultTimeoutService.sessionTimeoutValue(userId: userId)
    }

    func setActiveAccount(userId: String) async throws -> Account {
        try await stateService.setActiveAccount(userId: userId)
        await environmentService.loadURLsForActiveAccount()
        _ = await configService.getConfig()
        return try await stateService.getActiveAccount()
    }

    func setMasterPassword( // swiftlint:disable:this function_body_length
        _ password: String,
        masterPasswordHint: String,
        organizationId: String,
        organizationIdentifier: String,
        resetPasswordAutoEnroll: Bool,
    ) async throws {
        let account = try await stateService.getActiveAccount()
        let email = account.profile.email
        let kdf = account.kdf
        let requestUserKey: String
        let requestKeys: KeysRequestModel?
        let requestPasswordHash: String
        let cryptographicState: WrappedAccountCryptographicState

        // TDE user
        if account.profile.userDecryptionOptions?.trustedDeviceOption != nil {
            let passwordResult = try await clientService.crypto().makeUpdatePassword(newPassword: password)
            requestPasswordHash = passwordResult.passwordHash
            requestUserKey = passwordResult.newKey
            requestKeys = nil
            cryptographicState = try await stateService.getAccountCryptographicState()
        } else if await configService.getFeatureFlag(.accountEncryptionV2JITPassword) {
            // V2 JIT password path: SDK handles all server-side API calls internally.
            let organizationKeys = try await organizationAPIService.getOrganizationKeys(
                organizationId: organizationId,
            )
            let request = JitMasterPasswordRegistrationRequest(
                orgId: organizationId,
                orgPublicKey: organizationKeys.publicKey,
                organizationSsoIdentifier: organizationIdentifier,
                userId: account.profile.userId,
                salt: email,
                masterPassword: password,
                masterPasswordHint: masterPasswordHint.nilIfEmpty,
                resetPasswordEnroll: resetPasswordAutoEnroll,
            )
            let response = try await clientService.auth().registration().postKeysForJitPasswordRegistration(
                request: request,
            )
            try await stateService.setAccountCryptographicState(response.accountCryptographicState)
            try await stateService.setAccountMasterPasswordUnlock(
                MasterPasswordUnlockResponseModel(unlockData: response.masterPasswordUnlock),
            )
            try await stateService.setUserHasMasterPassword(true)
            try await unlockVault(method: .decryptedKey(decryptedUserKey: response.userKey))
            return
        } else {
            // V1 JIT password path
            let keys = try await clientService.auth().makeRegisterKeys(
                email: email,
                password: password,
                kdf: kdf.sdkKdf,
            )
            requestPasswordHash = try await clientService.auth().hashPassword(
                email: email,
                password: password,
                kdfParams: kdf.sdkKdf,
                purpose: .serverAuthorization,
            )
            requestUserKey = keys.encryptedUserKey
            requestKeys = KeysRequestModel(
                encryptedPrivateKey: keys.keys.private,
                publicKey: keys.keys.public,
            )
            cryptographicState = .v1(privateKey: keys.keys.private)
        }

        let requestModel = SetPasswordRequestModel(
            keys: requestKeys,
            masterPasswordAuthentication: MasterPasswordAuthenticationDataRequestModel(
                kdf: kdf,
                masterPasswordAuthenticationHash: requestPasswordHash,
                salt: email,
            ),
            masterPasswordHint: masterPasswordHint,
            masterPasswordUnlock: MasterPasswordUnlockDataRequestModel(
                kdf: kdf,
                masterKeyWrappedUserKey: requestUserKey,
                salt: email,
            ),
            orgIdentifier: organizationIdentifier,
        )

        try await accountAPIService.setPassword(requestModel)
        try await stateService.setAccountMasterPasswordUnlock(
            MasterPasswordUnlockResponseModel(
                kdf: kdf,
                masterKeyEncryptedUserKey: requestUserKey,
                salt: email,
            ),
        )
        try await stateService.setAccountCryptographicState(cryptographicState)
        try await stateService.setUserHasMasterPassword(true)

        // The vault needs to be unlocked before attempting to enroll the user in admin password reset.
        try await unlockVaultWithPassword(password: password)

        if resetPasswordAutoEnroll {
            let organizationKeys = try await organizationAPIService.getOrganizationKeys(
                organizationId: organizationId,
            )

            let resetPasswordKey = try await clientService.crypto().enrollAdminPasswordReset(
                publicKey: organizationKeys.publicKey,
            )

            try await organizationUserAPIService.organizationUserResetPasswordEnrollment(
                organizationId: organizationId,
                requestModel: OrganizationUserResetPasswordEnrollmentRequestModel(
                    masterPasswordHash: requestPasswordHash,
                    resetPasswordKey: resetPasswordKey,
                ),
                userId: account.profile.userId,
            )
        }
    }

    func setPins(_ pin: String, requirePasswordAfterRestart: Bool) async throws {
        guard await configService.getFeatureFlag(.sdkManagedPinUnlock) else {
            let enrollPinResponse = try await clientService.crypto().enrollPin(pin: pin)
            try await stateService.setPinKeys(
                enrollPinResponse: enrollPinResponse,
                requirePasswordAfterRestart: requirePasswordAfterRestart,
            )
            return
        }

        let lockType: PinLockType = requirePasswordAfterRestart ? .afterFirstUnlock : .beforeFirstUnlock
        try await clientService.userCryptoManagement().pinSettings().setPin(pin: pin, lockType: lockType)
    }

    func setLastActiveAccountTime() async throws {
        let userId = try await stateService.getActiveAccountId()
        try await vaultTimeoutService.setLastActiveTime(userId: userId)
    }

    func setUserSessionKeySharingEnabled(_ isEnabled: Bool, userId: String?) async throws {
        let id = try await userIdOrActive(userId)

        if isEnabled {
            // Capture the session key before persisting the opt-in preference so a failure here
            // (e.g. a user-presence prompt cancellation) leaves the preference untouched instead
            // of recording an opt-in the user was told failed.
            try await captureUserSessionKeyIfAllowed(userId: id, isUserOptedIn: true)
            try await keychainService.setUserAuthKey(
                for: .userSessionKeySharingEnabled(userId: id),
                value: "true",
            )
        } else {
            // Delete the shared key before persisting the opt-out so a failed delete fails closed:
            // the preference stays "true" and the error surfaces instead of leaving the key live
            // while the toggle reads off.
            try await keychainService.deleteUserAuthKey(for: .userSessionKey(userId: id))
            try await keychainService.setUserAuthKey(
                for: .userSessionKeySharingEnabled(userId: id),
                value: "false",
            )
        }
    }

    func setVaultTimeout(value newValue: SessionTimeoutValue, userId: String?) async throws {
        // Ensure we have a user id.
        let id = try await userIdOrActive(userId)
        let currentValue = try? await vaultTimeoutService.sessionTimeoutValue(userId: id)
        // Set or delete the never lock key according to the current and new values.
        if case .never = newValue {
            try await keychainService.setUserAuthKey(
                for: .neverLock(userId: id),
                value: clientService.crypto().getUserEncryptionKey(),
            )
        } else if currentValue == .never {
            // If there is a key, delete. If not, no worries.
            try? await keychainService.deleteUserAuthKey(
                for: .neverLock(userId: id),
            )
        }

        // Delete the session key when switching to a timeout that excludes it.
        if !newValue.allowsUserSessionKeySharing {
            do {
                try await keychainService.deleteUserAuthKey(for: .userSessionKey(userId: id))
            } catch {
                errorReporter.log(error: error)
            }
        }

        // Then configure the vault timeout service with the correct value.
        try await vaultTimeoutService.setVaultTimeout(
            value: newValue,
            userId: id,
        )

        // Write the session key back when switching from a timeout that excludes it to one that
        // allows sharing while the vault is already unlocked, gated on the user's opt-in
        // preference via `captureUserSessionKeyIfAllowed(userId:)`. If the current value already
        // allows sharing, the key is already on the keychain and doesn't need to be written (and
        // re-prompted for, since the item requires user presence) again. This must run after
        // `vaultTimeoutService.setVaultTimeout` above, since `captureUserSessionKeyIfAllowed`
        // reads the timeout value back from `vaultTimeoutService`.
        if newValue.allowsUserSessionKeySharing, currentValue?.allowsUserSessionKeySharing != true {
            do {
                if try await !isLocked(userId: id) {
                    try await captureUserSessionKeyIfAllowed(userId: id)
                }
            } catch {
                errorReporter.log(error: error)
            }
        }
    }

    func startObservingUserSessionKeyFeatureFlag() {
        let configService = configService
        configSubscriptionTask = Task { [weak self] in
            for await metaConfig in await configService.configPublisher() {
                guard let self,
                      let metaConfig,
                      !metaConfig.isPreAuth,
                      let userId = metaConfig.userId else { continue }
                let flagKey = FeatureFlag.enableUserSessionKeySharing.rawValue
                let newValue = metaConfig.serverConfig?.featureStates[flagKey]?.boolValue ?? false
                let previousValue = lastKnownUserSessionKeyFlagValues[userId]
                lastKnownUserSessionKeyFlagValues[userId] = newValue
                // Fire when the flag is OFF and the previous value was either nil (unknown after a
                // kill/relaunch — treat conservatively) or true (just flipped OFF). Deleting a
                // non-existent Keychain item is a safe no-op.
                guard newValue == false, previousValue != false else { continue }
                await removeUserSessionKeys(forAccountsOnSameServerAs: userId)
            }
        }
    }

    func unlockVaultFromLoginWithDevice(privateKey: String, key: String) async throws {
        try await unlockVault(
            method: .authRequest(
                requestPrivateKey: privateKey,
                method: .userKey(protectedUserKey: key),
            ),
        )

        // Remove admin pending login request if exists
        try await authService.setPendingAdminLoginRequest(nil, userId: nil)
    }

    func unlockVaultWithBiometrics() async throws {
        let decryptedUserKey = try await biometricsRepository.getUserAuthKey()
        try await unlockVault(method: .decryptedKey(decryptedUserKey: decryptedUserKey))
    }

    func unlockVaultWithDeviceKey() async throws {
        let id = try await stateService.getActiveAccountId()
        let decryptionOption = try await stateService.getActiveAccount().profile.userDecryptionOptions

        guard let deviceKey = try await keychainService.getDeviceKey(userId: id) else {
            throw AuthError.missingDeviceKey
        }

        guard let protectedDevicePrivateKey = decryptionOption?.trustedDeviceOption?.encryptedPrivateKey,
              let deviceProtectedUserKey = decryptionOption?.trustedDeviceOption?.encryptedUserKey else {
            throw AuthError.missingUserDecryptionOptions
        }

        try await unlockVault(method: .deviceKey(
            deviceKey: deviceKey,
            protectedDevicePrivateKey: protectedDevicePrivateKey,
            deviceProtectedUserKey: deviceProtectedUserKey,
        ))
    }

    func unlockVaultWithKeyConnectorKey(
        keyConnectorKeyWrappedUserKey: String,
        keyConnectorURL: URL,
    ) async throws {
        try await unlockVault(method: .keyConnectorUrl(
            url: keyConnectorURL.absoluteString,
            keyConnectorKeyWrappedUserKey: keyConnectorKeyWrappedUserKey,
        ))
    }

    func unlockVaultWithNeverlockKey() async throws {
        let id = try await stateService.getActiveAccountId()
        let key = BitwardenKeychainItem.neverLock(userId: id)
        let neverlockKey = try await keychainService.getUserAuthKeyValue(for: key)
        try await unlockVault(method: .decryptedKey(decryptedUserKey: neverlockKey), hadUserInteraction: false)
    }

    func unlockVaultWithPassword(password: String) async throws {
        var account = try await stateService.getActiveAccount()

        if account.profile.userDecryptionOptions?.masterPasswordUnlock == nil {
            // masterPasswordUnlock can be missing if the account data was stored before the server
            // added it. Force a sync to refresh it.
            // TODO: PM-37535 Investigate if this check is still needed.
            try await syncService.fetchSync(forceSync: true)
            account = try await stateService.getActiveAccount()
        }

        guard let masterPasswordUnlock = account.profile.userDecryptionOptions?.masterPasswordUnlock else {
            throw AuthError.missingMasterPasswordUnlockData
        }

        let unlockMethod: InitUserCryptoMethod = .masterPasswordUnlock(
            password: password,
            masterPasswordUnlock: MasterPasswordUnlockData(responseModel: masterPasswordUnlock),
        )
        try await unlockVault(method: unlockMethod)

        let hashedPassword = try await authService.hashPassword(
            password: password,
            purpose: .localAuthorization,
        )
        try await stateService.setMasterPasswordHash(hashedPassword)
        await updateKdfToMinimumsIfNeeded(password: password)

        do {
            try await authService.checkMasterPasswordPolicyAfterUnlock(
                email: account.profile.email,
                masterPassword: password,
            )
        } catch {
            // Don't let a policy-check failure block an unlock that already succeeded.
            errorReporter.log(error: error)
        }
    }

    func unlockVaultWithPIN(pin: String) async throws {
        if let pinProtectedUserKeyEnvelope = try await stateService.pinProtectedUserKeyEnvelope() {
            if await configService.getFeatureFlag(.sdkManagedPinUnlock) {
                try await unlockVault(method: .pinState(pin: pin))
            } else {
                try await unlockVault(
                    method: .pinEnvelope(
                        pin: pin,
                        pinProtectedUserKeyEnvelope: pinProtectedUserKeyEnvelope,
                    ),
                )
            }
            return
        }

        // This is needed to support unlocking with a legacy pin protected user key, regardless of
        // the SDK-managed flag — the SDK state bridge only ever exposes the envelope slots, never
        // this legacy key. Once the vault is unlocked, `configurePinUnlockIfNeeded` migrates it to
        // a pin protected user key envelope, which brings the SDK-managed path in sync too since
        // migration writes to the same shared storage slot the bridge reads.
        guard let pinProtectedUserKey = try await stateService.pinProtectedUserKey() else {
            throw StateServiceError.noPinProtectedUserKey
        }
        try await unlockVault(method: .pin(pin: pin, pinProtectedUserKey: pinProtectedUserKey))
    }

    func unlockVaultWithSessionKey() async throws -> Bool {
        guard await configService.getFeatureFlag(.enableUserSessionKeySharing) else {
            return false
        }

        let id = try await stateService.getActiveAccountId()

        // Don't rely on callers having purged expired keys: the account's timeout may have elapsed
        // or been changed to a value that doesn't allow sharing (e.g. by a policy).
        guard try await vaultTimeoutService.sessionTimeoutValue(userId: id).allowsUserSessionKeySharing,
              try await !vaultTimeoutService.hasPassedSessionTimeout(userId: id) else {
            try? await keychainService.deleteUserAuthKey(for: .userSessionKey(userId: id))
            return false
        }

        do {
            let sessionKey = try await keychainService.getUserAuthKeyValue(for: .userSessionKey(userId: id))
            do {
                try await unlockVault(
                    method: .decryptedKey(decryptedUserKey: sessionKey),
                    hadUserInteraction: false,
                    shouldStoreUserSessionKey: false,
                )
            } catch {
                try? await keychainService.deleteUserAuthKey(for: .userSessionKey(userId: id))
                throw error
            }
            return true
        } catch KeychainServiceError.osStatusError(errSecItemNotFound), KeychainServiceError.keyNotFound {
            return false
        }
    }

    func validatePassword(_ password: String) async throws -> Bool {
        if let passwordHash = try await stateService.getMasterPasswordHash() {
            return try await clientService.auth().validatePassword(password: password, passwordHash: passwordHash)
        } else {
            let account = try await stateService.getActiveAccount()
            guard let encUserKey = account.profile.userDecryptionOptions?
                .masterPasswordUnlock?.masterKeyEncryptedUserKey
            else {
                throw AuthError.missingMasterPasswordUnlockData
            }
            do {
                let passwordHash = try await clientService.auth().validatePasswordUserKey(
                    password: password,
                    encryptedUserKey: encUserKey,
                )
                try await stateService.setMasterPasswordHash(passwordHash)
                return true
            } catch {
                Logger.application.log("Error validating password user key: \(error)")
                return false
            }
        }
    }

    func validatePin(pin: String) async throws -> Bool {
        guard await configService.getFeatureFlag(.sdkManagedPinUnlock) else {
            guard let pinProtectedUserKeyEnvelope = try await stateService.pinProtectedUserKeyEnvelope() else {
                return false
            }

            return try await clientService.auth().validatePinProtectedUserKeyEnvelope(
                pin: pin,
                pinProtectedUserKeyEnvelope: pinProtectedUserKeyEnvelope,
            )
        }

        return try await clientService.userCryptoManagement().pinSettings().validatePin(pin: pin)
    }

    func verifyOtp(_ otp: String) async throws {
        try await accountAPIService.verifyOtp(otp)
    }

    // MARK: Private

    /// Captures the given user's session key into `.userSessionKey` if the server feature flag,
    /// the user's opt-in preference, and the current vault timeout value all allow it.
    ///
    /// - Parameters:
    ///   - userId: The user ID whose session key should be captured.
    ///   - isUserOptedIn: The opt-in preference to gate on. Pass `nil` (default) to read the
    ///     currently persisted preference from the keychain; pass an explicit value when the
    ///     preference hasn't been persisted yet, e.g. while `setUserSessionKeySharingEnabled(_:userId:)`
    ///     is still deciding whether to persist it.
    ///
    private func captureUserSessionKeyIfAllowed(userId: String, isUserOptedIn: Bool? = nil) async throws {
        let isFeatureEnabled: Bool = await configService.getFeatureFlag(.enableUserSessionKeySharing)
        let isOptedIn = if let isUserOptedIn {
            isUserOptedIn
        } else {
            try await isUserSessionKeySharingEnabled(userId: userId)
        }
        let timeoutValue = try await vaultTimeoutService.sessionTimeoutValue(userId: userId)
        guard isFeatureEnabled, isOptedIn, timeoutValue.allowsUserSessionKeySharing else { return }
        try await keychainService.setUserAuthKey(
            for: .userSessionKey(userId: userId),
            value: clientService.crypto(for: userId).getUserEncryptionKey(),
        )
    }

    /// Clears the pins stored on device and in memory for a user.
    ///
    /// - Parameter userId: The user ID of the user whose pins should be cleared. Defaults to the
    ///     active user if `nil`.
    ///
    private func clearPins(userId: String?) async throws {
        guard await configService.getFeatureFlag(.sdkManagedPinUnlock) else {
            try await stateService.clearPins(userId: userId)
            return
        }

        try await clientService.userCryptoManagement(for: userId).pinSettings().unsetPin()
    }

    /// A helper function to convert state service `Account`s to `ProfileSwitcherItem`s.
    ///
    /// - Returns: A list of available accounts as `[ProfileSwitcherItem]`.
    ///
    private func getAccounts() async throws -> [ProfileSwitcherItem] {
        let accounts = try await stateService.getAccounts()
        return await accounts.asyncMap { account in
            await profileItem(from: account)
        }
    }

    /// A helper function to convert the state service active `Account` to a `ProfileSwitcherItem`.
    ///
    /// - Returns: The active account as a `ProfileSwitcherItem`.
    ///
    private func getActiveAccount() async throws -> ProfileSwitcherItem {
        let active = try await stateService.getActiveAccount()
        return await profileItem(from: active)
    }

    /// A function to convert an `Account` to a `ProfileSwitcherItem`
    ///
    ///   - Parameter account: The account to convert.
    ///   - Returns: The `ProfileSwitcherItem` representing the account.
    ///
    private func profileItem(from account: Account) async -> ProfileSwitcherItem {
        let isLocked = await (try? isLocked(userId: account.profile.userId)) ?? true
        let isAuthenticated = await (try? stateService.isAuthenticated(userId: account.profile.userId)) == true
        let vaultTimeout = try? await userSessionStateService.getVaultTimeout(userId: account.profile.userId)
        let hasNeverLock = vaultTimeout == .never
        let isManuallyLocked = await (try? stateService.getManuallyLockedAccount(
            userId: account.profile.userId,
        )) == true
        let unlockedOnNeverLock = hasNeverLock && !isManuallyLocked
        let displayAsUnlocked = !isLocked || unlockedOnNeverLock

        let color = if let avatarColor = account.profile.avatarColor {
            Color(hex: avatarColor)
        } else {
            account.profile.userId.hashColor
        }

        let canBeLocked = await canBeLocked(userId: account.profile.userId)

        return ProfileSwitcherItem(
            canBeLocked: canBeLocked,
            color: color,
            email: account.profile.email,
            isLoggedOut: !isAuthenticated,
            isUnlocked: displayAsUnlocked,
            userId: account.profile.userId,
            userInitials: account.initials(),
            webVault: account.settings.environmentUrls?.webVaultHost ?? "",
        )
    }

    /// Deletes the `.userSessionKey` Keychain item for every account whose `environmentUrls`
    /// matches the given user's server.
    ///
    /// - Parameter userId: The user ID whose server determines which accounts are affected.
    ///
    private func removeUserSessionKeys(forAccountsOnSameServerAs userId: String) async {
        do {
            let targetUrls = try await stateService.getEnvironmentURLs(userId: userId)
            let accounts = try await stateService.getAccounts()
            for account in accounts {
                guard account.settings.environmentUrls == targetUrls else { continue }
                try? await keychainService.deleteUserAuthKey(
                    for: .userSessionKey(userId: account.profile.userId),
                )
            }
        } catch {
            errorReporter.log(error: error)
        }
    }

    /// Attempts to unlock the vault with a given method.
    ///
    /// - Parameters:
    ///   - method: The unlocking `InitUserCryptoMethod` method
    ///   - hadUserInteraction: If the user interacted with the app to unlock the vault
    ///   or was unlocked using the never lock key.
    ///   - shouldStoreUserSessionKey: Whether to store the `.userSessionKey` Keychain item after
    ///   unlocking. Pass `false` when unlocking with the session key itself, since the item already
    ///   holds the same key and re-writing it would trigger a redundant Face ID/Touch ID prompt
    ///   (the item requires user presence for both reads and writes).
    ///
    private func unlockVault(
        method: InitUserCryptoMethod,
        hadUserInteraction: Bool = true,
        shouldStoreUserSessionKey: Bool = true,
    ) async throws {
        let account = try await stateService.getActiveAccount()
        let cryptographicState = try await stateService.getAccountCryptographicState()
        let upgradeToken = await stateService.getV2UpgradeToken(userId: account.profile.userId)

        try await clientService.crypto().initializeUserCrypto(
            account: account,
            cryptographicState: cryptographicState,
            method: method,
            upgradeToken: upgradeToken,
        )

        await flightRecorder.log("[Auth] Vault unlocked, method: \(method.methodType)")

        try await configurePinUnlockIfNeeded(method: method)

        _ = try await trustDeviceService.trustDeviceIfNeeded()
        try await vaultTimeoutService.unlockVault(
            userId: account.profile.userId,
            hadUserInteraction: hadUserInteraction,
        )
        try await organizationService.initializeOrganizationCrypto()
        do {
            try await stateService.setManuallyLockedAccount(false, userId: account.profile.userId)
        } catch {
            errorReporter.log(error: error)
        }
        if shouldStoreUserSessionKey {
            do {
                try await captureUserSessionKeyIfAllowed(userId: account.profile.userId)
            } catch {
                errorReporter.log(error: error)
            }
        }
        await configureBiometricUnlockIfNeeded()
    }

    /// Updates the user's KDF settings to the minimums.
    ///
    /// - Parameter password: The user's master password.
    ///
    private func updateKdfToMinimumsIfNeeded(password: String) async {
        do {
            try await changeKdfService.updateKdfToMinimumsIfNeeded(password: password)
        } catch {
            // If an error occurs, log the error. Don't throw since that would block the vault from
            // unlocking.
            errorReporter.log(error: error)
        }
    }

    func updateMasterPassword(
        currentPassword: String,
        newPassword: String,
        passwordHint: String,
        reason: ForcePasswordResetReason,
    ) async throws {
        let account = try await stateService.getActiveAccount()
        guard let masterPasswordUnlock = account.profile.userDecryptionOptions?.masterPasswordUnlock else {
            throw AuthError.missingMasterPasswordUnlockData
        }
        let updatePasswordResponse = try await clientService.crypto().makeUpdatePassword(newPassword: newPassword)

        let masterPasswordHash = try await clientService.auth().hashPassword(
            email: masterPasswordUnlock.salt,
            password: currentPassword,
            kdfParams: masterPasswordUnlock.kdf.sdkKdf,
            purpose: .serverAuthorization,
        )

        let authenticationData = MasterPasswordAuthenticationDataRequestModel(
            kdf: masterPasswordUnlock.kdf,
            masterPasswordAuthenticationHash: updatePasswordResponse.passwordHash,
            salt: masterPasswordUnlock.salt,
        )
        let unlockData = MasterPasswordUnlockDataRequestModel(
            kdf: masterPasswordUnlock.kdf,
            masterKeyWrappedUserKey: updatePasswordResponse.newKey,
            salt: masterPasswordUnlock.salt,
        )

        switch reason {
        case .adminForcePasswordReset:
            try await accountAPIService.updateTempPassword(
                UpdateTempPasswordRequestModel(
                    authenticationData: authenticationData,
                    masterPasswordHint: passwordHint,
                    unlockData: unlockData,
                ),
            )
        case .weakMasterPasswordOnLogin:
            try await accountAPIService.updatePassword(
                UpdatePasswordRequestModel(
                    authenticationData: authenticationData,
                    masterPasswordHash: masterPasswordHash,
                    masterPasswordHint: passwordHint,
                    unlockData: unlockData,
                ),
            )
        }

        try await stateService.setAccountMasterPasswordUnlock(
            MasterPasswordUnlockResponseModel(
                kdf: masterPasswordUnlock.kdf,
                masterKeyEncryptedUserKey: updatePasswordResponse.newKey,
                salt: masterPasswordUnlock.salt,
            ),
        )
        try await stateService.setMasterPasswordHash(updatePasswordResponse.passwordHash)
        try await stateService.setForcePasswordResetReason(nil)
    }

    /// Returns the provided user ID if it exists, otherwise fetches the active account's ID.
    ///
    /// - Parameter maybeId: The optional user ID to check.
    /// - Returns: The user ID if provided, otherwise the active account's ID.
    /// - Throws: An error if fetching the active account ID fails.
    ///
    private func userIdOrActive(_ maybeId: String?) async throws -> String {
        if let maybeId { return maybeId }
        return try await stateService.getActiveAccountId()
    }

    /// Restores the biometric unlock keychain entry after a vault unlock when the
    /// biometric preference is enabled. The preference survives logout but the keychain entry
    /// is cleared; this rewrites the key so biometric unlock works without re-enabling in settings.
    ///
    private func configureBiometricUnlockIfNeeded() async {
        do {
            guard try await biometricsRepository.getBiometricUnlockStatus().isEnabled else { return }
            guard await !biometricsRepository.hasBiometricUnlockKey() else { return }
            let authKey = try await clientService.crypto().getUserEncryptionKey()
            try await biometricsRepository.restoreBiometricUnlockKey(authKey: authKey)
        } catch BiometricsServiceError.biometryLocked {
            // Lockout is a transient state; do nothing and let the user retry later.
        } catch {
            errorReporter.log(error: error)
        }
    }

    /// Configures PIN unlock if the user requires master password or biometrics after an app restart.
    ///
    /// - Parameter method: The unlocking `InitUserCryptoMethod` method.
    ///
    private func configurePinUnlockIfNeeded(method: InitUserCryptoMethod) async throws {
        guard let encryptedPin = try await stateService.getEncryptedPin(),
              let enrollPinResponse = try await enrollPinWithErrorHandling(encryptedPin: encryptedPin)
        else {
            return
        }

        // `pinProtectedUserKey` is a legacy PIN-protected user key or
        // in-memory PIN-protected user key envelope (MP required after restart).
        let pinProtectedUserKey = try await stateService.pinProtectedUserKey()
        // Master password is required after restart if there's no stored PIN-protected user key
        // envelope or legacy PIN-protected user key.
        let pinUnlockRequiresPasswordAfterRestart = try await stateService.pinUnlockRequiresPasswordAfterRestart()

        if pinProtectedUserKey != nil, !pinUnlockRequiresPasswordAfterRestart {
            // The stored PIN-protected user key needs to be migrated to a PIN-protected user key envelope.
            try await stateService.setPinKeys(
                enrollPinResponse: enrollPinResponse,
                requirePasswordAfterRestart: pinUnlockRequiresPasswordAfterRestart,
            )
            await flightRecorder.log("[Auth] Migrated from legacy PIN to PIN-protected user key envelope")
        } else if pinProtectedUserKey == nil, pinUnlockRequiresPasswordAfterRestart {
            // If the user has a PIN (encryptedPin), but requires master password after restart, set
            // the PIN-protected user key in memory for future unlocks prior to app restart.
            try await stateService.setPinProtectedUserKeyToMemory(enrollPinResponse.pinProtectedUserKeyEnvelope)
            await flightRecorder.log("[Auth] Set PIN-protected user key in memory")
        }
    }

    /// Attempts to enroll a PIN with error handling for key rotation scenarios.
    ///
    /// This method wraps the SDK's `enrollPinWithEncryptedPin` call and handles errors that occur when
    /// the user's encryption key has been rotated, making the existing PIN keys invalid. If enrollment
    /// fails, the PIN keys are cleared to maintain a consistent state.
    ///
    /// - Parameter encryptedPin: The encrypted PIN to enroll.
    /// - Returns: The `EnrollPinResponse` if enrollment succeeds, or `nil` if it fails (allowing the
    ///   unlock process to continue without erroring).
    /// - Throws: An error if clearing the PIN keys fails.
    ///
    private func enrollPinWithErrorHandling(encryptedPin: String) async throws -> EnrollPinResponse? {
        do {
            return try await clientService.crypto().enrollPinWithEncryptedPin(encryptedPin: encryptedPin)
        } catch {
            await flightRecorder.log("[Auth] enrollPinWithEncryptedPin failed: \(error), clearing existing PIN keys")
            // If `enrollPinWithEncryptedPin` fails, the user's key was likely rotated and the
            // existing PIN keys need to be removed since they are no longer valid.
            // Note: We handle all errors broadly here because the SDK doesn't provide specific
            // error types to distinguish key rotation failures from other errors. Clearing the
            // PIN keys on any error is the safest approach to maintain data consistency.
            if await configService.getFeatureFlag(.sdkManagedPinUnlock) {
                // Unsetting the SDK-managed PIN is best-effort: any failure is logged rather than
                // thrown, since throwing would abort the in-progress unlock after
                // `initializeUserCrypto` already succeeded.
                do {
                    try await clientService.userCryptoManagement().pinSettings().unsetPin()
                } catch {
                    errorReporter.log(error: error)
                }
            } else {
                try await stateService.clearPins()
            }
            // Return `nil` instead of throwing to avoid erroring out of the unlock process.
            return nil
        }
    }
}
