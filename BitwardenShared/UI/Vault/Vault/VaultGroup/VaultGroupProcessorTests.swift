import BitwardenKit
import BitwardenKitMocks
import BitwardenResources
import BitwardenSdk
import Combine
import InlineSnapshotTesting
import TestHelpers
import XCTest

// swiftlint:disable file_length

@testable import BitwardenShared
@testable import BitwardenSharedMocks

// MARK: - VaultGroupProcessorTests

class VaultGroupProcessorTests: BitwardenTestCase { // swiftlint:disable:this type_body_length
    // MARK: Properties

    var authRepository: MockAuthRepository!
    var billingRepository: MockBillingRepository!
    var billingService: MockBillingService!
    var configService: MockConfigService!
    var coordinator: MockCoordinator<VaultRoute, AuthAction>!
    var errorReporter: MockErrorReporter!
    let fixedDate = Date(year: 2023, month: 12, day: 31, minute: 0, second: 31)
    var masterPasswordRepromptHelper: MockMasterPasswordRepromptHelper!
    var pasteboardService: MockPasteboardService!
    var policyService: MockPolicyService!
    var premiumStatusService: MockPremiumStatusService!
    var premiumUpgradeHelper: MockPremiumUpgradeHelper!
    var searchProcessorMediator: MockSearchProcessorMediator!
    var searchProcessorMediatorFactory: MockSearchProcessorMediatorFactory!
    var stateService: MockStateService!
    var subject: VaultGroupProcessor!
    var syncService: MockSyncService!
    var timeProvider: MockTimeProvider!
    var vaultItemMoreOptionsHelper: MockVaultItemMoreOptionsHelper!
    var vaultRepository: MockVaultRepository!

    // MARK: Setup & Teardown

    override func setUp() {
        super.setUp()

        authRepository = MockAuthRepository()
        billingRepository = MockBillingRepository()
        billingRepository.isInAppUpgradeAvailableReturnValue = false
        billingService = MockBillingService()
        configService = MockConfigService()
        coordinator = MockCoordinator()
        errorReporter = MockErrorReporter()
        masterPasswordRepromptHelper = MockMasterPasswordRepromptHelper()
        pasteboardService = MockPasteboardService()
        policyService = MockPolicyService()
        premiumStatusService = MockPremiumStatusService.withDefaults()

        searchProcessorMediator = MockSearchProcessorMediator()
        searchProcessorMediatorFactory = MockSearchProcessorMediatorFactory()
        searchProcessorMediatorFactory.makeReturnValue = searchProcessorMediator

        premiumUpgradeHelper = MockPremiumUpgradeHelper()
        stateService = MockStateService()
        syncService = MockSyncService()
        timeProvider = MockTimeProvider(.mockTime(fixedDate))
        vaultItemMoreOptionsHelper = MockVaultItemMoreOptionsHelper()
        vaultRepository = MockVaultRepository()
        vaultRepository.timeProvider = timeProvider

        subject = VaultGroupProcessor(
            coordinator: coordinator.asAnyCoordinator(),
            masterPasswordRepromptHelper: masterPasswordRepromptHelper,
            services: ServiceContainer.withMocks(
                authRepository: authRepository,
                billingRepository: billingRepository,
                billingService: billingService,
                configService: configService,
                errorReporter: errorReporter,
                pasteboardService: pasteboardService,
                policyService: policyService,
                premiumStatusService: premiumStatusService,
                searchProcessorMediatorFactory: searchProcessorMediatorFactory,
                stateService: stateService,
                syncService: syncService,
                timeProvider: timeProvider,
                vaultRepository: vaultRepository,
            ),
            state: VaultGroupState(
                searchVaultFilterType: .allVaults,
                vaultFilterType: .allVaults,
            ),
            vaultItemMoreOptionsHelper: vaultItemMoreOptionsHelper,
        )
        subject.premiumUpgradeHelper = premiumUpgradeHelper
    }

    override func tearDown() {
        super.tearDown()

        authRepository = nil
        billingRepository = nil
        billingService = nil
        configService = nil
        coordinator = nil
        errorReporter = nil
        masterPasswordRepromptHelper = nil
        premiumUpgradeHelper = nil
        pasteboardService = nil
        policyService = nil
        premiumStatusService = nil
        searchProcessorMediator = nil
        searchProcessorMediatorFactory = nil
        stateService = nil
        subject = nil
        syncService = nil
        timeProvider = nil
        vaultItemMoreOptionsHelper = nil
        vaultRepository = nil
    }

    // MARK: Tests

    /// `itemArchived()` delegate method shows the expected toast.
    @MainActor
    func test_delegate_itemArchived() {
        XCTAssertNil(subject.state.toast)

        subject.itemArchived()
        XCTAssertEqual(subject.state.toast, Toast(title: Localizations.itemMovedToArchive))
        waitFor(vaultRepository.fetchSyncCalled)
    }

    /// `itemDeleted()` delegate method shows the expected toast.
    @MainActor
    func test_delegate_itemDeleted() {
        XCTAssertNil(subject.state.toast)

        subject.itemDeleted()
        XCTAssertEqual(subject.state.toast, Toast(title: Localizations.itemDeleted))
        waitFor(vaultRepository.fetchSyncCalled)
    }

