import BitwardenKit
import BitwardenSdk
import Combine
import Foundation

// MARK: - SyncService

/// A protocol for a service that manages syncing vault data with the API.
///
protocol SyncService: AnyObject {
    // MARK: Properties

    /// A delegate of the `SyncService` that is notified if a user's security stamp changes.
    var delegate: SyncServiceDelegate? { get set }

    // MARK: Methods

    /// Deletes the cipher specified in the notification data in local storage.
    ///
    /// - Parameter data: The notification data for the cipher delete action.
    ///
    func deleteCipher(data: SyncCipherNotification) async throws

    /// Deletes the folder specified in the notification data in local storage.
    ///
    /// - Parameter data: The notification data for the folder delete action.
    ///
    func deleteFolder(data: SyncFolderNotification) async throws

    /// Deletes the send specified in the notification data in local storage.
    ///
    /// - Parameter data: The notification data for the send delete action.
    ///
    func deleteSend(data: SyncSendNotification) async throws

    /// Performs an API request to sync the user's vault data.
    ///
    /// - Parameters:
    ///   - forceSync: Whether syncing should be forced, bypassing the account revision and
    ///     minimum sync interval checks.
    ///   - isPeriodic: Whether this is a periodic sync to take into consideration the minimum sync interval.
    func fetchSync(forceSync: Bool, isPeriodic: Bool) async throws

    /// Synchronizes the cipher specified in the notification data with the server.
    ///
    /// - Parameter data: The notification data for the cipher sync action.
    ///
    func fetchUpsertSyncCipher(data: SyncCipherNotification) async throws

    /// Synchronizes the folder specified in the notification data with the server.
    ///
    /// - Parameter data: The notification data for the folder sync action.
    ///
    func fetchUpsertSyncFolder(data: SyncFolderNotification) async throws

    /// Synchronizes the send specified in the notification data with the server.
    ///
    /// - Parameter data: The notification data for the send sync action.
    ///
    func fetchUpsertSyncSend(data: SyncSendNotification) async throws

    /// Does a given account need a sync?
    /// - Parameters:
    ///   - userId: The user id of the account
    ///   - onlyCheckLocalData: If `true` it will only check local data to establish whether sync is needed.
    ///   Otherwise, it can also perform requests to server to have additional data to check.
    ///
    /// - Returns: A bool indicating if the user needs a sync or not.
    func needsSync(for userId: String, onlyCheckLocalData: Bool) async throws -> Bool

    /// Checks if the user needs to migrate their personal vault items to an organization.
    ///
    /// The user needs to migrate if:
    /// - The feature flag is enabled
    /// - The user is a member of an organization with the Personal Ownership policy enabled
    /// - The user has one or more items in their personal vault (including deleted items)
    ///
    /// - Returns: The organization ID if migration is needed, or `nil` if not.
    ///
    func organizationIdRequiringVaultMigration() async throws -> String?

    /// A publisher for when a sync completes successfully.
    ///
    /// Emits after all sync data has been persisted.
    ///
    func syncCompletePublisher() -> AsyncPublisher<AnyPublisher<Void, Never>>
}

extension SyncService {
    /// Performs an API request to sync the user's vault data.
    ///
    /// - Parameters:
    ///   - forceSync: Whether syncing should be forced, bypassing the account revision and
    ///     minimum sync interval checks.
    func fetchSync(forceSync: Bool) async throws {
        try await fetchSync(forceSync: forceSync, isPeriodic: false)
    }
}

// MARK: - SyncServiceDelegate

/// A protocol for a delegate of a `SyncService` which is notified to handle actions that need to
/// be taken outside of the service layer.
///
protocol SyncServiceDelegate: AnyObject {
    /// The user needs to migrate their personal vault items to the organization.
    ///
    /// - Parameter organizationId: The organization ID that requires the vault migration.
    ///
    @MainActor
    func migrateVaultToMyItems(organizationId: String)

    /// Called when `fetchSync(forceSync:)` is completed successfully.
    ///
    /// - Parameter userId: The user ID of the account that was synced.
    ///
    func onFetchSyncSucceeded(userId: String) async

