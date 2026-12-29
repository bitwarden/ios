import BitwardenKit
import BitwardenResources
import BitwardenSdk

// MARK: - VaultSettingsProcessor

/// The processor used to manage state and handle actions for the `VaultSettingsView`.
///
final class VaultSettingsProcessor: StateProcessor<VaultSettingsState, VaultSettingsAction, VaultSettingsEffect> {
    // MARK: Types

    typealias Services = HasDefaultItemOwnershipStateService
        & HasEnvironmentService
        & HasErrorReporter
        & HasPolicyService
        & HasStateService
        & HasVaultRepository

    // MARK: Properties

    /// The coordinator used to manage navigation.
    private let coordinator: AnyCoordinator<SettingsRoute, SettingsEvent>

    /// Helper for loading, validating, and resetting persisted default item preferences.
    private let ownershipDefaults: DefaultItemOwnershipDefaults

    /// The latest queued persistence task so default setting writes execute in dispatch order.
    private(set) var persistenceTask: Task<Void, Never>?

    /// The services used by this processor.
    private let services: Services

    /// Counts user-initiated mutations so stale loads or rollbacks cannot overwrite newer picks.
    private var userMutationCount = 0

    // MARK: Initialization

    /// Initializes a new `VaultSettingsProcessor`.
    ///
    /// - Parameters:
    ///   - coordinator: The coordinator used to manage navigation.
    ///   - services: The services used by this processor.
    ///   - state: The initial state of the processor.
    ///
    init(
        coordinator: AnyCoordinator<SettingsRoute, SettingsEvent>,
        services: Services,
        state: VaultSettingsState,
    ) {
        self.coordinator = coordinator
        ownershipDefaults = DefaultItemOwnershipDefaults(
            defaultItemOwnershipStateService: services.defaultItemOwnershipStateService,
            errorReporter: services.errorReporter,
            stateService: services.stateService,
        )
        self.services = services
        super.init(state: state)
    }

    // MARK: Methods

    override func perform(_ effect: VaultSettingsEffect) async {
        switch effect {
        case .dismissImportLoginsActionCard:
            await dismissImportLoginsActionCard()
        case .loadData:
            await loadDefaultItemSettings()
        case .streamSettingsBadge:
            await streamSettingsBadge()
        }
    }

    override func receive(_ action: VaultSettingsAction) {
        switch action {
        case .clearUrl:
            state.url = nil
        case let .defaultCollectionChanged(newCollection):
            handleDefaultCollectionChanged(newCollection)
        case let .defaultOwnerChanged(newOwner):
            handleDefaultOwnerChanged(newOwner)
        case .exportVaultTapped:
            coordinator.navigate(to: .exportVault)
        case .foldersTapped:
            coordinator.navigate(to: .folders)
        case .importItemsTapped:
            coordinator.showAlert(.importItemsAlert(
                importUrl: services.environmentService.importItemsURL.absoluteString,
            ) {
                self.state.url = self.services.environmentService.importItemsURL
            })
        case .showImportLogins:
            coordinator.navigate(to: .importLogins)
        }
    }

    // MARK: Private

    /// Resolves and applies default owner and collection state from fetched repository data.
    ///
    /// - Parameters:
    ///   - mutationVersion: The mutation counter captured when loading began.
    ///   - organizations: Confirmed, enabled organization ownership options.
    ///   - policyOrgIds: Organization IDs applying the `.personalOwnership` policy to the user.
    ///   - preferences: Persisted default item preferences and sync state.
    ///   - writableCollections: Writable collections across all organizations.
    ///
    private func applyDefaultItemSettings(
        mutationVersion: Int,
        organizations: [CipherOwner],
        policyOrgIds: [String],
        preferences: DefaultItemOwnershipDefaults.Preferences,
        writableCollections: [CollectionView],
    ) async {
        let savedOrgId = preferences.savedOrgId.flatMap { orgId in
            organizations.contains(where: { $0.organizationId == orgId }) ? orgId : nil
        }
        let shouldResetOrg = preferences.savedOrgId != nil && savedOrgId == nil && preferences.hasSynced
        let ownerOptions = VaultSettingsState.ownerOptions(for: organizations, policyOrgIds: policyOrgIds)
        let selectedOwner = DefaultItemOwnershipDefaults.eligibleOrganizationOwner(
            allowFirstOrgFallback: true,
            in: organizations,
            policyOrgIds: policyOrgIds,
            savedOrgId: savedOrgId,
        ) ?? .personal(displayName: Localizations.myVault)
        let options = VaultSettingsState.collectionOptions(for: selectedOwner, in: writableCollections)
        let resolvedCollection = Self.resolveSelectedCollection(
            collectionOptions: options,
            for: selectedOwner,
            preferences: preferences,
            savedOrgId: savedOrgId,
            writableCollections: writableCollections,
        )

        guard userMutationCount == mutationVersion else { return }

        state.hasOrganizations = true
        state.defaultOwnerOptions = ownerOptions
        state.allWritableCollections = writableCollections
        state.defaultCollectionOptions = options
        state.selectedDefaultOwner = selectedOwner
        state.selectedDefaultCollection = resolvedCollection.option

        if shouldResetOrg {
            await enqueueStaleReset(mutationVersion: mutationVersion) { ownershipService in
                try await ownershipService.setDefaultItemOrganizationId(nil)
            }
        } else if resolvedCollection.shouldResetCollection {
            await enqueueStaleReset(mutationVersion: mutationVersion) { ownershipService in
                try await ownershipService.setDefaultItemCollectionId(nil)
            }
        }
    }