    /// `didFinishAddingItem(id:type:)` delegate method navigates to the added item's detail view
    /// with a confirmation toast, skipping the master password reprompt check since the user just
    /// created the item.
    @MainActor
    func test_delegate_didFinishAddingItem() {
        subject.didFinishAddingItem(id: "1", type: .driversLicense)

        XCTAssertEqual(
            coordinator.routes.last,
            .viewItem(
                id: "1",
                masterPasswordRepromptCheckCompleted: true,
                toastTitle: Localizations.licenseSaved,
            ),
        )
        XCTAssertTrue(coordinator.contexts.last is VaultGroupProcessor)
    }

    /// `itemUpdated(type:)` delegate method shows the toast for the updated item's type, which
    /// covers saving an edit started from the item's more options menu.
    @MainActor
    func test_delegate_itemUpdated() {
        XCTAssertNil(subject.state.toast)

        let shouldDismiss = subject.itemUpdated(type: .driversLicense)
        XCTAssertTrue(shouldDismiss)
        XCTAssertEqual(subject.state.toast, Toast(title: Localizations.licenseSaved))
        waitFor(vaultRepository.fetchSyncCalled)
    }

    /// `itemDismissed()` delegate method doesn't show a toast when the editor is dismissed
    /// without saving.
    @MainActor
    func test_delegate_itemDismissed() {
        let shouldDismiss = subject.itemDismissed()

        XCTAssertTrue(shouldDismiss)
        XCTAssertNil(subject.state.toast)
    }

    /// `itemSoftDeleted()` delegate method shows the expected toast.
    @MainActor
    func test_delegate_itemSoftDeleted() {
        XCTAssertNil(subject.state.toast)

        subject.itemSoftDeleted()
        XCTAssertEqual(subject.state.toast, Toast(title: Localizations.itemSoftDeleted))
        waitFor(vaultRepository.fetchSyncCalled)
    }

    /// `itemRestored()` delegate method shows the expected toast.
    @MainActor
    func test_delegate_itemRestored() {
        XCTAssertNil(subject.state.toast)

        subject.itemRestored()
        XCTAssertEqual(subject.state.toast, Toast(title: Localizations.itemRestored))
        waitFor(vaultRepository.fetchSyncCalled)
    }

    /// `itemUnarchived()` delegate method shows the expected toast.
    @MainActor
    func test_delegate_itemUnarchived() {
        XCTAssertNil(subject.state.toast)

        subject.itemUnarchived()
        XCTAssertEqual(subject.state.toast, Toast(title: Localizations.itemMovedToVault))
        waitFor(vaultRepository.fetchSyncCalled)
    }

    /// `init(coordinator:masterPasswordRepromptHelper:services:state:vaultItemMoreOptionsHelper:)` initializes
    /// the search process mediator.
    func test_init() {
        XCTAssertTrue(searchProcessorMediatorFactory.makeCalled)
    }

    /// `perform(_:)` with `.appeared` loads the vfo1-foundation feature flag.
    @MainActor
    func test_perform_appeared_featureFlags_vfo1Foundation() {
        configService.featureFlagsBool[.vfo1Foundation] = true

        let task = Task {
            await subject.perform(.appeared)
        }
        defer { task.cancel() }

        waitFor(subject.state.isVfo1FoundationFeatureFlagEnabled)
    }

    /// `perform(_:)` with `.appeared` starts streaming vault items.
    @MainActor
    func test_perform_appeared() {
        let vaultListItem = VaultListItem.fixture()
        let vaultListSection = VaultListSection(id: "", items: [vaultListItem], name: "Items")
        vaultRepository.vaultListSubject.send(VaultListData(sections: [vaultListSection]))

        let task = Task {
            await subject.perform(.appeared)
        }

        waitFor(subject.state.loadingState != .loading(nil))
        task.cancel()

        XCTAssertEqual(subject.state.loadingState, .data([vaultListSection]))
        XCTAssertFalse(vaultRepository.fetchSyncCalled)
    }

    /// `perform(_:)` with `.appeared` records any errors.
    func test_perform_appeared_error_vaultListSubjectFail() {
        vaultRepository.vaultListSubject.send(completion: .failure(BitwardenTestError.example))

        let task = Task {
            await subject.perform(.appeared)
        }

        waitFor(!errorReporter.errors.isEmpty)
        task.cancel()

        XCTAssertEqual(errorReporter.errors.last as? BitwardenTestError, .example)
    }

    /// `perform(_:)` with `.appeared` updates the state depending on if the user has Premium account.
    @MainActor
    func test_perform_appeared_hasPremiumAccount() {
        premiumStatusService.doesAccountHavePremiumReturnValue = true

        let task = Task {
            await subject.perform(.appeared)
        }
        defer { task.cancel() }

        waitFor(subject.state.hasPremium)
    }

    /// `perform(_:)` with `.appeared` updates the state depending on if the
    /// personal ownership policy is enabled.
    @MainActor
    func test_perform_appeared_personalOwnershipPolicy() {
        policyService.policyAppliesToUserResult[.personalOwnership] = true

        let task = Task {
            await subject.perform(.appeared)
        }
        waitFor(subject.state.isPersonalOwnershipDisabled)
        task.cancel()

        XCTAssertTrue(subject.state.isPersonalOwnershipDisabled)
    }

    /// `perform(_:)` with `.appeared` updates the state with new values
    @MainActor
    func test_perform_appeared_itemTypesUserCanCreate() {
        vaultRepository.getItemTypesUserCanCreateResult = [.card]
        let task = Task {
            await subject.perform(.appeared)
        }

        waitFor(subject.state.itemTypesUserCanCreate == [.card])
        task.cancel()
    }

