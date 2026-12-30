// swiftlint:disable:this file_name

import BitwardenKit
import BitwardenKitMocks
import BitwardenResources
import TestHelpers
import Testing

@testable import BitwardenShared
@testable import BitwardenSharedMocks

// swiftlint:disable file_length

// MARK: - VaultSettingsProcessorDefaultItemOwnershipTests

@MainActor
struct VaultSettingsProcessorDefaultItemOwnershipTests {
    // MARK: Properties

    let coordinator: MockCoordinator<SettingsRoute, SettingsEvent>
    let defaultItemOwnershipStateService: MockDefaultItemOwnershipStateService
    let errorReporter: MockErrorReporter
    let policyService: MockPolicyService
    let stateService: MockStateService
    let subject: VaultSettingsProcessor
    let vaultRepository: MockVaultRepository

    // MARK: Setup

    init() {
        coordinator = MockCoordinator<SettingsRoute, SettingsEvent>()
        defaultItemOwnershipStateService = MockDefaultItemOwnershipStateService()
        errorReporter = MockErrorReporter()
        policyService = MockPolicyService()
        stateService = MockStateService()
        stateService.activeAccount = .fixture()
        vaultRepository = MockVaultRepository()

        subject = VaultSettingsProcessor(
            coordinator: coordinator.asAnyCoordinator(),
            services: ServiceContainer.withMocks(
                defaultItemOwnershipStateService: defaultItemOwnershipStateService,
                errorReporter: errorReporter,
                policyService: policyService,
                stateService: stateService,
                vaultRepository: vaultRepository,
            ),
            state: VaultSettingsState(),
        )
    }

    // MARK: Tests

    /// `perform(_:)` with `.loadData` awaits an in-flight persistence task before reading
    /// preferences so a concurrent write is never overwritten by a stale read.
    @Test
    func perform_loadData_awaitsInFlightPersistenceBeforeReadingPreferences() async {
        let org1 = CipherOwner.organization(id: "org-1", name: "Org 1")
        let org2 = CipherOwner.organization(id: "org-2", name: "Org 2")
        var persistedOrgId: String? = "org-1"
        var writeFinished = false
        var readSawWriteFinished: Bool?
        var writeContinuation: CheckedContinuation<Void, Never>?
        let writeStarted = AsyncStream<Void>.makeStream()

        defaultItemOwnershipStateService.setDefaultItemOrganizationIdClosure = { orgId, _ in
            await withCheckedContinuation { continuation in
                writeContinuation = continuation
                writeStarted.continuation.yield()
            }
            persistedOrgId = orgId
            writeFinished = true
        }
        defaultItemOwnershipStateService.getDefaultItemOrganizationIdClosure = { _ in
            readSawWriteFinished = writeFinished
            return persistedOrgId
        }
        vaultRepository.fetchCipherOwnershipOptions = [org1, org2]
        vaultRepository.fetchCollectionsResult = .success([])
        subject.state.selectedDefaultOwner = org1

        subject.receive(.defaultOwnerChanged(org2))
        for await _ in writeStarted.stream {
            break
        }

        let loadTask = Task { @MainActor in
            await subject.perform(.loadData)
        }
        for _ in 0 ..< 5 {
            await Task.yield()
        }

        writeContinuation?.resume()
        await loadTask.value

        #expect(readSawWriteFinished == true)
        #expect(subject.state.selectedDefaultOwner == org2)
    }

    /// `perform(_:)` with `.loadData` logs an error when fetching collections fails.
    @Test
    func perform_loadData_error() async {
        vaultRepository.fetchCipherOwnershipOptions = [.organization(id: "org-1", name: "Org 1")]
        vaultRepository.fetchCollectionsResult = .failure(BitwardenTestError.example)

        await subject.perform(.loadData)

        #expect(errorReporter.errors as? [BitwardenTestError] == [.example])
    }

