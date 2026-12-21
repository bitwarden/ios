import BitwardenKit
import BitwardenResources
import BitwardenSdk
import Combine
import Foundation

// MARK: - VaultGroupProcessor

/// A `Processor` that can process `VaultGroupAction`s and `VaultGroupEffect`s.
final class VaultGroupProcessor: StateProcessor<// swiftlint:disable:this type_body_length
    VaultGroupState,
    VaultGroupAction,
    VaultGroupEffect,
>, HasTOTPCodesSections {
    // MARK: Types

    typealias Services = HasAuthRepository
        & HasBillingRepository
        & HasBillingService
        & HasConfigService
        & HasEnvironmentService
        & HasErrorReporter
        & HasEventService
        & HasPasteboardService
        & HasPolicyService
        & HasPremiumStatusService
        & HasSearchProcessorMediatorFactory
        & HasStateService
        & HasSyncService
        & HasTimeProvider
        & HasVaultRepository

    // MARK: Delegates

    // MARK: Private Properties

    /// The `Coordinator` for this processor.
    private var coordinator: any Coordinator<VaultRoute, AuthAction>

    /// A monotonically increasing token used to discard stale results from overlapping
    /// `loadItemTypesUserCanCreate()` calls.
    private var itemTypesLoadGeneration = 0

    /// The helper to handle master password reprompts.
    private let masterPasswordRepromptHelper: MasterPasswordRepromptHelper

    /// The helper used to navigate to the Premium upgrade flow.
    lazy var premiumUpgradeHelper: PremiumUpgradeHelper = DefaultPremiumUpgradeHelper(
        services: services,
        coordinator: coordinator,
        setURL: { [weak self] url in self?.state.url = url },
    )

    /// The services for this processor.
    private var services: Services

    /// An object to manage TOTP code expirations and batch refresh calls for the group.
    private var groupTotpExpirationManager: TOTPExpirationManager?

    /// The mediator between processors and search publisher/subscription behavior.
    private let searchProcessorMediator: SearchProcessorMediator

    /// An object to manage TOTP code expirations and batch refresh calls for search results.
    private var searchTotpExpirationManager: TOTPExpirationManager?

    /// The helper to handle the more options menu for a vault item.
    private let vaultItemMoreOptionsHelper: VaultItemMoreOptionsHelper

    var vaultRepository: VaultRepository {
        services.vaultRepository
    }

    // MARK: Initialization

    /// Creates a new `VaultGroupProcessor`.
    ///
    /// - Parameters:
    ///   - coordinator: The `Coordinator` for this processor.
    ///   - masterPasswordRepromptHelper: The helper to handle master password reprompts.
    ///   - services: The services for this processor.
    ///   - state: The initial state of this processor.
    ///   - vaultItemMoreOptionsHelper: The helper to handle the more options menu for a vault item.
    ///
    init(
        coordinator: any Coordinator<VaultRoute, AuthAction>,
        masterPasswordRepromptHelper: MasterPasswordRepromptHelper,
        services: Services,
        state: VaultGroupState,
        vaultItemMoreOptionsHelper: VaultItemMoreOptionsHelper,
    ) {
        self.coordinator = coordinator
        self.masterPasswordRepromptHelper = masterPasswordRepromptHelper
        searchProcessorMediator = services.searchProcessorMediatorFactory.make()
        self.services = services
        self.vaultItemMoreOptionsHelper = vaultItemMoreOptionsHelper

        super.init(state: state)

        groupTotpExpirationManager = DefaultTOTPExpirationManager(
            timeProvider: services.timeProvider,
            onExpiration: { [weak self] expiredItems in
                guard let self else { return }
                Task {
                    await self.refreshTOTPCodes(for: expiredItems)
                }
            },
        )
        searchTotpExpirationManager = DefaultTOTPExpirationManager(
            timeProvider: services.timeProvider,
            onExpiration: { [weak self] expiredSearchItems in
                guard let self else { return }
                Task {
                    await self.refreshTOTPCodes(searchItems: expiredSearchItems)
                }
            },
        )
    }

    deinit {
        groupTotpExpirationManager?.cleanup()
        groupTotpExpirationManager = nil
    }

    // MARK: Methods

    override func perform(_ effect: VaultGroupEffect) async {
        switch effect {
        case let .accessibilityMoreOptionsActionPressed(item, kind):
            await performMoreOptionsAction(kind, for: item)
        case .appeared:
            await loadFeatureFlags()
            await loadHasPremiumAccount()
            await checkPersonalOwnershipPolicy()
            await loadItemTypesUserCanCreate()
            await streamVaultList()
        case let .itemPressed(item):
            handleItemTapped(item)
        case let .morePressed(item):
            await vaultItemMoreOptionsHelper.showMoreOptionsAlert(
                for: item,
                delegate: self,
                handleDisplayToast: { [weak self] toast in
                    self?.state.toast = toast
                },
                handleNavigateToPremiumUpgrade: { [weak self] in
                    await self?.navigateToPremiumUpgrade()
                },
                handleOpenURL: { [weak self] url in
                    self?.state.url = url
                },
            )
        case .refresh:
            await refreshVaultGroup()
        case let .search(text):
            await searchGroup(for: text)
        case .streamOrganizations:
            await streamOrganizations()
        case .streamShowWebIcons:
            for await value in await services.stateService.showWebIconsPublisher().values {
                state.showWebIcons = value
            }
        case .streamSyncComplete:
            await streamSyncComplete()
        }
    }

    override func receive(_ action: VaultGroupAction) {
        switch action {
        case let .addItemPressed(type):
            let type = type ?? CipherType(group: state.group) ?? .login
            coordinator.navigate(
                to: .addItem(
                    group: state.group,
                    organizationId: state.vaultFilterType.organizationId,
                    type: type,
                ),
                context: self,
            )
        case .clearURL:
            state.url = nil
        case let .copyTOTPCode(code):
            services.pasteboardService.copy(code)
            state.toast = Toast(title: Localizations.valueHasBeenCopied(Localizations.verificationCode))
        case .restartPremiumSubscription:
            state.url = services.environmentService.upgradeToPremiumURL
        case let .searchStateChanged(isSearching):
            if !isSearching {
                state.searchText = ""
                state.searchResults = []
                searchProcessorMediator.stopSearching()
                searchTotpExpirationManager?.configureTOTPRefreshScheduling(for: [])
            }
            searchProcessorMediator.startSearching(mode: nil) { [weak self] data in
                self?.searchResultsReceived(data: data)
            }
            state.isSearching = isSearching
        case let .searchTextChanged(newValue):
            state.searchText = newValue
        case let .searchVaultFilterChanged(newValue):
            state.searchVaultFilterType = newValue
        case let .toastShown(newValue):
            state.toast = newValue
        }
    }

    // MARK: Private Methods

    /// Checks if the personal ownership policy is enabled.
    ///
    private func checkPersonalOwnershipPolicy() async {
        let isPersonalOwnershipDisabled = await services.policyService.policyAppliesToUser(.personalOwnership)
        state.isPersonalOwnershipDisabled = isPersonalOwnershipDisabled
        state.canShowVaultFilter = await services.vaultRepository.canShowVaultFilter()
    }

    /// Loads the feature flags required for this processor.
    private func loadFeatureFlags() async {
        state.isVfo1FoundationFeatureFlagEnabled = await services.configService.getFeatureFlag(.vfo1Foundation)
    }

    /// Loads whether the current account has Premium subscription.
    ///
    private func loadHasPremiumAccount() async {
        state.hasPremium = await services.premiumStatusService.doesActiveAccountHavePremium()
    }

    /// Checks available item types user can create.
    ///
    @MainActor
    private func loadItemTypesUserCanCreate() async {
        itemTypesLoadGeneration += 1
        let generation = itemTypesLoadGeneration
        let itemTypes = await vaultRepository.getItemTypesUserCanCreate()
        guard generation == itemTypesLoadGeneration else { return } // A newer call superseded this one.
        state.itemTypesUserCanCreate = itemTypes
    }

    /// Dismisses the Premium upgrade action card and persists the banner-dismissed preference.
    ///
    private func dismissPremiumUpgradeActionCard() async {
        do {
            try await services.billingService.setPremiumUpgradeBannerDismissed()
        } catch {
            services.errorReporter.log(error: error)
        }
    }

    /// Handles the user tapping a vault list item to open it.
    ///
    /// - Parameter item: The item that was tapped.
    ///
    private func handleItemTapped(_ item: VaultListItem) {
        switch item.itemType {
        case let .cipher(cipherListView, _):
            if cipherListView.isDecryptionFailure, let cipherId = cipherListView.id {
                coordinator.showAlert(.cipherDecryptionFailure(cipherIds: [cipherId]) { stringToCopy in
                    self.services.pasteboardService.copy(stringToCopy)
                })
            } else {
                navigateToViewItem(cipherListView: cipherListView, id: item.id)
            }
        case let .group(group, _):
            coordinator.navigate(to: .group(group, filter: state.vaultFilterType))
        case let .totp(_, model):
            navigateToViewItem(cipherListView: model.cipherListView, id: model.id)
        }
    }

    /// Navigates to the Premium upgrade flow. Uses the in-app upgrade path when available;
    /// otherwise opens the web vault upgrade URL as a fallback.
    ///
    private func navigateToPremiumUpgrade() async {
        await premiumUpgradeHelper.navigateToPremiumUpgrade(onConfirmed: { [weak self] in
            await self?.refreshVaultGroup()
        })
    }

    /// Performs the more-options action identified by `kind` for the given vault item, activated
    /// via a VoiceOver custom accessibility action.
    ///
    /// - Parameters:
    ///   - kind: The kind of more-options action to perform.
    ///   - item: The vault list item to perform the action on.
    ///
    private func performMoreOptionsAction(_ kind: MoreOptionsActionKind, for item: VaultListItem) async {
        await vaultItemMoreOptionsHelper.performMoreOptionsAction(
            kind,
            for: item,
            delegate: self,
            handleDisplayToast: { [weak self] toast in
                self?.state.toast = toast
            },
            handleNavigateToPremiumUpgrade: { [weak self] in
                await self?.navigateToPremiumUpgrade()
            },
            handleOpenURL: { [weak self] url in
                self?.state.url = url
            },
        )
    }

    /// Navigates to the view item view for the specified cipher. If the cipher requires master
    /// password reprompt, this will prompt the user before navigation.
    ///
    /// - Parameters:
    ///     - cipherListView: The cipher list view item for the cipher that will be shown in the view item view.
    ///     - id: The cipher's identifier.
    ///
    private func navigateToViewItem(cipherListView: CipherListView, id: String) {
        Task {
            await masterPasswordRepromptHelper.repromptForMasterPasswordIfNeeded(cipherListView: cipherListView) {
                self.coordinator.navigate(
                    to: .viewItem(id: id, masterPasswordRepromptCheckCompleted: true),
                    context: self,
                )
            }
        }
    }

    /// Refreshes the vault group's TOTP Codes.
    ///
    private func refreshTOTPCodes(for items: [VaultListItem]) async {
        guard case let .data(currentSections) = state.loadingState else { return }
        do {
            let updatedSections = try await refreshTOTPCodes(
                for: items,
                in: currentSections,
                using: groupTotpExpirationManager,
            )
            state.loadingState = .data(updatedSections)
        } catch {
            services.errorReporter.log(error: error)
        }
    }

    /// Refreshes TOTP Codes for the search results.
    ///
    private func refreshTOTPCodes(searchItems: [VaultListItem]) async {
        let currentSearchResults = state.searchResults
        do {
            let updatedSections = try await refreshTOTPCodes(
                for: searchItems,
                in: [
                    VaultListSection(id: "", items: currentSearchResults, name: ""),
                ],
                using: searchTotpExpirationManager,
            )
            state.searchResults = updatedSections[0].items
        } catch {
            services.errorReporter.log(error: error)
        }
    }

    /// Refreshes the vault group's contents.
    ///
    private func refreshVaultGroup() async {
        do {
            try await services.vaultRepository.fetchSync(
                forceSync: true,
                isPeriodic: false,
            )
        } catch {
            await coordinator.showErrorAlert(error: error)
            services.errorReporter.log(error: error)
        }
    }

    /// Searches the vault using the provided string and sets to state any matching results.
    ///
    /// - Parameter searchText: The string to use when searching the vault.
    ///
    private func searchGroup(for searchText: String) async {
        guard !searchText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
            state.searchResults = []
            return
        }

        searchProcessorMediator.updateFilter(
            VaultListFilter(
                filterType: state.searchVaultFilterType,
                group: state.group,
                searchText: searchText,
            ),
        )
    }

    /// Function to be called when new search results are received.
    /// - Parameters:
    ///     - data: The new search results data.
    ///
    private func searchResultsReceived(data: VaultListData) {
        let items = data.sections.first?.items ?? []
        state.searchResults = items
        searchTotpExpirationManager?.configureTOTPRefreshScheduling(for: state.searchResults)
    }

    /// Streams the user's organizations.
    private func streamOrganizations() async {
        do {
            for try await organizations in try await services.vaultRepository.organizationsPublisher() {
                state.organizations = organizations
            }
        } catch {
            services.errorReporter.log(error: error)
        }
    }

    /// Streams sync-complete events to keep up-to-date sync-related features here.
    private func streamSyncComplete() async {
        for await _ in services.syncService.syncCompletePublisher() {
            await loadItemTypesUserCanCreate()
        }
    }

    /// Stream the vault list.
    private func streamVaultList() async {
        do {
            for try await vaultList in try await services.vaultRepository.vaultListPublisher(
                filter: VaultListFilter(filterType: state.vaultFilterType, group: state.group),
            ) {
                groupTotpExpirationManager?.configureTOTPRefreshScheduling(for: vaultList.sections.flatMap(\.items))
                state.loadingState = .data(vaultList.sections)
            }
        } catch {
            services.errorReporter.log(error: error)
        }
    }
}