    /// Dismisses the import logins action card by marking the user's import logins progress complete.
    private func dismissImportLoginsActionCard() async {
        do {
            try await services.stateService.setAccountSetupImportLogins(.complete)
        } catch {
            services.errorReporter.log(error: error)
            coordinator.showAlert(.defaultAlert(error: error))
        }
    }

    /// Chains default setting persistence operations sequentially so rapid changes commit in order.
    ///
    /// - Parameter operation: The persistence operation to execute after any prior write completes.
    /// - Returns: The queued task representing this operation.
    ///
    @discardableResult
    private func enqueuePersistence(_ operation: @escaping @MainActor () async -> Void) -> Task<Void, Never> {
        let previousTask = persistenceTask
        let task = Task { @MainActor in
            await previousTask?.value
            await operation()
        }
        persistenceTask = task
        return task
    }

    /// Queues a stale persisted default cleanup write, skipping it if a user mutation occurs
    /// before the queued task runs.
    ///
    /// - Parameters:
    ///   - mutationVersion: The mutation counter captured when loading began.
    ///   - operation: The cleanup write to perform on the ownership state service.
    ///
    private func enqueueStaleReset(
        mutationVersion: Int,
        operation: @escaping @MainActor (DefaultItemOwnershipStateService) async throws -> Void,
    ) async {
        let ownershipService = services.defaultItemOwnershipStateService
        let errorReporter = services.errorReporter
        let task = enqueuePersistence { [weak self] in
            guard let self, userMutationCount == mutationVersion else { return }
            do {
                try await operation(ownershipService)
            } catch {
                errorReporter.log(error: error)
            }
        }
        await task.value
    }

    /// Optimistically updates and queues persistence for a default collection selection change.
    ///
    /// - Parameter newCollection: The newly selected default collection option.
    private func handleDefaultCollectionChanged(_ newCollection: DefaultCollectionOption) {
        guard newCollection != state.selectedDefaultCollection else { return }
        userMutationCount += 1
        let mutationVersion = userMutationCount
        let previousCollection = state.selectedDefaultCollection
        let ownerOrgId = state.selectedDefaultOwner.organizationId
        let ownershipService = services.defaultItemOwnershipStateService
        let errorReporter = services.errorReporter
        state.selectedDefaultCollection = newCollection
        enqueuePersistence { [weak self] in
            do {
                if newCollection.collectionId != nil, let ownerOrgId {
                    try await ownershipService.setDefaultItemOrganizationId(ownerOrgId)
                }
                try await ownershipService.setDefaultItemCollectionId(newCollection.collectionId)
            } catch {
                errorReporter.log(error: error)
                guard let self else { return }
                if userMutationCount == mutationVersion {
                    state.selectedDefaultCollection = previousCollection
                }
                coordinator.showAlert(.defaultAlert(error: error))
            }
        }
    }