    /// `perform(_:)` with `.loadData` clears a stale saved org after initial sync when the user
    /// no longer belongs to any organizations.
    @Test
    func perform_loadData_noOrganizations_afterSyncResetsStaleDefaults() async {
        defaultItemOwnershipStateService.getDefaultItemOrganizationIdReturnValue = "org-1"
        defaultItemOwnershipStateService.getDefaultItemCollectionIdReturnValue = "col-1"
        stateService.hasPerformedSyncAfterLogin["1"] = true
        vaultRepository.fetchCipherOwnershipOptions = []

        await subject.perform(.loadData)

        #expect(!subject.state.shouldShowDefaultItemOwnerSettings)
        #expect(defaultItemOwnershipStateService.setDefaultItemOrganizationIdCalled)
        #expect(defaultItemOwnershipStateService.setDefaultItemOrganizationIdReceivedArguments?.organizationId == nil)
    }

    /// `perform(_:)` with `.loadData` hides default owner settings when the user has no
    /// confirmed, enabled organizations and does not clear a saved org before initial sync.
    @Test
    func perform_loadData_noOrganizations_beforeSync() async {
        defaultItemOwnershipStateService.getDefaultItemOrganizationIdReturnValue = "org-1"
        defaultItemOwnershipStateService.getDefaultItemCollectionIdReturnValue = "col-1"
        stateService.hasPerformedSyncAfterLogin["1"] = false
        vaultRepository.fetchCipherOwnershipOptions = []

        await subject.perform(.loadData)

        #expect(!subject.state.hasOrganizations)
        #expect(!subject.state.shouldShowDefaultItemOwnerSettings)
        #expect(subject.state.defaultOwnerOptions.isEmpty)
        #expect(!defaultItemOwnershipStateService.setDefaultItemOrganizationIdCalled)
    }

    /// `perform(_:)` with `.loadData` restricts owner options to policy organizations when a
    /// `.personalOwnership` policy matches at least one org, without resetting a saved non-policy org.
    @Test
    func perform_loadData_policyOrgPreferredOverNonPolicyOrg() async {
        let orgOther = CipherOwner.organization(id: "org-other", name: "Other Org")
        let orgPolicy = CipherOwner.organization(id: "org-policy", name: "Policy Org")
        defaultItemOwnershipStateService.getDefaultItemOrganizationIdReturnValue = "org-other"
        defaultItemOwnershipStateService.getDefaultItemCollectionIdReturnValue = "col-other"
        stateService.hasPerformedSyncAfterLogin["1"] = true
        policyService.organizationsApplyingPolicyToUserResult[.personalOwnership] = ["org-policy"]
        vaultRepository.fetchCipherOwnershipOptions = [orgOther, orgPolicy]
        vaultRepository.fetchCollectionsResult = .success([
            .fixture(id: "col-policy", name: "Policy Col", organizationId: "org-policy"),
        ])

        await subject.perform(.loadData)

        #expect(subject.state.defaultOwnerOptions == [orgPolicy])
        #expect(subject.state.selectedDefaultOwner == orgPolicy)
        #expect(subject.state.selectedDefaultCollection == .none)
        #expect(!defaultItemOwnershipStateService.setDefaultItemOrganizationIdCalled)
        #expect(!defaultItemOwnershipStateService.setDefaultItemCollectionIdCalled)
    }