    /// The user needs to remove their master password so they can be migrated to use Key Connector.
    ///
    /// - Parameters:
    ///   - organizationName: The organization's name that requires Key Connector.
    ///   - organizationId: The organization's id that requires Key Connector.
    ///   - keyConnectorUrl: The organization's Key Connector domain.
    ///
    @MainActor
    func removeMasterPassword(organizationName: String, organizationId: String, keyConnectorUrl: String)

    /// The user's security stamp changed.
    ///
    /// - Parameter userId: The user ID of the user who's security stamp changed.
    ///
    func securityStampChanged(userId: String) async

    /// The user's profile changed and needs to set password.
    ///
    /// - Parameter orgIdentifier: The organization Identifier the user belongs to.
    ///
    func setMasterPassword(orgIdentifier: String) async
}

// MARK: - DefaultSyncService

/// A default implementation of a `SyncService` which manages syncing vault data with the API.
///
class DefaultSyncService: SyncService {
    // MARK: - PeriodicSyncTimeResult

    /// The result to use when checking whether sync should be done on periodic syncing.
    enum PeriodicSyncTimeResult {
        /// The flow should perform a sync.
        case shouldSync
        /// The flow should not perform a sync.
        case shouldNotSync
        /// The flow should perform further checks to see if sync should be done or not.
        case undefined
    }

    // MARK: Properties

    /// The services used by the application to make account related API requests.
    private let accountAPIService: AccountAPIService

    /// Helper to know about the app context.
    private let appContextHelper: AppContextHelper

    /// The service for managing the ciphers for the user.
    private let cipherService: CipherService

    /// The service that handles common client functionality such as encryption and decryption.
    private let clientService: ClientService

    /// The service for managing the collections for the user.
    private let collectionService: CollectionService

    /// The service to get server-specified configuration.
    private let configService: ConfigService

    /// The service used by the application to report non-fatal errors.
    private let errorReporter: ErrorReporter

    /// The repository used by the application to manage fill-assist data.
    private let fillAssistRepository: FillAssistRepository

    /// The service used by the application for recording temporary debug logs.
    private let flightRecorder: FlightRecorder

    /// The service for managing the folders for the user.
    private let folderService: FolderService

    /// The service used by the application to manage Key Connector.
    private let keyConnectorService: KeyConnectorService

    /// The service for managing the organizations for the user.
    private let organizationService: OrganizationService

    /// The service for managing the polices for the user.
    private let policyService: PolicyService

    /// The service for managing the sends for the user.
    private let sendService: SendService

    /// The service for managing the settings for the user.
    let settingsService: SettingsService

    /// The service used by the application to manage account state.
    private let stateService: StateService

    /// The API service used to perform sync API requests.
    private let syncAPIService: SyncAPIService

    /// The subject tracking when a sync completes successfully.
    private let syncCompleteSubject = CurrentValueSubject<Void, Never>(())

    /// A delegate of the `SyncService` that is notified if a user's security stamp changes.
    weak var delegate: SyncServiceDelegate?

    /// The time provider for this service.
    private let timeProvider: TimeProvider

    /// The service used by the application to manage user session state.
    private let userSessionStateService: UserSessionStateService

    /// The service used by the application to manage vault access.
    private let vaultTimeoutService: VaultTimeoutService

    // MARK: Initialization