    /// Optimistically updates and queues persistence for a default owner selection change.
    ///
    /// - Parameter newOwner: The newly selected default owner option.
    private func handleDefaultOwnerChanged(_ newOwner: CipherOwner) {
        guard newOwner != state.selectedDefaultOwner else { return }
        userMutationCount += 1
        let mutationVersion = userMutationCount
        let previousState = state
        let ownershipService = services.defaultItemOwnershipStateService
        let errorReporter = services.errorReporter
        state.selectedDefaultOwner = newOwner
        state.defaultCollectionOptions = VaultSettingsState.collectionOptions(
            for: newOwner,
            in: state.allWritableCollections,
        )
        state.selectedDefaultCollection = .none
        enqueuePersistence { [weak self] in
            do {
                try await ownershipService.setDefaultItemOrganizationId(newOwner.organizationId)
            } catch {
                errorReporter.log(error: error)
                guard let self else { return }
                if userMutationCount == mutationVersion {
                    state.selectedDefaultOwner = previousState.selectedDefaultOwner
                    state.defaultCollectionOptions = previousState.defaultCollectionOptions
                    state.selectedDefaultCollection = previousState.selectedDefaultCollection
                }
                coordinator.showAlert(.defaultAlert(error: error))
            }
        }
    }

    /// Loads the default item owner and collection options and persisted selections.
    private func loadDefaultItemSettings() async {
        await persistenceTask?.value
        let mutationVersion = userMutationCount
        do {
            let policyOrgIds = await services.policyService.organizationsApplyingPolicyToUser(.personalOwnership)
            let organizations = try await services.vaultRepository.fetchCipherOwnershipOptions(includePersonal: false)
            guard userMutationCount == mutationVersion else { return }
            await persistenceTask?.value
            guard userMutationCount == mutationVersion else { return }
            let preferences = await ownershipDefaults.loadPreferences()
            guard userMutationCount == mutationVersion else { return }

            guard !organizations.isEmpty else {
                let shouldResetOrg = preferences.savedOrgId != nil && preferences.hasSynced
                guard userMutationCount == mutationVersion else { return }
                resetDefaultItemSettingsState()
                if shouldResetOrg {
                    await enqueueStaleReset(mutationVersion: mutationVersion) { ownershipService in
                        try await ownershipService.setDefaultItemOrganizationId(nil)
                    }
                }
                return
            }

            let writableCollections = try await services.vaultRepository.fetchCollections(includeReadOnly: false)
            guard userMutationCount == mutationVersion else { return }

            await applyDefaultItemSettings(
                mutationVersion: mutationVersion,
                organizations: organizations,
                policyOrgIds: policyOrgIds,
                preferences: preferences,
                writableCollections: writableCollections,
            )
        } catch {
            services.errorReporter.log(error: error)
        }
    }

    /// Resets the default item owner and collection state when the user has no organizations.
    private func resetDefaultItemSettingsState() {
        state.hasOrganizations = false
        state.defaultOwnerOptions = []
        state.allWritableCollections = []
        state.defaultCollectionOptions = [.none]
        state.selectedDefaultOwner = .personal(displayName: Localizations.myVault)
        state.selectedDefaultCollection = .none
    }

    /// Streams the state of the badges in the settings tab.
    ///
    private func streamSettingsBadge() async {
        do {
            for await badgeState in try await services.stateService.settingsBadgePublisher().values {
                state.badgeState = badgeState
            }
        } catch {
            services.errorReporter.log(error: error)
        }
    }
}

// MARK: - Default Item Ownership Resolution

private extension VaultSettingsProcessor {
    /// Resolves the selected default collection option for `selectedOwner` without mutating
    /// storage, indicating whether a stale persisted collection should be cleared after sync.
    ///
    /// - Parameters:
    ///   - collectionOptions: Menu options available for `selectedOwner`.
    ///   - selectedOwner: The resolved default owner option.
    ///   - preferences: Persisted default item preferences and sync state.
    ///   - savedOrgId: The validated persisted default organization ID, if any.
    ///   - writableCollections: Writable collections across all organizations.
    /// - Returns: The resolved collection option and whether the persisted collection should be cleared.
    ///
    static func resolveSelectedCollection(
        collectionOptions: [DefaultCollectionOption],
        for selectedOwner: CipherOwner,
        preferences: DefaultItemOwnershipDefaults.Preferences,
        savedOrgId: String?,
        writableCollections: [CollectionView],
    ) -> (option: DefaultCollectionOption, shouldResetCollection: Bool) {
        guard let ownerOrgId = selectedOwner.organizationId,
              let collectionId = preferences.savedCollectionId,
              ownerOrgId == savedOrgId else {
            return (.none, false)
        }
        let ownerCollections = writableCollections.filter { $0.organizationId == ownerOrgId }
        if ownerCollections.contains(where: { $0.id == collectionId }) {
            let option = collectionOptions.first { $0.collectionId == collectionId } ?? .none
            return (option, false)
        }
        return (.none, preferences.hasSynced)
    }
}