    /// `perform(_:)` with `.loadData` resets a stale saved collection only after sync has occurred,
    /// while preserving the valid default organization.
    @Test
    func perform_loadData_staleCollection_resetGuard() async {
        let org1 = CipherOwner.organization(id: "org-1", name: "Org 1")
        defaultItemOwnershipStateService.getDefaultItemOrganizationIdReturnValue = "org-1"
        defaultItemOwnershipStateService.getDefaultItemCollectionIdReturnValue = "col-stale"
        stateService.hasPerformedSyncAfterLogin["1"] = false
        vaultRepository.fetchCipherOwnershipOptions = [org1]
        vaultRepository.fetchCollectionsResult = .success([
            .fixture(id: "col-1", name: "Engineering", organizationId: "org-1"),
        ])

        await subject.perform(.loadData)

        #expect(subject.state.selectedDefaultOwner == org1)
        #expect(subject.state.selectedDefaultCollection == .none)
        #expect(!defaultItemOwnershipStateService.setDefaultItemCollectionIdCalled)

        stateService.hasPerformedSyncAfterLogin["1"] = true

        await subject.perform(.loadData)

        #expect(subject.state.selectedDefaultOwner == org1)
        #expect(subject.state.selectedDefaultCollection == .none)
        #expect(!defaultItemOwnershipStateService.setDefaultItemOrganizationIdCalled)
        #expect(defaultItemOwnershipStateService.setDefaultItemCollectionIdCalled)
        #expect(defaultItemOwnershipStateService.setDefaultItemCollectionIdReceivedArguments?.collectionId == nil)
    }

    /// `perform(_:)` with `.loadData` resets a stale saved organization only after sync has
    /// occurred, and leaves it untouched prior to sync.
    @Test
    func perform_loadData_staleOrganization_resetGuard() async {
        let org1 = CipherOwner.organization(id: "org-1", name: "Org 1")
        defaultItemOwnershipStateService.getDefaultItemOrganizationIdReturnValue = "org-stale"
        defaultItemOwnershipStateService.getDefaultItemCollectionIdReturnValue = "col-stale"
        stateService.hasPerformedSyncAfterLogin["1"] = false
        vaultRepository.fetchCipherOwnershipOptions = [org1]
        vaultRepository.fetchCollectionsResult = .success([])

        await subject.perform(.loadData)

        #expect(subject.state.selectedDefaultOwner == .personal(displayName: Localizations.myVault))
        #expect(!defaultItemOwnershipStateService.setDefaultItemOrganizationIdCalled)

        stateService.hasPerformedSyncAfterLogin["1"] = true

        await subject.perform(.loadData)

        #expect(subject.state.selectedDefaultOwner == .personal(displayName: Localizations.myVault))
        #expect(defaultItemOwnershipStateService.setDefaultItemOrganizationIdCalled)
        #expect(defaultItemOwnershipStateService.setDefaultItemOrganizationIdReceivedArguments?.organizationId == nil)
    }