    /// `perform(_:)` with `.streamSyncComplete` reloads the item types the user can create
    /// whenever a sync completes, so feature-flag or policy changes picked up by the sync are
    /// reflected without needing the screen to reappear.
    @MainActor
    func test_perform_streamSyncComplete_reloadsItemTypesUserCanCreate() {
        let task = Task {
            await subject.perform(.streamSyncComplete)
        }
        defer { task.cancel() }

        vaultRepository.getItemTypesUserCanCreateResult = [.card]
        syncService.syncCompleteSubject.send(())

        waitFor(subject.state.itemTypesUserCanCreate == [.card])
        XCTAssertEqual(subject.state.itemTypesUserCanCreate, [.card])
    }

    /// Loading the item types the user can create discards a stale result from an older,
    /// slower-resolving call when a newer, overlapping call has already updated the state.
    @MainActor
    func test_loadItemTypesUserCanCreate_discardsStaleResults_fromOverlappingCalls() {
        vaultRepository.getItemTypesUserCanCreateGated = true

        let firstTask = Task { await subject.perform(.appeared) }
        defer { firstTask.cancel() }
        waitFor(vaultRepository.getItemTypesUserCanCreateContinuations.count == 1)

        let secondTask = Task { await subject.perform(.appeared) }
        defer { secondTask.cancel() }
        waitFor(vaultRepository.getItemTypesUserCanCreateContinuations.count == 2)

        // The newer, second call resolves first.
        vaultRepository.getItemTypesUserCanCreateContinuations[1].resume(returning: [.card])
        waitFor(subject.state.itemTypesUserCanCreate == [.card])

        // The older, first call resolving afterwards must not overwrite the newer result.
        vaultRepository.getItemTypesUserCanCreateContinuations[0].resume(returning: [.login])

        // Give the stale result a chance to (wrongly) apply, then confirm it didn't.
        let deadline = Date(timeIntervalSinceNow: 0.25)
        while Date() < deadline {
            RunLoop.current.run(mode: .default, before: Date(timeIntervalSinceNow: 0.05))
        }

        XCTAssertEqual(subject.state.itemTypesUserCanCreate, [.card])
    }

    /// `perform(_:)` with `appeared` determines whether the vault filter can be shown based on
    /// policy settings.
    @MainActor
    func test_perform_appeared_policyCanShowVaultFilterDisabled() {
        vaultRepository.canShowVaultFilter = false
        subject.state.organizations = [.fixture()]

        let task = Task {
            await subject.perform(.appeared)
        }
        waitFor(subject.state.loadingState == .data([]))
        task.cancel()

        XCTAssertFalse(subject.state.canShowVaultFilter)
        XCTAssertFalse(subject.state.vaultFilterState.canShowVaultFilter)
        XCTAssertEqual(subject.state.vaultFilterState.vaultFilterOptions, [])
    }

    /// `perform(_:)` with `appeared` determines whether the vault filter can be shown based on
    /// policy settings.
    @MainActor
    func test_perform_appeared_policyCanShowVaultFilterEnabled() {
        vaultRepository.canShowVaultFilter = true
        subject.state.organizations = [.fixture()]

        let task = Task {
            await subject.perform(.appeared)
        }
        waitFor(subject.state.loadingState == .data([]))
        task.cancel()

        XCTAssertTrue(subject.state.canShowVaultFilter)
        XCTAssertTrue(subject.state.vaultFilterState.canShowVaultFilter)
        XCTAssertEqual(
            subject.state.vaultFilterState.vaultFilterOptions,
            [.allVaults, .myVault, .organization(.fixture())],
        )
    }

    /// `perform(_:)` with `.accessibilityMoreOptionsActionPressed` has the vault item more options
    /// helper perform the action directly.
    @MainActor
    func test_perform_accessibilityMoreOptionsActionPressed() async throws {
        let item = VaultListItem.fixture()
        await subject.perform(.accessibilityMoreOptionsActionPressed(item, .copyUsername))

        XCTAssertTrue(vaultItemMoreOptionsHelper.performActionCalled)
        XCTAssertEqual(vaultItemMoreOptionsHelper.performActionKind, .copyUsername)
        XCTAssertEqual(vaultItemMoreOptionsHelper.performActionItem, item)
        XCTAssertIdentical(vaultItemMoreOptionsHelper.performActionDelegate as AnyObject, subject)
        XCTAssertNotNil(vaultItemMoreOptionsHelper.performActionHandleDisplayToast)
        XCTAssertNotNil(vaultItemMoreOptionsHelper.performActionHandleOpenURL)

        let toast = Toast(title: Localizations.valueHasBeenCopied(Localizations.username))
        vaultItemMoreOptionsHelper.performActionHandleDisplayToast?(toast)
        XCTAssertEqual(subject.state.toast, toast)

        let url = URL.example
        vaultItemMoreOptionsHelper.performActionHandleOpenURL?(url)
        XCTAssertEqual(subject.state.url, url)
    }