    /// Initializes a `DefaultSyncService`.
    ///
    /// - Parameters:
    ///   - accountAPIService: The services used by the application to make account related API requests.
    ///   - appContextHelper: Helper to know about the app context.
    ///   - cipherService: The service for managing the ciphers for the user.
    ///   - clientService: The service that handles common client functionality such as encryption and decryption.
    ///   - collectionService: The service for managing the collections for the user.
    ///   - configService: The service to get server-specified configuration.
    ///   - errorReporter: The service used by the application to report non-fatal errors.
    ///   - flightRecorder: The service used by the application for recording temporary debug logs.
    ///   - folderService: The service for managing the folders for the user.
    ///   - keyConnectorService: The service used by the application to manage Key Connector.
    ///   - organizationService: The service for managing the organizations for the user.
    ///   - policyService: The service for managing the polices for the user.
    ///   - sendService: The service for managing the sends for the user.
    ///   - settingsService: The service for managing the organizations for the user.
    ///   - stateService: The service used by the application to manage account state.
    ///   - syncAPIService: The API service used to perform sync API requests.
    ///   - timeProvider: The time provider for this service.
    ///   - userSessionStateService: The service used by the application to manage user session state.
    ///   - vaultTimeoutService: The service used by the application to manage vault access.
    ///
    init(
        accountAPIService: AccountAPIService,
        appContextHelper: AppContextHelper,
        cipherService: CipherService,
        clientService: ClientService,
        collectionService: CollectionService,
        configService: ConfigService,
        errorReporter: ErrorReporter,
        fillAssistRepository: FillAssistRepository,
        flightRecorder: FlightRecorder,
        folderService: FolderService,
        keyConnectorService: KeyConnectorService,
        organizationService: OrganizationService,
        policyService: PolicyService,
        sendService: SendService,
        settingsService: SettingsService,
        stateService: StateService,
        syncAPIService: SyncAPIService,
        timeProvider: TimeProvider,
        userSessionStateService: UserSessionStateService,
        vaultTimeoutService: VaultTimeoutService,
    ) {
        self.accountAPIService = accountAPIService
        self.appContextHelper = appContextHelper
        self.cipherService = cipherService
        self.clientService = clientService
        self.collectionService = collectionService
        self.configService = configService
        self.errorReporter = errorReporter
        self.fillAssistRepository = fillAssistRepository
        self.flightRecorder = flightRecorder
        self.folderService = folderService
        self.keyConnectorService = keyConnectorService
        self.organizationService = organizationService
        self.policyService = policyService
        self.sendService = sendService
        self.settingsService = settingsService
        self.stateService = stateService
        self.syncAPIService = syncAPIService
        self.timeProvider = timeProvider
        self.userSessionStateService = userSessionStateService
        self.vaultTimeoutService = vaultTimeoutService
    }

    func needsSync(for userId: String, onlyCheckLocalData: Bool) async throws -> Bool {
        try await needsSync(
            forceSync: false,
            isPeriodic: onlyCheckLocalData,
            onlyCheckLocalData: onlyCheckLocalData,
            userId: userId,
        )
    }

    func organizationIdRequiringVaultMigration() async throws -> String? {
        guard let organizationId = await policyService.getEarliestOrganizationApplyingPolicy(.personalOwnership)
        else {
            return nil
        }

        guard try await cipherService.hasPersonalCiphers() else {
            return nil
        }

        return organizationId
    }

    func syncCompletePublisher() -> AsyncPublisher<AnyPublisher<Void, Never>> {
        syncCompleteSubject.eraseToAnyPublisher().values
    }

    // MARK: Private

    /// Checks if the user needs to migrate their personal vault items to an organization
    /// and notifies the delegate if migration is needed.
    ///
    private func checkUserNeedsVaultMigration() async throws {
        guard let organizationId = try await organizationIdRequiringVaultMigration() else { return }
        await delegate?.migrateVaultToMyItems(organizationId: organizationId)
    }

    /// Determine if a full sync is necessary.
    ///
    /// - Parameters:
    ///   - forceSync: Whether syncing should be forced, bypassing the account revision and minimum
    ///     sync interval checks.
    ///   - onlyCheckLocalData: If `true` it will only check local data to establish whether sync is needed.
    ///     Otherwise, it can also perform requests to server to have additional data to check.
    ///   - isPeriodic: If `true`then needs to check if the minimum sync interval has been reached to trigger a sync.
    ///   - userId: The user ID of the account to sync.
    /// - Returns: Whether a sync should be performed.
    ///
    private func needsSync(
        forceSync: Bool,
        isPeriodic: Bool = false,
        onlyCheckLocalData: Bool = false,
        userId: String,
    ) async throws -> Bool {
        guard !forceSync, let lastSyncTime = try await stateService.getLastSyncTime(userId: userId) else {
            return true
        }

        if try await keyConnectorService.userNeedsMigration() {
            return true
        }

        if isPeriodic {
            let shouldSyncResult = try await shouldSyncBasedOnPeriodicSyncTime(
                lastSyncTime: lastSyncTime,
                userId: userId,
            )
            switch shouldSyncResult {
            case .shouldSync:
                return true
            case .shouldNotSync:
                return false
            default:
                break
            }
        }

        guard !onlyCheckLocalData else {
            return true
        }

        do {
            guard let accountRevisionDate = try await accountAPIService.accountRevisionDate()
            else { return true }

            if lastSyncTime < accountRevisionDate {
                return true
            } else {
                // No updates to the account since the last sync. Update the last sync time but
                // don't do a full sync.
                try await stateService.setLastSyncTime(
                    timeProvider.presentTime,
                    userId: userId,
                )
                try await stateService.setLastSyncMonotonicTime(
                    timeProvider.monotonicTime,
                    userId: userId,
                )
                return false
            }
        } catch {
            return false
        }
    }