    /// `perform(_:)` with `.loadData` does not overwrite state or clear newly saved defaults when
    /// a stale load completes after a user mutation.
    @Test
    func perform_loadData_staleLoadAfterUserMutationPreservesDefaults() async {
        let org1 = CipherOwner.organization(id: "org-1", name: "Org 1")
        let org2 = CipherOwner.organization(id: "org-2", name: "Org 2")
        let collection2 = DefaultCollectionOption.collection(id: "col-2", name: "Col 2")
        var didSuspend = false
        var loadContinuation: CheckedContinuation<String?, Never>?
        let loadSuspended = AsyncStream<Void>.makeStream()

        stateService.hasPerformedSyncAfterLogin["1"] = true
        vaultRepository.fetchCipherOwnershipOptions = [org1, org2]
        vaultRepository.fetchCollectionsResult = .success([
            .fixture(id: "col-2", name: "Col 2", organizationId: "org-2"),
        ])
        defaultItemOwnershipStateService.getDefaultItemCollectionIdReturnValue = "col-stale"
        defaultItemOwnershipStateService.getDefaultItemOrganizationIdClosure = { _ in
            guard !didSuspend else { return "org-stale" }
            didSuspend = true
            return await withCheckedContinuation { continuation in
                loadContinuation = continuation
                loadSuspended.continuation.yield()
            }
        }
        subject.state.allWritableCollections = [
            .fixture(id: "col-2", name: "Col 2", organizationId: "org-2"),
        ]
        subject.state.selectedDefaultOwner = org1

        let loadTask = Task { @MainActor in
            await subject.perform(.loadData)
        }
        for await _ in loadSuspended.stream {
            break
        }

        subject.receive(.defaultOwnerChanged(org2))
        subject.receive(.defaultCollectionChanged(collection2))
        await subject.persistenceTask?.value

        let orgWriteCallsAfterMutation = defaultItemOwnershipStateService.setDefaultItemOrganizationIdCallsCount
        let colWriteCallsAfterMutation = defaultItemOwnershipStateService.setDefaultItemCollectionIdCallsCount

        loadContinuation?.resume(returning: "org-stale")
        await loadTask.value

        #expect(subject.state.selectedDefaultOwner == org2)
        #expect(subject.state.selectedDefaultCollection == collection2)
        #expect(defaultItemOwnershipStateService.setDefaultItemOrganizationIdCallsCount == orgWriteCallsAfterMutation)
        #expect(defaultItemOwnershipStateService.setDefaultItemCollectionIdCallsCount == colWriteCallsAfterMutation)
        #expect(
            defaultItemOwnershipStateService.setDefaultItemOrganizationIdReceivedArguments?.organizationId == "org-2",
        )
        #expect(defaultItemOwnershipStateService.setDefaultItemCollectionIdReceivedArguments?.collectionId == "col-2")
    }

    /// `perform(_:)` with `.loadData` omits "My vault" and selects the first policy organization
    /// when personal ownership is disabled and no default organization is saved.
    @Test
    func perform_loadData_withOrganizations_personalOwnershipDisabled() async {
        let org1 = CipherOwner.organization(id: "org-1", name: "Org 1")
        let org2 = CipherOwner.organization(id: "org-2", name: "Org 2")
        policyService.organizationsApplyingPolicyToUserResult[.personalOwnership] = ["org-1", "org-2"]
        vaultRepository.fetchCipherOwnershipOptions = [org1, org2]
        vaultRepository.fetchCollectionsResult = .success([
            .fixture(id: "col-1", name: "General", organizationId: "org-1"),
        ])

        await subject.perform(.loadData)

        #expect(subject.state.defaultOwnerOptions == [org1, org2])
        #expect(subject.state.selectedDefaultOwner == org1)
        #expect(subject.state.defaultCollectionOptions == [.none, .collection(id: "col-1", name: "General")])
        #expect(subject.state.selectedDefaultCollection == .none)
    }

    /// `perform(_:)` with `.loadData` loads personal and organization owner options along with the
    /// saved default owner and writable collections.
    @Test
    func perform_loadData_withOrganizations_personalOwnershipEnabled() async {
        let org1 = CipherOwner.organization(id: "org-1", name: "Org 1")
        let org2 = CipherOwner.organization(id: "org-2", name: "Org 2")
        defaultItemOwnershipStateService.getDefaultItemOrganizationIdReturnValue = "org-1"
        defaultItemOwnershipStateService.getDefaultItemCollectionIdReturnValue = "col-2"
        policyService.organizationsApplyingPolicyToUserResult[.personalOwnership] = []
        vaultRepository.fetchCipherOwnershipOptions = [org1, org2]
        vaultRepository.fetchCollectionsResult = .success([
            .fixture(id: "col-1", name: "Engineering", organizationId: "org-1"),
            .fixture(id: "col-2", name: "Design", organizationId: "org-1"),
            .fixture(id: "col-3", name: "Other Org", organizationId: "org-2"),
        ])

        await subject.perform(.loadData)

        #expect(vaultRepository.fetchCipherOwnershipOptionsIncludePersonal == false)
        #expect(vaultRepository.fetchCollectionsIncludeReadOnly == false)
        #expect(subject.state.shouldShowDefaultItemOwnerSettings)
        #expect(subject.state.shouldShowDefaultItemCollectionSettings)
        #expect(subject.state.defaultOwnerOptions == [.personal(displayName: Localizations.myVault), org1, org2])
        #expect(subject.state.selectedDefaultOwner == org1)
        #expect(subject.state.defaultCollectionOptions == [
            .none,
            .collection(id: "col-1", name: "Engineering"),
            .collection(id: "col-2", name: "Design"),
        ])
        #expect(subject.state.selectedDefaultCollection == .collection(id: "col-2", name: "Design"))
    }
}