// MARK: - CipherItemOperationDelegate

extension VaultGroupProcessor: CipherItemOperationDelegate {
    // MARK: Methods

    func didFinishAddingItem(id: String, type: CipherType) {
        coordinator.navigate(
            to: .viewItem(id: id, masterPasswordRepromptCheckCompleted: true, toastTitle: type.savedToastTitle),
            context: self,
        )
    }

    func itemArchived() {
        displayToastAndRefresh(toastTitle: Localizations.itemMovedToArchive)
    }

    func itemDeleted() {
        displayToastAndRefresh(toastTitle: Localizations.itemDeleted)
    }

    func itemSoftDeleted() {
        displayToastAndRefresh(toastTitle: Localizations.itemSoftDeleted)
    }

    func itemRestored() {
        displayToastAndRefresh(toastTitle: Localizations.itemRestored)
    }

    func itemUnarchived() {
        displayToastAndRefresh(toastTitle: Localizations.itemMovedToVault)
    }

    func itemUpdated(type: CipherType) -> Bool {
        displayToastAndRefresh(toastTitle: type.savedToastTitle)
        return true
    }

    // MARK: Private methods

    /// Displays a toast and performs a refresh.
    ///
    /// - Parameter toastTitle: The title of the toast.
    func displayToastAndRefresh(toastTitle: String) {
        state.toast = Toast(title: toastTitle)
        Task {
            await perform(.refresh)
        }
    }
} // swiftlint:disable:this file_length