    /// `perform(_:)` with `.morePressed` has the vault item more options helper display the alert.
    @MainActor
    func test_perform_morePressed() async throws {
        await subject.perform(.morePressed(.fixture()))

        XCTAssertTrue(vaultItemMoreOptionsHelper.showMoreOptionsAlertCalled)
        XCTAssertNotNil(vaultItemMoreOptionsHelper.showMoreOptionsAlertHandleDisplayToast)
        XCTAssertNotNil(vaultItemMoreOptionsHelper.showMoreOptionsAlertHandleOpenURL)

        let toast = Toast(title: Localizations.valueHasBeenCopied(Localizations.password))
        vaultItemMoreOptionsHelper.showMoreOptionsAlertHandleDisplayToast?(toast)
        XCTAssertEqual(subject.state.toast, toast)

        let url = URL.example
        vaultItemMoreOptionsHelper.showMoreOptionsAlertHandleOpenURL?(url)
        XCTAssertEqual(subject.state.url, url)
    }

    /// `perform(_:)` with `.morePressed` delegates to the Premium upgrade helper when the
    /// upgrade action is triggered.
    @MainActor
    func test_perform_morePressed_navigateToPremiumUpgrade() async throws {
        await subject.perform(.morePressed(.fixture()))

        let navigate = try XCTUnwrap(vaultItemMoreOptionsHelper.showMoreOptionsAlertHandlePremiumUpgrade)
        await navigate()
        try await waitForAsync { self.premiumUpgradeHelper.navigateToPremiumUpgradeCalled }

        XCTAssertTrue(premiumUpgradeHelper.navigateToPremiumUpgradeCalled)
    }

    /// `perform(_:)` with `.refreshed` requests a fetch sync update with the vault repository.
    func test_perform_refreshed() async {
        await subject.perform(.refresh)
        XCTAssertTrue(vaultRepository.fetchSyncCalled)
        XCTAssertFalse(try XCTUnwrap(vaultRepository.fetchSyncIsPeriodic))
    }

    /// `perform(_:)` with `.refreshed` records an error if applicable.
    @MainActor
    func test_perform_refreshed_error() async {
        vaultRepository.fetchSyncResult = .failure(BitwardenTestError.example)

        await subject.perform(.refresh)

        XCTAssertTrue(vaultRepository.fetchSyncCalled)
        XCTAssertEqual(coordinator.errorAlertsShown as? [BitwardenTestError], [.example])
        XCTAssertEqual(errorReporter.errors.last as? BitwardenTestError, .example)
    }

    /// `perform(.search)` with a keyword should indicate the search processor mediator that the filter changed.
    @MainActor
    func test_perform_search() async throws {
        subject.state.searchVaultFilterType = .organization(.fixture(id: "id1"))

        await subject.perform(.search("example"))

        XCTAssertEqual(
            searchProcessorMediator.updateFilterReceivedFilter,
            VaultListFilter(
                filterType: .organization(.fixture(id: "id1")),
                group: .login,
                searchText: "example",
            ),
        )
    }

    /// `perform(.search)` with a empty keyword should get empty search result.
    @MainActor
    func test_perform_search_emptyString() async {
        subject.state.searchResults = [.fixture(), .fixture()]

        await subject.perform(.search("   "))
        XCTAssertEqual(
            subject.state.searchResults,
            [],
        )
        XCTAssertFalse(searchProcessorMediator.updateFilterCalled)

        subject.state.searchResults = [.fixture(), .fixture()]

        await subject.perform(.search(""))
        XCTAssertEqual(
            subject.state.searchResults,
            [],
        )
        XCTAssertFalse(searchProcessorMediator.updateFilterCalled)
    }

    /// `perform(_:)` with `.streamOrganizations` updates the state's organizations whenever it changes.
    @MainActor
    func test_perform_streamOrganizations() {
        let task = Task {
            await subject.perform(.streamOrganizations)
        }

        let organizations = [
            Organization.fixture(id: "1", name: "Organization1"),
            Organization.fixture(id: "2", name: "Organization2"),
        ]

        vaultRepository.organizationsSubject.value = organizations

        waitFor { !subject.state.organizations.isEmpty }
        task.cancel()

        XCTAssertEqual(subject.state.organizations, organizations)
    }

    /// `perform(_:)` with `.streamOrganizations` records any errors.
    @MainActor
    func test_perform_streamOrganizations_error() {
        let task = Task {
            await subject.perform(.streamOrganizations)
        }

        vaultRepository.organizationsSubject.send(completion: .failure(BitwardenTestError.example))

        waitFor(!errorReporter.errors.isEmpty)
        task.cancel()

        XCTAssertEqual(errorReporter.errors.last as? BitwardenTestError, .example)
    }

    /// `perform(_:)` with `.streamShowWebIcons` requests the value of the show
    /// web icons parameter from the state service.
    @MainActor
    func test_perform_streamShowWebIcons() {
        let task = Task {
            await subject.perform(.streamShowWebIcons)
        }

        stateService.showWebIconsSubject.send(false)
        waitFor(subject.state.showWebIcons == false)

        task.cancel()
    }

    /// `perform(_:)` with `.itemPressed` on a cipher navigates to the `.viewItem` route.
    @MainActor
    func test_perform_itemPressed_cipher() async throws {
        let cipherListView = CipherListView.fixture(id: "id")

        await subject.perform(.itemPressed(.fixture(cipherListView: cipherListView)))
        try await waitForAsync { !self.coordinator.routes.isEmpty }

        XCTAssertEqual(coordinator.routes.last, .viewItem(id: "id", masterPasswordRepromptCheckCompleted: true))
        XCTAssertTrue(coordinator.contexts.last is VaultGroupProcessor)
        XCTAssertEqual(masterPasswordRepromptHelper.repromptForMasterPasswordCipherListView, cipherListView)
    }