    /// Whether sync should be done based on periodic sync time conditions.
    /// This checks minimum sync interval using monotonic time for tamper-resistance, if possible.
    /// - Parameters:
    ///   - lastSyncTime: The last sync wall-clock time.
    ///   - userId: The user ID to check whether sync is needed.
    /// - Returns: A `PeriodicSyncTimeResult` to determine whether sync should be done, or not, or further checks
    /// are necessary to determine that.
    private func shouldSyncBasedOnPeriodicSyncTime(
        lastSyncTime: Date,
        userId: String,
    ) async throws -> PeriodicSyncTimeResult {
        let lastSyncMonotonic = try await stateService.getLastSyncMonotonicTime(userId: userId)

        // Migration fallback: use wall-clock if monotonic time not available
        guard let lastSyncMonotonic else {
            if lastSyncTime.addingTimeInterval(Constants.minimumSyncInterval) >= timeProvider.presentTime {
                return .shouldNotSync
            }
            return .undefined
        }

        let result = timeProvider.calculateTamperResistantElapsedTime(
            lastMonotonicTime: lastSyncMonotonic,
            lastWallClockTime: lastSyncTime,
            divergenceThreshold: 15.0,
        )

        // Force sync if tampering detected (reboot or clock manipulation)
        if result.tamperingDetected {
            return .shouldSync
        }

        // Check if minimum interval has passed (use effective elapsed time)
        if result.effectiveElapsed < Constants.minimumSyncInterval {
            return .shouldNotSync
        }

        return .undefined
    }
}

extension DefaultSyncService {
    func fetchSync(forceSync: Bool, isPeriodic: Bool) async throws {
        let account = try await stateService.getActiveAccount()
        let userId = account.profile.userId

        await fillAssistRepository.syncRules()

        guard try await needsSync(forceSync: forceSync, isPeriodic: isPeriodic, userId: userId) else {
            return
        }

        let response = try await syncAPIService.getSync()

        if let savedStamp = account.profile.stamp,
           let currentStamp = response.profile?.securityStamp,
           savedStamp != currentStamp {
            await delegate?.securityStampChanged(userId: userId)
            return
        }

        if let effectiveOrganizations = response.profile?.effectiveOrganizations {
            if await !vaultTimeoutService.isLocked(userId: userId) {
                try await organizationService.initializeOrganizationCrypto(
                    organizations: effectiveOrganizations.compactMap(Organization.init),
                )
            }
            try await organizationService.replaceOrganizations(effectiveOrganizations, userId: userId)
            try await checkTdeUserNeedsToSetPassword(account, effectiveOrganizations)
        }

        if let profile = response.profile {
            try await onProfileSynced(profile, userId: userId)
        }
        try await onUserCryptoSynced(response, userId: userId)

        try await cipherService.replaceCiphers(response.ciphers, userId: userId)
        try await collectionService.replaceCollections(response.collections, userId: userId)
        try await folderService.replaceFolders(response.folders, userId: userId)
        try await sendService.replaceSends(response.sends, userId: userId)
        try await settingsService.replaceEquivalentDomains(response.domains, userId: userId)
        try await policyService.replacePolicies(response.effectivePolicies, userId: userId)
        try await stateService.setLastSyncTime(timeProvider.presentTime, userId: userId)
        try await stateService.setLastSyncMonotonicTime(timeProvider.monotonicTime, userId: userId)
        try await checkVaultTimeoutPolicy()
        try await checkUserNeedsVaultMigration()

        if try await keyConnectorService.userNeedsMigration(),
           let organization = try await keyConnectorService.getManagingOrganization(),
           let keyConnectorUrl = organization.keyConnectorUrl {
            await delegate?.removeMasterPassword(
                organizationName: organization.name,
                organizationId: organization.id,
                keyConnectorUrl: keyConnectorUrl,
            )
        }

        await delegate?.onFetchSyncSucceeded(userId: userId)
        syncCompleteSubject.send(())
    }

