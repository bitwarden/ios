import BitwardenKit
import BitwardenSdk

// MARK: - DefaultItemOwnershipDefaults

/// Shared helper for reading, validating, and resetting client-local default item ownership
/// preferences across settings, add-item, and headless AutoFill flows.
struct DefaultItemOwnershipDefaults {
    // MARK: Types

    /// Persisted default item preferences and post-login sync state for the active account.
    struct Preferences: Equatable, Sendable {
        /// Whether the active account has completed an initial sync after login.
        let hasSynced: Bool

        /// The saved default collection ID, if any.
        let savedCollectionId: String?

        /// The saved default organization ID, if any.
        let savedOrgId: String?
    }

    // MARK: Properties

    /// The service storing client-local default item organization and collection preferences.
    private let defaultItemOwnershipStateService: DefaultItemOwnershipStateService

    /// The error reporter used to log unexpected preference read or reset failures.
    private let errorReporter: ErrorReporter

    /// The state service queried for post-login sync status.
    private let stateService: StateService

    // MARK: Initialization

    /// Initializes a new `DefaultItemOwnershipDefaults`.
    ///
    /// - Parameters:
    ///   - defaultItemOwnershipStateService: The service storing default item preferences.
    ///   - errorReporter: The error reporter used to log unexpected failures.
    ///   - stateService: The state service queried for post-login sync status.
    ///
    init(
        defaultItemOwnershipStateService: DefaultItemOwnershipStateService,
        errorReporter: ErrorReporter,
        stateService: StateService,
    ) {
        self.defaultItemOwnershipStateService = defaultItemOwnershipStateService
        self.errorReporter = errorReporter
        self.stateService = stateService
    }

    // MARK: Type Methods

    /// Returns the eligible organization owner given a validated saved org ID and any active
    /// `.personalOwnership` policy organizations.
    ///
    /// When personal ownership is disabled and at least one policy organization exists in
    /// `ownershipOptions`, selection is restricted to policy organizations.
    ///
    /// - Parameters:
    ///   - allowFirstOrgFallback: Whether to fall back to `ownershipOptions.first` when personal
    ///     ownership is disabled and no policy organization is present in `ownershipOptions`.
    ///   - ownershipOptions: The available confirmed, enabled organization options.
    ///   - policyOrgIds: Organization IDs applying the `.personalOwnership` policy to the user.
    ///   - savedOrgId: A validated default organization ID present in `ownershipOptions`, if any.
    /// - Returns: The selected organization owner, or `nil` when none applies.
    ///
    static func eligibleOrganizationOwner(
        allowFirstOrgFallback: Bool,
        in ownershipOptions: [CipherOwner],
        policyOrgIds: [String],
        savedOrgId: String?,
    ) -> CipherOwner? {
        let isPersonalOwnershipDisabled = !policyOrgIds.isEmpty
        let policyOwner = ownershipOptions.first { owner in
            guard let orgId = owner.organizationId else { return false }
            return policyOrgIds.contains(orgId)
        }

        if let savedOrgId,
           let savedOwner = ownershipOptions.first(where: { $0.organizationId == savedOrgId }),
           !isPersonalOwnershipDisabled || policyOwner == nil || policyOrgIds.contains(savedOrgId) {
            return savedOwner
        }

        guard isPersonalOwnershipDisabled else { return nil }
        return policyOwner ?? (allowFirstOrgFallback ? ownershipOptions.first : nil)
    }

    // MARK: Methods

    /// Loads the active account's persisted default item preferences and sync state, logging any
    /// unexpected errors (other than `StateServiceError.noActiveAccount`) via `errorReporter`.
    ///
    /// - Returns: The loaded preferences, defaulting unavailable values to `false`/`nil`.
    ///
    func loadPreferences() async -> Preferences {
        let hasSynced = await fetchHasSynced()
        let savedCollectionId = await fetchOptionalString {
            try await defaultItemOwnershipStateService.getDefaultItemCollectionId()
        }
        let savedOrgId = await fetchOptionalString {
            try await defaultItemOwnershipStateService.getDefaultItemOrganizationId()
        }
        return Preferences(
            hasSynced: hasSynced,
            savedCollectionId: savedCollectionId,
            savedOrgId: savedOrgId,
        )
    }

    /// Validates a saved default collection ID against `writableCollections` for `ownerOrgId`.
    ///
    /// Returns the collection ID only when `ownerOrgId == savedOrgId` and it exists in
    /// `writableCollections`. Clears the persisted collection ID only when `ownerOrgId == savedOrgId`,
    /// the collection is missing, and `preferences.hasSynced` is `true`.
    ///
    /// - Parameters:
    ///   - ownerOrgId: The organization ID being resolved.
    ///   - preferences: The loaded default item preferences and sync state.
    ///   - savedOrgId: The validated persisted default organization ID, if any.
    ///   - writableCollections: Writable collections belonging to `ownerOrgId`.
    /// - Returns: The validated collection ID for `ownerOrgId`, or `nil`.
    ///
    func resolveSavedCollectionId(
        ownerOrgId: String,
        preferences: Preferences,
        savedOrgId: String?,
        writableCollections: [CollectionView],
    ) async -> String? {
        guard let collectionId = preferences.savedCollectionId,
              ownerOrgId == savedOrgId else {
            return nil
        }
        if writableCollections.contains(where: { $0.id == collectionId }) {
            return collectionId
        }
        if preferences.hasSynced {
            do {
                try await defaultItemOwnershipStateService.setDefaultItemCollectionId(nil)
            } catch {
                errorReporter.log(error: error)
            }
        }
        return nil
    }

    /// Validates a saved default organization ID against `ownershipOptions`, clearing it (and its
    /// dependent collection ID) when missing after an initial post-login sync.
    ///
    /// - Parameters:
    ///   - savedOrgId: The persisted default organization ID, if any.
    ///   - hasSynced: Whether an initial post-login sync has completed.
    ///   - ownershipOptions: Available confirmed, enabled organization options.
    /// - Returns: The validated organization ID, or `nil`.
    ///
    func resolveSavedOrganizationId(
        _ savedOrgId: String?,
        hasSynced: Bool,
        in ownershipOptions: [CipherOwner],
    ) async -> String? {
        guard let orgId = savedOrgId else { return nil }
        if ownershipOptions.contains(where: { $0.organizationId == orgId }) {
            return orgId
        }
        if hasSynced {
            do {
                try await defaultItemOwnershipStateService.setDefaultItemOrganizationId(nil)
            } catch {
                errorReporter.log(error: error)
            }
        }
        return nil
    }

    // MARK: Private

    /// Fetches whether the active account has completed an initial sync after login, logging
    /// unexpected errors while ignoring `StateServiceError.noActiveAccount`.
    ///
    /// - Returns: `true` if initial sync has completed after login, otherwise `false`.
    ///
    private func fetchHasSynced() async -> Bool {
        do {
            return try await stateService.getHasPerformedSyncAfterLogin()
        } catch StateServiceError.noActiveAccount {
            return false
        } catch {
            errorReporter.log(error: error)
            return false
        }
    }

    /// Executes an optional string read, logging unexpected errors while ignoring
    /// `StateServiceError.noActiveAccount`.
    ///
    /// - Parameter operation: The async throwing read operation.
    /// - Returns: The fetched string value, or `nil` if unset or unavailable.
    ///
    private func fetchOptionalString(operation: () async throws -> String?) async -> String? {
        do {
            return try await operation()
        } catch StateServiceError.noActiveAccount {
            return nil
        } catch {
            errorReporter.log(error: error)
            return nil
        }
    }
}