    /// `perform(_:)` with `.itemPressed` shows an alert when tapping on a cipher which failed to decrypt.
    @MainActor
    func test_perform_itemPressed_cipherDecryptionFailure() async throws {
        let cipherListView = CipherListView.fixture(name: Localizations.errorCannotDecrypt)
        let item = VaultListItem.fixture(cipherListView: cipherListView)

        await subject.perform(.itemPressed(item))

        let alert = try XCTUnwrap(coordinator.alertShown.last)
        XCTAssertEqual(alert, .cipherDecryptionFailure(cipherIds: ["1"]) { _ in })

        try await alert.tapAction(title: Localizations.copyErrorReport)
        XCTAssertEqual(
            pasteboardService.copyReceivedString,
            """
            \(Localizations.decryptionError)
            \(Localizations.bitwardenCouldNotDecryptThisVaultItemDescriptionLong)

            1
            """,
        )
    }

    /// `perform(_:)` with `.itemPressed` on a group navigates to the `.group` route.
    @MainActor
    func test_perform_itemPressed_group() async {
        await subject.perform(.itemPressed(VaultListItem(id: "1", itemType: .group(.card, 2))))
        XCTAssertEqual(coordinator.routes.last, .group(.card, filter: .allVaults))
    }

    /// `perform(_:)` with `.itemPressed` navigates to the `.viewItem` route.
    @MainActor
    func test_perform_itemPressed_totp() async throws {
        let cipherListView = CipherListView.fixture()
        let totpItem = VaultListItem.fixtureTOTP(totp: .fixture(cipherListView: cipherListView))

        await subject.perform(.itemPressed(totpItem))
        try await waitForAsync { !self.coordinator.routes.isEmpty }

        XCTAssertEqual(coordinator.routes.last, .viewItem(id: totpItem.id, masterPasswordRepromptCheckCompleted: true))
        XCTAssertTrue(coordinator.contexts.last is VaultGroupProcessor)
        XCTAssertEqual(masterPasswordRepromptHelper.repromptForMasterPasswordCipherListView, cipherListView)
    }

    /// `onNewSearchResults(data:)` closure from search mediator should update search results in state.
    @MainActor
    func test_onNewSearchResults_updatesState() async {
        subject.receive(.searchStateChanged(isSearching: true))

        await searchProcessorMediator.startSearchingReceivedArguments?.onNewSearchResults(
            VaultListData(
                sections: [
                    VaultListSection(
                        id: "SearchResults",
                        items: [
                            VaultListItem(cipherListView: .fixture(name: "Result 1")),
                            VaultListItem(cipherListView: .fixture(name: "Result 2")),
                            VaultListItem(cipherListView: .fixture(name: "Result 3")),
                        ].compactMap(\.self),
                        name: "Search Results",
                    ),
                ],
            ),
        )

        assertInlineSnapshot(of: subject.state.searchResults.dump(), as: .lines) {
            """
            - Cipher: Result 1
            - Cipher: Result 2
            - Cipher: Result 3
            """
        }
    }

    /// `onNewSearchResults(data:)` closure from search mediator updates the state's search to empty
    /// when there are no sections in the data.
    @MainActor
    func test_onNewSearchResults_noSections() async {
        subject.receive(.searchStateChanged(isSearching: true))

        await searchProcessorMediator.startSearchingReceivedArguments?.onNewSearchResults(
            VaultListData(
                sections: [],
            ),
        )

        assertInlineSnapshot(of: subject.state.searchResults.dump(), as: .lines) {
            """
            (empty)
            """
        }
    }

    /// `onNewSearchResults(data:)` closure from search mediator should update search results in state
    /// when TOTP expired.
    @MainActor
    func test_onNewSearchResults_expiredTOTP() async throws { // swiftlint:disable:this function_body_length
        let loginListView = LoginListView.fixture(totp: .standardTotpKey)
        let refreshed = VaultListItem(
            id: "1",
            itemType: .totp(
                name: "refreshed totp",
                totpModel: .init(
                    id: "1",
                    cipherListView: .fixture(type: .login(loginListView)),
                    requiresMasterPassword: false,
                    totpCode: .init(
                        code: "654321",
                        codeGenerationDate: timeProvider.presentTime,
                        period: 30,
                    ),
                ),
            ),
        )
        vaultRepository.refreshTOTPCodesResult = .success(
            [
                refreshed,
            ],
        )

        let expired = VaultListItem(
            id: "1",
            itemType: .totp(
                name: "expiredTOTP",
                totpModel: .init(
                    id: "1",
                    cipherListView: .fixture(type: .login(loginListView)),
                    requiresMasterPassword: false,
                    totpCode: .init(
                        code: "098765",
                        codeGenerationDate: timeProvider.presentTime
                            .addingTimeInterval(-1.5),
                        period: 30,
                    ),
                ),
            ),
        )
        let stable = VaultListItem(
            id: "2",
            itemType: .totp(
                name: "stableTOTP",
                totpModel: .init(
                    id: "1",
                    cipherListView: .fixture(type: .login(loginListView)),
                    requiresMasterPassword: false,
                    totpCode: .init(
                        code: "111222",
                        codeGenerationDate: timeProvider.presentTime,
                        period: 30,
                    ),
                ),
            ),
        )

        subject.receive(.searchStateChanged(isSearching: true))

        await searchProcessorMediator.startSearchingReceivedArguments?.onNewSearchResults(
            VaultListData(
                sections: [
                    VaultListSection(
                        id: "",
                        items: [expired, stable],
                        name: "",
                    ),
                ],
            ),
        )

        try await waitForAsync {
            !self.vaultRepository.refreshedTOTPCodes.isEmpty
        }
        XCTAssertEqual(
            vaultRepository.refreshedTOTPCodes,
            [expired],
        )
        let expectedRefresh = [
            refreshed,
            stable,
        ]
        try await waitForAsync {
            self.subject.state.searchResults == expectedRefresh
        }
    }