    func deleteCipher(data: SyncCipherNotification) async throws {
        let userId = try await stateService.getActiveAccountId()
        guard userId == data.userId else { return }

        try await cipherService.deleteCipherWithLocalStorage(id: data.id)
    }

    func deleteFolder(data: SyncFolderNotification) async throws {
        let userId = try await stateService.getActiveAccountId()
        guard userId == data.userId else { return }

        try await folderService.deleteFolderWithLocalStorage(id: data.id)

        let updatedCiphers = try await cipherService.fetchAllCiphers()
            .filter { $0.folderId == data.id }
            .map { $0.update(folderId: nil) }

        for cipher in updatedCiphers {
            try await cipherService.updateCipherWithLocalStorage(cipher)
        }
    }

    func deleteSend(data: SyncSendNotification) async throws {
        let userId = try await stateService.getActiveAccountId()
        guard userId == data.userId else { return }

        try await sendService.deleteSendWithLocalStorage(id: data.id)
    }

    func fetchUpsertSyncCipher(data: SyncCipherNotification) async throws {
        let userId = try await stateService.getActiveAccountId()
        guard userId == data.userId else { return }

        // If the local data is more recent than the notification, skip the sync.
        let localCipher = try await cipherService.fetchCipher(withId: data.id)
        if let localCipher, let revisionDate = data.revisionDate, localCipher.revisionDate >= revisionDate {
            return
        }

        if let collectionIds = data.collectionIds {
            let collectionsToUpdate = try await collectionService
                .fetchAllCollections(includeReadOnly: true)
                .filter { collection in
                    guard let id = collection.id else { return false }
                    return !collectionIds.contains(id)
                }
            if collectionsToUpdate.isEmpty {
                return
            }
        }

        do {
            try await cipherService.syncCipherWithServer(withId: data.id)
        } catch let error as URLError {
            if (error as NSError).code == 404 {
                // The cipher does not exist on the server, and should be removed from local
                // storage.
                try await cipherService.deleteCipherWithLocalStorage(id: data.id)
            }
        }
    }

    func fetchUpsertSyncFolder(data: SyncFolderNotification) async throws {
        let userId = try await stateService.getActiveAccountId()
        guard userId == data.userId else { return }

        // If the local data is more recent than the notification, skip the sync.
        let localFolder = try await folderService.fetchFolder(id: data.id)
        if let localFolder, let revisionDate = data.revisionDate, localFolder.revisionDate >= revisionDate {
            return
        }

        do {
            try await folderService.syncFolderWithServer(withId: data.id)
        } catch let error as URLError {
            if (error as NSError).code == 404 {
                try await folderService.deleteFolderWithServer(id: data.id)
            }
        }
    }

    func fetchUpsertSyncSend(data: SyncSendNotification) async throws {
        let userId = try await stateService.getActiveAccountId()
        guard userId == data.userId else { return }

        // If the local data is more recent than the notification, skip the sync.
        let localSend = try await sendService.fetchSend(id: data.id)
        if let localSend, let revisionDate = data.revisionDate, localSend.revisionDate >= revisionDate {
            return
        }

        do {
            try await sendService.syncSendWithServer(id: data.id)
        } catch let error as URLError {
            if (error as NSError).code == 404 {
                try await sendService.deleteSendWithLocalStorage(id: data.id)
            }
        }
    }

    // MARK: Private Methods

    /// Checks if the policy for a maximum vault timeout value is enabled.
    /// If it is, update the timeout values for the user.
    ///
    /// If the user's stored timeout value is greater than the policy's timeout value,
    /// update it to equal the policy's timeout value.
    ///
    /// Set the user's timeout action to equal the policy's regardless.
    ///
    private func checkVaultTimeoutPolicy() async throws {
        guard let timeoutPolicyValues = try await policyService.fetchTimeoutPolicyValues() else { return }

        let action = timeoutPolicyValues.timeoutAction
        let type = timeoutPolicyValues.timeoutType
        guard let value = timeoutPolicyValues.timeoutValue?.rawValue else { return }

        let timeoutAction = try await stateService.getTimeoutAction()
        let timeoutValue = try await userSessionStateService.getVaultTimeout()

        // For onAppRestart and never policy types, preserve the user's current timeout value
        // as these policy types don't restrict the value itself, only the behavior
        if type == SessionTimeoutType.onAppRestart || type == SessionTimeoutType.never {
            try await userSessionStateService.setVaultTimeout(timeoutValue)
        } else {
            // Only update the user's stored vault timeout value if
            // their stored timeout value is > the policy's timeout value.
            if timeoutValue.rawValue > value || timeoutValue.rawValue < 0 {
                try await userSessionStateService.setVaultTimeout(SessionTimeoutValue(rawValue: value))
            }
        }

        try await stateService.setTimeoutAction(action: action ?? timeoutAction)
    }