// MARK: - Actions

extension VaultSettingsProcessorDefaultItemOwnershipTests {
    /// `receive(_:)` with `.defaultCollectionChanged` updates state and persists the selection.
    @Test
    func receive_defaultCollectionChanged() async {
        subject.state.selectedDefaultOwner = .organization(id: "org-1", name: "Org 1")

        subject.receive(.defaultCollectionChanged(.collection(id: "col-1", name: "Engineering")))
        await subject.persistenceTask?.value

        #expect(subject.state.selectedDefaultCollection == .collection(id: "col-1", name: "Engineering"))
        #expect(defaultItemOwnershipStateService.setDefaultItemCollectionIdReceivedArguments?.collectionId == "col-1")

        subject.receive(.defaultCollectionChanged(.none))
        await subject.persistenceTask?.value

        #expect(subject.state.selectedDefaultCollection == .none)
        #expect(defaultItemOwnershipStateService.setDefaultItemCollectionIdReceivedArguments?.collectionId == nil)
    }

    /// `receive(_:)` with `.defaultCollectionChanged` on an auto-selected policy organization
    /// persists both the organization ID and the collection ID.
    @Test
    func receive_defaultCollectionChanged_autoSelectedPolicyOrgPersistsOrgAndCollection() async {
        let org1 = CipherOwner.organization(id: "org-1", name: "Org 1")
        policyService.organizationsApplyingPolicyToUserResult[.personalOwnership] = ["org-1"]
        vaultRepository.fetchCipherOwnershipOptions = [org1]
        vaultRepository.fetchCollectionsResult = .success([
            .fixture(id: "col-1", name: "General", organizationId: "org-1"),
        ])

        await subject.perform(.loadData)
        #expect(subject.state.selectedDefaultOwner == org1)
        #expect(!defaultItemOwnershipStateService.setDefaultItemOrganizationIdCalled)

        subject.receive(.defaultCollectionChanged(.collection(id: "col-1", name: "General")))
        await subject.persistenceTask?.value

        #expect(subject.state.selectedDefaultCollection == .collection(id: "col-1", name: "General"))
        #expect(
            defaultItemOwnershipStateService.setDefaultItemOrganizationIdReceivedArguments?.organizationId == "org-1",
        )
        #expect(defaultItemOwnershipStateService.setDefaultItemCollectionIdReceivedArguments?.collectionId == "col-1")
    }

    /// `receive(_:)` with `.defaultCollectionChanged` rolls back the optimistic selection, logs
    /// the error, and shows an alert when persistence fails.
    @Test
    func receive_defaultCollectionChanged_errorRollsBackAndAlerts() async {
        let previous = DefaultCollectionOption.collection(id: "col-1", name: "Engineering")
        let next = DefaultCollectionOption.collection(id: "col-2", name: "Design")
        subject.state.selectedDefaultOwner = .organization(id: "org-1", name: "Org 1")
        subject.state.selectedDefaultCollection = previous
        defaultItemOwnershipStateService.setDefaultItemCollectionIdThrowableError = BitwardenTestError.example

        subject.receive(.defaultCollectionChanged(next))
        await subject.persistenceTask?.value

        #expect(subject.state.selectedDefaultCollection == previous)
        #expect(errorReporter.errors as? [BitwardenTestError] == [.example])
        #expect(coordinator.alertShown == [.defaultAlert(error: BitwardenTestError.example)])
    }

    /// `receive(_:)` with `.defaultCollectionChanged` persists the selection even if the processor
    /// deallocates immediately after dispatch.
    @Test
    func receive_defaultCollectionChanged_persistsAfterDeallocation() async {
        var localProcessor: VaultSettingsProcessor? = makeProcessor(
            state: VaultSettingsState(
                selectedDefaultOwner: .organization(id: "org-1", name: "Org 1"),
            ),
        )
        weak var weakProcessor = localProcessor

        localProcessor?.receive(.defaultCollectionChanged(.collection(id: "col-1", name: "Engineering")))
        let task = localProcessor?.persistenceTask
        localProcessor = nil

        #expect(weakProcessor == nil)
        await task?.value

        #expect(
            defaultItemOwnershipStateService.setDefaultItemOrganizationIdReceivedArguments?.organizationId == "org-1",
        )
        #expect(defaultItemOwnershipStateService.setDefaultItemCollectionIdReceivedArguments?.collectionId == "col-1")
    }

    /// `receive(_:)` with `.defaultCollectionChanged` is a no-op when the collection is unchanged.
    @Test
    func receive_defaultCollectionChanged_sameCollectionNoOp() async {
        let collection = DefaultCollectionOption.collection(id: "col-1", name: "Engineering")
        subject.state.selectedDefaultOwner = .organization(id: "org-1", name: "Org 1")
        subject.state.selectedDefaultCollection = collection

        subject.receive(.defaultCollectionChanged(collection))
        await subject.persistenceTask?.value

        #expect(subject.persistenceTask == nil)
        #expect(!defaultItemOwnershipStateService.setDefaultItemOrganizationIdCalled)
        #expect(!defaultItemOwnershipStateService.setDefaultItemCollectionIdCalled)
    }

    /// `receive(_:)` with `.defaultOwnerChanged` rolls back optimistic owner and collection state,
    /// logs the error, and shows an alert when persistence fails.
    @Test
    func receive_defaultOwnerChanged_errorRollsBackAndAlerts() async {
        let org1 = CipherOwner.organization(id: "org-1", name: "Org 1")
        let org2 = CipherOwner.organization(id: "org-2", name: "Org 2")
        let previousOptions: [DefaultCollectionOption] = [.none, .collection(id: "col-1", name: "Eng 1")]
        subject.state.allWritableCollections = [
            .fixture(id: "col-1", name: "Eng 1", organizationId: "org-1"),
            .fixture(id: "col-2", name: "Eng 2", organizationId: "org-2"),
        ]
        subject.state.defaultCollectionOptions = previousOptions
        subject.state.selectedDefaultOwner = org1
        subject.state.selectedDefaultCollection = .collection(id: "col-1", name: "Eng 1")
        defaultItemOwnershipStateService.setDefaultItemOrganizationIdThrowableError = BitwardenTestError.example

        subject.receive(.defaultOwnerChanged(org2))
        await subject.persistenceTask?.value

        #expect(subject.state.selectedDefaultOwner == org1)
        #expect(subject.state.defaultCollectionOptions == previousOptions)
        #expect(subject.state.selectedDefaultCollection == .collection(id: "col-1", name: "Eng 1"))
        #expect(errorReporter.errors as? [BitwardenTestError] == [.example])
        #expect(coordinator.alertShown == [.defaultAlert(error: BitwardenTestError.example)])
    }

    /// `receive(_:)` with `.defaultOwnerChanged` logs persistence errors even if the processor
    /// deallocates immediately after dispatch.
    @Test
    func receive_defaultOwnerChanged_logsErrorAfterDeallocation() async {
        let org1 = CipherOwner.organization(id: "org-1", name: "Org 1")
        let org2 = CipherOwner.organization(id: "org-2", name: "Org 2")
        defaultItemOwnershipStateService.setDefaultItemOrganizationIdThrowableError = BitwardenTestError.example
        var localProcessor: VaultSettingsProcessor? = makeProcessor(
            state: VaultSettingsState(selectedDefaultOwner: org1),
        )
        weak var weakProcessor = localProcessor

        localProcessor?.receive(.defaultOwnerChanged(org2))
        let task = localProcessor?.persistenceTask
        localProcessor = nil

        #expect(weakProcessor == nil)
        await task?.value

        #expect(defaultItemOwnershipStateService.setDefaultItemOrganizationIdCalled)
        #expect(errorReporter.errors as? [BitwardenTestError] == [.example])
        #expect(coordinator.alertShown.isEmpty)
    }

    /// `receive(_:)` with `.defaultOwnerChanged` persists the selection even if the processor
    /// deallocates immediately after dispatch.
    @Test
    func receive_defaultOwnerChanged_persistsAfterDeallocation() async {
        let org1 = CipherOwner.organization(id: "org-1", name: "Org 1")
        let org2 = CipherOwner.organization(id: "org-2", name: "Org 2")
        var localProcessor: VaultSettingsProcessor? = makeProcessor(
            state: VaultSettingsState(selectedDefaultOwner: org1),
        )
        weak var weakProcessor = localProcessor

        localProcessor?.receive(.defaultOwnerChanged(org2))
        let task = localProcessor?.persistenceTask
        localProcessor = nil

        #expect(weakProcessor == nil)
        await task?.value

        #expect(
            defaultItemOwnershipStateService.setDefaultItemOrganizationIdReceivedArguments?.organizationId == "org-2",
        )
    }

    /// `receive(_:)` with `.defaultOwnerChanged` for the already-selected owner preserves the
    /// currently selected collection.
    @Test
    func receive_defaultOwnerChanged_sameOwnerPreservesCollection() async {
        let org1 = CipherOwner.organization(id: "org-1", name: "Org 1")
        subject.state.selectedDefaultOwner = org1
        subject.state.selectedDefaultCollection = .collection(id: "col-1", name: "Eng 1")

        subject.receive(.defaultOwnerChanged(org1))
        await subject.persistenceTask?.value

        #expect(subject.persistenceTask == nil)
        #expect(subject.state.selectedDefaultCollection == .collection(id: "col-1", name: "Eng 1"))
        #expect(!defaultItemOwnershipStateService.setDefaultItemOrganizationIdCalled)
    }

    /// `receive(_:)` with `.defaultOwnerChanged` persists the new owner and updates available
    /// collection options, resetting the selected collection to `.none`.
    @Test
    func receive_defaultOwnerChanged_updatesCollectionsAndPersists() async {
        let org1 = CipherOwner.organization(id: "org-1", name: "Org 1")
        let org2 = CipherOwner.organization(id: "org-2", name: "Org 2")
        subject.state.allWritableCollections = [
            .fixture(id: "col-1", name: "Eng 1", organizationId: "org-1"),
            .fixture(id: "col-2", name: "Eng 2", organizationId: "org-2"),
        ]
        subject.state.selectedDefaultOwner = org1
        subject.state.selectedDefaultCollection = .collection(id: "col-1", name: "Eng 1")

        subject.receive(.defaultOwnerChanged(org2))
        await subject.persistenceTask?.value

        #expect(subject.state.selectedDefaultOwner == org2)
        #expect(subject.state.selectedDefaultCollection == .none)
        #expect(subject.state.defaultCollectionOptions == [.none, .collection(id: "col-2", name: "Eng 2")])
        #expect(
            defaultItemOwnershipStateService.setDefaultItemOrganizationIdReceivedArguments?.organizationId == "org-2",
        )

        subject.receive(.defaultOwnerChanged(.personal(displayName: Localizations.myVault)))
        await subject.persistenceTask?.value

        #expect(subject.state.selectedDefaultOwner == .personal(displayName: Localizations.myVault))
        #expect(subject.state.defaultCollectionOptions == [.none])
        #expect(subject.state.selectedDefaultCollection == .none)
        #expect(defaultItemOwnershipStateService.setDefaultItemOrganizationIdReceivedArguments?.organizationId == nil)
    }

    // MARK: Private

    /// Creates a `VaultSettingsProcessor` configured with the test mocks and initial state.
    private func makeProcessor(state: VaultSettingsState) -> VaultSettingsProcessor {
        VaultSettingsProcessor(
            coordinator: coordinator.asAnyCoordinator(),
            services: ServiceContainer.withMocks(
                defaultItemOwnershipStateService: defaultItemOwnershipStateService,
                errorReporter: errorReporter,
                policyService: policyService,
                stateService: stateService,
                vaultRepository: vaultRepository,
            ),
            state: state,
        )
    }
}