    /// `onNewSearchResults(data:)` closure from search mediator should update search results in state
    /// but refreshing TOTP throws.
    @MainActor
    func test_onNewSearchResults_expiredTOTP_error() async throws { // swiftlint:disable:this function_body_length
        let loginListView = LoginListView.fixture(totp: .standardTotpKey)
        vaultRepository.refreshTOTPCodesResult = .failure(BitwardenTestError.example)

        let expired = VaultListItem(
            id: "1",
            itemType: .totp(
                name: "expiredTOTP",
                totpModel: .init(
                    id: "1",
                    cipherListView: .fixture(type: .login(loginListView)),
                    requiresMasterPassword: false,
                    totpCode: .init(
                        code: "098765",
                        codeGenerationDate: timeProvider.presentTime
                            .addingTimeInterval(-1.5),
                        period: 30,
                    ),
                ),
            ),
        )
        let stable = VaultListItem(
            id: "2",
            itemType: .totp(
                name: "stableTOTP",
                totpModel: .init(
                    id: "1",
                    cipherListView: .fixture(type: .login(loginListView)),
                    requiresMasterPassword: false,
                    totpCode: .init(
                        code: "111222",
                        codeGenerationDate: timeProvider.presentTime,
                        period: 30,
                    ),
                ),
            ),
        )

        subject.receive(.searchStateChanged(isSearching: true))

        await searchProcessorMediator.startSearchingReceivedArguments?.onNewSearchResults(
            VaultListData(
                sections: [
                    VaultListSection(
                        id: "",
                        items: [expired, stable],
                        name: "",
                    ),
                ],
            ),
        )

        try await waitForAsync {
            !self.vaultRepository.refreshedTOTPCodes.isEmpty
        }
        XCTAssertEqual(
            vaultRepository.refreshedTOTPCodes,
            [expired],
        )

        // Ensure that even after a delay, the searchResults are not refreshed,
        //  given the error.
        var didWait = false
        let delay = Task {
            try await Task.sleep(nanoseconds: (1 * NSEC_PER_SEC) / 4)
            didWait = true
        }
        try await waitForAsync { didWait }
        delay.cancel()

        XCTAssertEqual(
            subject.state.searchResults,
            [
                expired,
                stable,
            ],
        )
    }

    /// `receive(_:)` with `.addItemPressed` navigates to the `.addItem` route with the correct group.
    @MainActor
    func test_receive_addItemPressed() {
        subject.state.group = .card
        subject.receive(.addItemPressed(.card))
        XCTAssertEqual(coordinator.routes.last, .addItem(group: .card, type: .card))
        XCTAssertTrue(coordinator.contexts.last is VaultGroupProcessor)
    }

    /// `receive(_:)` with `.addItemPressed` navigates to the `.addItem` route with the correct group.
    @MainActor
    func test_receive_addItemPressed_default() {
        let group = VaultListGroup.folder(id: "1", name: "Folder")
        subject.state.group = group
        subject.receive(.addItemPressed(nil))
        XCTAssertEqual(coordinator.routes.last, .addItem(group: group, type: .login))
        XCTAssertTrue(coordinator.contexts.last is VaultGroupProcessor)
    }

    /// `receive(_:)` with `.addItemPressed` navigates to the `.addItem` route with an organization
    /// group.
    @MainActor
    func test_receive_addItemPressed_collection() {
        let group = VaultListGroup.collection(id: "1", name: "Team A", organizationId: "12345")
        subject.state.group = group
        subject.receive(.addItemPressed(.secureNote))
        XCTAssertEqual(coordinator.routes.last, .addItem(group: group, type: .secureNote))
        XCTAssertTrue(coordinator.contexts.last is VaultGroupProcessor)
    }

    /// `receive(_:)` with `.addItemPressed` when an organization was selected in the vault filter
    /// navigates to the `.addItem` route with the corresponding organization id.
    @MainActor
    func test_receive_addItemPressed_organizationFilter() {
        subject = VaultGroupProcessor(
            coordinator: coordinator.asAnyCoordinator(),
            masterPasswordRepromptHelper: masterPasswordRepromptHelper,
            services: ServiceContainer.withMocks(
                errorReporter: errorReporter,
                pasteboardService: pasteboardService,
                premiumStatusService: premiumStatusService,
                searchProcessorMediatorFactory: searchProcessorMediatorFactory,
                timeProvider: timeProvider,
                vaultRepository: vaultRepository,
            ),
            state: VaultGroupState(
                group: .login,
                searchVaultFilterType: .allVaults,
                vaultFilterType: .organization(.fixture(id: "organization-1")),
            ),
            vaultItemMoreOptionsHelper: vaultItemMoreOptionsHelper,
        )

        subject.receive(.addItemPressed(.login))

        XCTAssertEqual(
            coordinator.routes.last,
            .addItem(group: .login, organizationId: "organization-1", type: .login),
        )
        XCTAssertTrue(coordinator.contexts.last is VaultGroupProcessor)
    }