    /// Checks if TDE user needs to set a master password
    ///
    /// TDE users can only have one organization
    ///
    private func checkTdeUserNeedsToSetPassword(
        _ account: Account,
        _ organizations: [ProfileOrganizationResponseModel],
    ) async throws {
        if organizations.count == 1,
           organizations.contains(where: \.passwordRequired),
           let userOrgId = organizations.first?.identifier,
           account.profile.userDecryptionOptions?.trustedDeviceOption != nil,
           account.profile.userDecryptionOptions?.hasMasterPassword == false {
            await delegate?.setMasterPassword(orgIdentifier: userOrgId)
        }
    }

    /// Updates the necessary state when an account profile is synced.
    /// - Parameters:
    ///   - profile: Profile synced.
    ///   - userId: The user ID used for the sync.
    private func onProfileSynced(_ profile: ProfileResponseModel, userId: String) async throws {
        await stateService.updateProfile(from: profile, userId: userId)
        try await stateService.setUsesKeyConnector(profile.usesKeyConnector, userId: userId)
    }

    /// Updates the user's cryptographic state and decryption options when a sync completes.
    ///
    /// When the `sdkCryptoSyncHandler` feature flag is enabled, this data is passed to the SDK's
    /// crypto sync handler, which stores it and re-initializes the SDK's user crypto if needed.
    /// Otherwise, it's stored directly and the user crypto is re-initialized here if needed.
    ///
    /// - Parameters:
    ///   - response: The sync response.
    ///   - userId: The user ID used for the sync.
    ///
    private func onUserCryptoSynced(_ response: SyncResponseModel, userId: String) async throws {
        if await configService.getFeatureFlag(.sdkCryptoSyncHandler) {
            try await clientService.cryptoSyncHandler(for: userId).onSync(data: CryptoSyncData(responseModel: response))
            return
        }

        if let profile = response.profile,
           let cryptographicState = WrappedAccountCryptographicState(responseModel: profile) {
            try await stateService.setAccountCryptographicState(cryptographicState, userId: userId)
        }
        if let masterPasswordUnlock = response.userDecryption?.masterPasswordUnlock {
            await stateService.setAccountMasterPasswordUnlock(masterPasswordUnlock, userId: userId)
        }
        await stateService.setV2UpgradeToken(response.userDecryption?.v2UpgradeToken, userId: userId)
        await reinitUserCryptoIfNeeded(userId: userId)
    }

    /// Re-initializes the SDK's crypto with the newly synced cryptographic state if the user has a pending V2
    /// upgrade token and their vault is currently unlocked, e.g. after a no-logout key rotation. Without this, an
    /// unlocked SDK would continue decrypting with the old (V1) user key until the next full vault unlock.
    ///
    /// Errors are logged rather than thrown so a failed re-initialization doesn't block the rest of the sync. The
    /// next vault unlock initializes the SDK's crypto with the upgrade token, which recovers from this.
    ///
    /// - Parameter userId: The userId of the account whose crypto should be re-initialized.
    ///
    private func reinitUserCryptoIfNeeded(userId: String) async {
        guard await !vaultTimeoutService.isLocked(userId: userId),
              let upgradeToken = await stateService.getV2UpgradeToken(userId: userId)
        else { return }

        do {
            let cryptographicState = try await stateService.getAccountCryptographicState(userId: userId)
            try await clientService.crypto(for: userId).reinitUserCrypto(
                req: ReinitUserCryptoRequest(
                    accountCryptographicState: cryptographicState,
                    upgradeToken: upgradeToken,
                ),
            )
            await flightRecorder.log("[Auth] Re-initialized user crypto after sync with V2 upgrade token")
        } catch {
            errorReporter.log(error: error)
        }
    }
} // swiftlint:disable:this file_length