    /// TOTP Code expiration updates the state's TOTP codes.
    @MainActor
    func test_receive_appeared_totpExpired_single() throws {
        let result = VaultListItem.fixtureTOTP(
            totp: .fixture(
                totpCode: .init(
                    code: "",
                    codeGenerationDate: .init(year: 2023, month: 12, day: 31),
                    period: 30,
                ),
            ),
        )
        let resultSection = VaultListSection(id: "", items: [result], name: "Items")
        let newResult = VaultListItem.fixtureTOTP(
            totp: .fixture(
                totpCode: .init(
                    code: "345678",
                    codeGenerationDate: Date(),
                    period: 30,
                ),
            ),
        )
        let newResultSection = VaultListSection(id: "", items: [newResult], name: "Items")
        vaultRepository.refreshTOTPCodesResult = .success([newResult])
        let task = Task {
            await subject.perform(.appeared)
        }
        vaultRepository.vaultListSubject.send(VaultListData(sections: [resultSection]))
        waitFor(!vaultRepository.refreshedTOTPCodes.isEmpty)
        waitFor(subject.state.loadingState.data == [newResultSection])
        task.cancel()
        XCTAssertEqual([result], vaultRepository.refreshedTOTPCodes)
        let first = try XCTUnwrap(subject.state.loadingState.data?.first)
        XCTAssertEqual(first, newResultSection)
    }

    /// TOTP Code expiration updates the state's TOTP codes.
    @MainActor
    func test_receive_appeared_totpExpired_multi() throws { // swiftlint:disable:this function_body_length
        subject = VaultGroupProcessor(
            coordinator: coordinator.asAnyCoordinator(),
            masterPasswordRepromptHelper: masterPasswordRepromptHelper,
            services: ServiceContainer.withMocks(
                errorReporter: errorReporter,
                pasteboardService: pasteboardService,
                premiumStatusService: premiumStatusService,
                searchProcessorMediatorFactory: searchProcessorMediatorFactory,
                timeProvider: timeProvider,
                vaultRepository: vaultRepository,
            ),
            state: VaultGroupState(
                searchVaultFilterType: .allVaults,
                vaultFilterType: .allVaults,
            ),
            vaultItemMoreOptionsHelper: vaultItemMoreOptionsHelper,
        )
        let olderThanIntervalResult = VaultListItem.fixtureTOTP(
            totp: .fixture(
                id: "olderThanIntervalResult",
                totpCode: .init(
                    code: "olderThanIntervalResult",
                    codeGenerationDate: fixedDate.addingTimeInterval(-31.0),
                    period: 30,
                ),
            ),
        )
        let shortExpirationResult = VaultListItem.fixtureTOTP(
            totp: .fixture(
                id: "shortExpirationResult",
                totpCode: .init(
                    code: "shortExpirationResult",
                    codeGenerationDate: Date(year: 2023, month: 12, day: 31, minute: 0, second: 24),
                    period: 30,
                ),
            ),
        )
        let veryOldResult = VaultListItem.fixtureTOTP(
            totp: .fixture(
                id: "veryOldResult",
                totpCode: .init(
                    code: "veryOldResult",
                    codeGenerationDate: fixedDate.addingTimeInterval(-40.0),
                    period: 30,
                ),
            ),
        )
        let expectedUpdate1 = VaultListItem.fixtureTOTP(
            totp: .fixture(
                id: "olderThanIntervalResult",
                totpCode: .init(
                    code: "olderThanIntervalResult",
                    codeGenerationDate: fixedDate,
                    period: 30,
                ),
            ),
        )
        let expectedUpdate2 = VaultListItem.fixtureTOTP(
            totp: .fixture(
                id: "shortExpirationResult",
                totpCode: .init(
                    code: "shortExpirationResult",
                    codeGenerationDate: fixedDate,
                    period: 30,
                ),
            ),
        )
        let expectedUpdate3 = VaultListItem.fixtureTOTP(
            totp: .fixture(
                id: "veryOldResult",
                totpCode: .init(
                    code: "veryOldResult",
                    codeGenerationDate: fixedDate,
                    period: 30,
                ),
            ),
        )
        let newResults: [VaultListItem] = [
            expectedUpdate1,
            expectedUpdate2,
            expectedUpdate3,
            .fixtureTOTP(
                totp: .fixture(
                    id: "New Result",
                    totpCode: .init(
                        code: "New Result",
                        codeGenerationDate: fixedDate,
                        period: 30,
                    ),
                ),
            ),
        ]
        vaultRepository.refreshTOTPCodesResult = .success(newResults)
        let task = Task {
            await subject.perform(.appeared)
        }
        let stableResult = VaultListItem.fixtureTOTP(
            totp: .fixture(
                id: "stableResult",
                totpCode: .init(
                    code: "stableResult",
                    codeGenerationDate: fixedDate.addingTimeInterval(2.0),
                    period: 30,
                ),
            ),
        )
        let vaultListSection = VaultListSection(
            id: "",
            items: [
                olderThanIntervalResult,
                shortExpirationResult,
                veryOldResult,
                stableResult,
            ],
            name: "Items",
        )
        vaultRepository.vaultListSubject.send(VaultListData(sections: [vaultListSection]))
        waitFor(!vaultRepository.refreshedTOTPCodes.isEmpty)
        task.cancel()

        XCTAssertEqual(fixedDate, vaultRepository.refreshedTOTPTime)
        XCTAssertEqual(
            [
                olderThanIntervalResult,
                shortExpirationResult,
                veryOldResult,
            ],
            vaultRepository.refreshedTOTPCodes
                .sorted { $0.id.localizedStandardCompare($1.id) == .orderedAscending },
        )
    }

    /// `receive(_:)` with `.clearURL` clears the url in the state.
    @MainActor
    func test_receive_clearURL() {
        subject.state.url = .example
        subject.receive(.clearURL)
        XCTAssertNil(subject.state.url)
    }

    /// `receive` with `.copyTOTPCode` copies the value with the pasteboard service.
    @MainActor
    func test_receive_copyTOTPCode() {
        subject.receive(.copyTOTPCode("123456"))
        XCTAssertEqual(pasteboardService.copyReceivedString, "123456")
        XCTAssertEqual(
            subject.state.toast,
            Toast(title: Localizations.valueHasBeenCopied(Localizations.verificationCode)),
        )
    }

    /// `receive(_:)` with `.searchTextChanged` and no value sets the state correctly.
    @MainActor
    func test_receive_searchTextChanged_withoutValue() {
        subject.state.searchText = "search"
        subject.receive(.searchTextChanged(""))
        XCTAssertEqual(subject.state.searchText, "")
    }

    /// `receive(_:)` with `.searchTextChanged` and a value sets the state correctly.
    @MainActor
    func test_receive_searchTextChanged_withValue() {
        subject.state.searchText = ""
        subject.receive(.searchTextChanged("search"))
        XCTAssertEqual(subject.state.searchText, "search")
    }

    /// `receive(_:)` with `.toastShown` updates the state's toast value.
    @MainActor
    func test_receive_toastShown() {
        let toast = Toast(title: "toast!")
        subject.receive(.toastShown(toast))
        XCTAssertEqual(subject.state.toast, toast)

        subject.receive(.toastShown(nil))
        XCTAssertNil(subject.state.toast)
    }

    /// `receive(_:)` with `.searchStateChanged(isSearching: false)` hides the profile switcher
    @MainActor
    func test_receive_searchTextChanged_false_clearsSearch() {
        subject.state.isSearching = true
        subject.state.searchText = "text"
        subject.state.searchResults = [
            .fixture(),
        ]
        subject.receive(.searchStateChanged(isSearching: false))

        XCTAssertTrue(subject.state.searchText.isEmpty)
        XCTAssertFalse(subject.state.isSearching)
        XCTAssertTrue(subject.state.searchResults.isEmpty)
    }

    /// `receive(_:)` with `.searchStateChanged(isSearching: true)` hides the profile switcher
    @MainActor
    func test_receive_searchStateChanged_true_setsSearch() {
        subject.state.isSearching = false
        subject.receive(.searchStateChanged(isSearching: true))

        XCTAssertTrue(subject.state.isSearching)
    }

    /// `receive(_:)` with `.searchVaultFilterChanged` updates the state correctly.
    @MainActor
    func test_receive_searchVaultFilterChanged() {
        let organization = Organization.fixture()

        subject.state.searchVaultFilterType = .myVault
        subject.receive(.searchVaultFilterChanged(.organization(organization)))

        XCTAssertEqual(subject.state.searchVaultFilterType, .organization(organization))
    }

    /// `receive(_:)` with `.totpCodeExpired` handles errors.
    @MainActor
    func test_receive_totpExpired_error() throws {
        subject = VaultGroupProcessor(
            coordinator: coordinator.asAnyCoordinator(),
            masterPasswordRepromptHelper: MockMasterPasswordRepromptHelper(),
            services: ServiceContainer.withMocks(
                errorReporter: errorReporter,
                pasteboardService: pasteboardService,
                premiumStatusService: premiumStatusService,
                searchProcessorMediatorFactory: searchProcessorMediatorFactory,
                vaultRepository: vaultRepository,
            ),
            state: VaultGroupState(
                searchVaultFilterType: .allVaults,
                vaultFilterType: .allVaults,
            ),
            vaultItemMoreOptionsHelper: vaultItemMoreOptionsHelper,
        )
        struct TestError: Error, Equatable {}
        let result = VaultListItem.fixtureTOTP(
            totp: .fixture(
                totpCode: .init(
                    code: "",
                    codeGenerationDate: .distantPast,
                    period: 30,
                ),
            ),
        )
        vaultRepository.refreshTOTPCodesResult = .failure(TestError())
        let task = Task {
            await subject.perform(.appeared)
        }
        vaultRepository.vaultListSubject.send(VaultListData(
            sections: [VaultListSection(id: "1", items: [result], name: "")],
        ))
        waitFor(!vaultRepository.refreshedTOTPCodes.isEmpty)
        waitFor(!errorReporter.errors.isEmpty)
        task.cancel()
        let first = try XCTUnwrap(errorReporter.errors.first as? TestError)
        XCTAssertEqual(first, TestError())
    }
}
