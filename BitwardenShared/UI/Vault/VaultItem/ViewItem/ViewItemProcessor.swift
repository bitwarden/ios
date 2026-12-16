import BitwardenKit
import BitwardenResources
@preconcurrency import BitwardenSdk
import Foundation

// MARK: - ViewItemProcessor

/// A processor that can process `ViewItemAction`s.
///
final class ViewItemProcessor: StateProcessor<ViewItemState, ViewItemAction, ViewItemEffect>, Rehydratable {
    // MARK: Types

    typealias Services = HasAPIService
        & HasApplication
        & HasAuthRepository
        & HasBillingRepository
        & HasBillingService
        & HasConfigService
        & HasEnvironmentService
        & HasErrorReporter
        & HasEventService
        & HasPasteboardService
        & HasRehydrationHelper
        & HasStateService
        & HasVaultRepository

    // MARK: Subtypes

    /// An error case for ViewItemAction errors.
    enum ActionError: Error, Equatable {
        /// An action that requires data has been performed while loading.
        case dataNotLoaded(String)

        /// An error for bank account action handling
        case nonBankAccountTypeToggle(String)

        /// An error for card action handling
        case nonCardTypeToggle(String)

        /// An error for driver's license action handling
        case nonDriversLicenseTypeToggle(String)

        /// A password visibility toggle occurred when not possible.
        case nonLoginPasswordToggle(String)

        /// An error for passport action handling
        case nonPassportTypeToggle(String)

        /// An error for ssh key action handling
        case nonSshKeyTypeToggle(String)
    }

    // MARK: Public properties

    var rehydrationState: RehydrationState? {
        RehydrationState(target: .viewCipher(cipherId: itemId))
    }

    // MARK: Private Properties

    /// The helper used to download and preview an attachment.
    private let attachmentPreviewHelper: AttachmentPreviewHelper

    /// The `Coordinator` for this processor.
    private let coordinator: AnyCoordinator<VaultItemRoute, VaultItemEvent>

    /// The delegate that is notified when delete cipher item have occurred.
    private weak var delegate: CipherItemOperationDelegate?

    /// Whether the `windows-desktop-autotype-ga` feature flag is enabled.
    private var isAutotypeGAFeatureFlagEnabled = false

    /// Whether the `vfo1-foundation` feature flag is enabled.
    private var isVfo1FoundationFeatureFlagEnabled = false

    /// The ID of the item being viewed.
    private let itemId: String

    /// The services used by this processor.
    private let services: Services

    /// The url of the file most recently downloaded for the save file picker, which is deleted when this
    /// processor is deallocated.
    private var temporaryDownloadUrl: URL?

    /// The helper used to navigate to the Premium upgrade flow.
    lazy var premiumUpgradeHelper: PremiumUpgradeHelper = DefaultPremiumUpgradeHelper(
        services: services,
        coordinator: coordinator,
        setURL: { [weak self] url in self?.state.url = url },
    )

    /// The task that streams cipher details.
    private(set) var streamCipherDetailsTask: Task<Void, Never>?

    /// The helper to execute vault item actions.
    private let vaultItemActionHelper: VaultItemActionHelper

    // MARK: Initialization

    /// Creates a new `ViewItemProcessor`.
    ///
    /// - Parameters:
    ///   - attachmentPreviewHelper: The helper used to download and preview an attachment.
    ///   - coordinator: The `Coordinator` for this processor.
    ///   - delegate: The delegate that is notified when add/edit/delete cipher item have occurred.
    ///   - itemId: The id of the item that is being viewed.
    ///   - services: The services used by this processor.
    ///   - state: The initial state of this processor.
    ///   - vaultItemActionHelper: The helper to execute vault item actions.
    ///
    init(
        attachmentPreviewHelper: AttachmentPreviewHelper,
        coordinator: AnyCoordinator<VaultItemRoute, VaultItemEvent>,
        delegate: CipherItemOperationDelegate?,
        itemId: String,
        services: Services,
        state: ViewItemState,
        vaultItemActionHelper: VaultItemActionHelper,
    ) {
        self.attachmentPreviewHelper = attachmentPreviewHelper
        self.coordinator = coordinator
        self.delegate = delegate
        self.itemId = itemId
        self.services = services
        self.vaultItemActionHelper = vaultItemActionHelper

        super.init(state: state)

        Task {
            await self.services.rehydrationHelper.addRehydratableTarget(self)
        }
    }

    deinit {
        // When the view is dismissed, delete the file that this view downloaded. Other downloads are left alone.
        if let temporaryDownloadUrl {
            services.vaultRepository.removeTemporaryDownload(at: temporaryDownloadUrl)
        }
    }

    // MARK: Methods

    override func perform(_ effect: ViewItemEffect) async {
        switch effect {
        case .appeared:
            await loadFeatureFlags()
            streamCipherDetailsTask?.cancel()
            streamCipherDetailsTask = Task {
                await streamCipherDetails()
            }
        case .checkPasswordPressed:
            do {
                guard let password = state.loadingState.data?.cipher.login?.password else { return }
                let breachCount = try await services.apiService.checkDataBreaches(password: password)
                coordinator.showAlert(.dataBreachesCountAlert(count: breachCount))
            } catch {
                services.errorReporter.log(error: error)
            }
        case .archivedPressed:
            await archiveItem()
        case .deletePressed:
            guard case let .data(cipherState) = state.loadingState else { return }
            if cipherState.cipher.deletedDate == nil {
                await showSoftDeleteConfirmation(cipherState.cipher)
            } else {
                await showPermanentDeleteConfirmation(cipherState.cipher)
            }
        case .toggleDisplayMultipleCollections:
            toggleDisplayMultipleCollections()
        case .totpCodeExpired:
            await updateTOTPCode()
        case .unarchivePressed:
            await unarchiveItem()
        }
    }

    override func receive(_ action: ViewItemAction) { // swiftlint:disable:this function_body_length
        switch action {
        case let .bankAccountItemAction(bankAccountAction):
            handleBankAccountAction(bankAccountAction)
        case let .cardItemAction(cardAction):
            handleCardAction(cardAction)
        case .clearURL:
            state.url = nil
        case let .copyPressed(value, field):
            copyValue(value, field)
        case let .customFieldVisibilityPressed(customFieldState):
            guard case var .data(cipherState) = state.loadingState else {
                services.errorReporter.log(
                    error: ActionError.dataNotLoaded("Cannot toggle password for non-loaded item."),
                )
                return
            }
            cipherState.togglePasswordVisibility(for: customFieldState)
            state.loadingState = .data(cipherState)
            if !customFieldState.isPasswordVisible { // The state before we toggled it
                Task {
                    await services.eventService.collect(
                        eventType: .cipherClientToggledHiddenFieldVisible,
                        cipherId: cipherState.cipher.id,
                    )
                }
            }
        case .disappeared:
            streamCipherDetailsTask?.cancel()
            streamCipherDetailsTask = nil
        case .dismissPressed:
            coordinator.navigate(to: .dismiss())
        case let .attachmentTapped(attachment):
            guard case let .data(cipherState) = state.loadingState else { return }
            guard attachmentPreviewHelper.isPreviewAvailable else {
                Task { await downloadAttachmentIfAvailable(attachment, cipher: cipherState.cipher) }
                return
            }
            Task {
                await attachmentPreviewHelper.showPreview(
                    for: attachment,
                    cipher: cipherState.cipher,
                ) { [weak self] in
                    await self?.navigateToPremiumUpgrade()
                }
            }
        case let .downloadAttachment(attachment):
            guard case let .data(cipherState) = state.loadingState else { return }
            Task { await downloadAttachmentIfAvailable(attachment, cipher: cipherState.cipher) }
        case let .driversLicenseItemAction(action):
            handleDriversLicenseAction(action)
        case .editPressed:
            editItem()
        case let .morePressed(menuAction):
            handleMenuAction(menuAction)
        case let .passportItemAction(action):
            handlePassportAction(action)
        case .passwordVisibilityPressed:
            guard case var .data(cipherState) = state.loadingState else {
                services.errorReporter.log(
                    error: ActionError.dataNotLoaded("Cannot toggle password for non-loaded item."),
                )
                return
            }
            guard case .login = cipherState.type else {
                services.errorReporter.log(
                    error: ActionError.nonLoginPasswordToggle("Cannot toggle password for non-login item."),
                )
                return
            }
            cipherState.loginState.isPasswordVisible.toggle()
            state.loadingState = .data(cipherState)
            if cipherState.loginState.isPasswordVisible {
                Task {
                    await services.eventService.collect(
                        eventType: .cipherClientToggledPasswordVisible,
                        cipherId: cipherState.cipher.id,
                    )
                }
            }
        case .passwordHistoryPressed:
            guard let passwordHistory = state.passwordHistory else { return }
            coordinator.navigate(to: .passwordHistory(passwordHistory))
        case .premiumSubscriptionRequiredTapped:
            Task {
                let isInAppUpgradeAvailable = await services.billingRepository.isInAppUpgradeAvailable()
                coordinator.showAlert(
                    .totpPremiumRequired(
                        isInAppUpgradeAvailable: isInAppUpgradeAvailable,
                        action: { [weak self] in
                            await self?.navigateToPremiumUpgrade()
                        },
                    ),
                )
            }
        case let .sshKeyItemAction(sshKeyAction):
            handleSSHKeyAction(sshKeyAction)
        case let .toastShown(newValue):
            state.toast = newValue
        case .ssnVisibilityPressed:
            guard case var .data(cipherState) = state.loadingState else {
                services.errorReporter.log(
                    error: ActionError.dataNotLoaded("Cannot toggle ssn for non-loaded item."),
                )
                return
            }
            cipherState.identityState.showSocialSecurityNumber.toggle()
            state.loadingState = .data(cipherState)
            return
        }
    }
}

private extension ViewItemProcessor {
    // MARK: Private Methods

    /// Archives a cipher.
    ///
    private func archiveItem() async {
        guard case let .data(cipherState) = state.loadingState else { return }
        await vaultItemActionHelper.archive(cipher: cipherState.cipher) { [weak self] in
            await self?.navigateToPremiumUpgrade()
        } completionHandler: { [weak self, delegate] in
            self?.dismiss { delegate?.itemArchived() }
        }
    }

    /// Navigates to the Premium upgrade flow. Uses the in-app upgrade path when available;
    /// otherwise opens the web vault upgrade URL as a fallback.
    ///
    private func navigateToPremiumUpgrade() async {
        await premiumUpgradeHelper.navigateToPremiumUpgrade()
    }

    /// Navigates to the clone item view. If the cipher contains FIDO2 credentials, an alert is
    /// shown confirming that the user wants to proceed cloning the cipher without a FIDO2 credential.
    ///
    /// - Parameter cipher: The cipher to clone.
    ///
    private func cloneItem(_ cipher: CipherView) async {
        let hasPremium = await services.vaultRepository.doesActiveAccountHavePremium()
        if cipher.login?.fido2Credentials?.isEmpty == false {
            coordinator.showAlert(.confirmCloneExcludesFido2Credential {
                self.coordinator.navigate(to: .cloneItem(cipher: cipher, hasPremium: hasPremium), context: self)
            })
        } else {
            coordinator.navigate(to: .cloneItem(cipher: cipher, hasPremium: hasPremium), context: self)
        }
    }

    /// Present an alert to confirm downloading large attachments.
    ///
    /// - Parameter attachment: The attachment to download.
    ///
    private func confirmDownload(_ attachment: AttachmentView) {
        // If the attachment is larger than 10 MB, make the user confirm downloading it.
        if attachment.isLargeFile, let sizeName = attachment.sizeName {
            coordinator.showAlert(.confirmDownload(fileSize: sizeName) {
                await self.downloadAttachment(attachment)
            })
        } else {
            Task { await downloadAttachment(attachment) }
        }
    }

    /// Copies a value to the pasteboard and shows a toast for the field that was copied.
    ///
    /// - Parameters:
    ///   - value: The string to be copied.
    ///   - field: The field being copied.
    ///
    private func copyValue(_ value: String, _ field: CopyableField?) {
        guard case let .data(cipherState) = state.loadingState else {
            services.errorReporter.log(
                error: ActionError.dataNotLoaded("Cannot copy value for non-loaded item."),
            )
            return
        }

        services.pasteboardService.copy(value)

        let localizedFieldName = field?.localizedName ?? Localizations.value
        state.toast = Toast(title: Localizations.valueHasBeenCopied(localizedFieldName))
        if let event = field?.eventOnCopy {
            Task {
                await services.eventService.collect(
                    eventType: event,
                    cipherId: cipherState.cipher.id,
                )
            }
        }
    }

    /// Download the attachment.
    ///
    /// - Parameter attachment: The attachment to download.
    ///
    private func downloadAttachment(_ attachment: AttachmentView) async {
        defer { coordinator.hideLoadingOverlay() }
        do {
            guard case let .data(cipherState) = state.loadingState else { return }
            coordinator.showLoadingOverlay(LoadingOverlayState(title: Localizations.downloading))

            guard let temporaryUrl = try await services.vaultRepository.downloadAttachment(
                attachment,
                cipher: cipherState.cipher,
            ) else {
                return coordinator.showAlert(.defaultAlert(title: Localizations.unableToDownloadFile))
            }

            // If the app was backgrounded during the download, the cleanup of downloaded attachments has
            // already run, so delete the file instead of leaving it on disk while in the background.
            guard services.application?.applicationState != .background else {
                services.vaultRepository.removeTemporaryDownload(at: temporaryUrl)
                return
            }

            // Only the most recent download is kept, so delete the one it replaces.
            if let previousUrl = temporaryDownloadUrl, previousUrl != temporaryUrl {
                services.vaultRepository.removeTemporaryDownload(at: previousUrl)
            }
            temporaryDownloadUrl = temporaryUrl

            coordinator.hideLoadingOverlay()
            coordinator.navigate(to: .saveFile(temporaryUrl: temporaryUrl))
        } catch is CancellationError {
            // No-op: the active account changed during the download, so there's nothing to show the user.
        } catch {
            coordinator.showAlert(.defaultAlert(title: Localizations.unableToDownloadFile))
            services.errorReporter.log(error: error)
        }
    }

    /// Downloads the attachment, after confirming with the user if it's large, if the user has access to
    /// it. Attachments on items that aren't owned by an organization require Premium, so the Premium
    /// upgrade alert is shown instead if the user doesn't have access to Premium features.
    ///
    /// - Parameters:
    ///   - attachment: The attachment to download.
    ///   - cipher: The cipher that owns the attachment.
    ///
    private func downloadAttachmentIfAvailable(_ attachment: AttachmentView, cipher: CipherView) async {
        guard await services.vaultRepository.canAccessAttachments(for: cipher) else {
            let isInAppUpgradeAvailable = await services.billingRepository.isInAppUpgradeAvailable()
            coordinator.showAlert(.attachmentPreviewUnavailable(
                isInAppUpgradeAvailable: isInAppUpgradeAvailable,
                action: { [weak self] in
                    await self?.navigateToPremiumUpgrade()
                },
            ))
            return
        }
        confirmDownload(attachment)
    }

    /// Dismisses with an action.
    /// - Parameter action: Action to execute when dismissing this view.
    private func dismiss(action: @escaping () -> Void) {
        coordinator.navigate(to: .dismiss(DismissAction(action: action)))
    }

    /// Triggers the edit state for the item currently stored in `state`.
    ///
    private func editItem() {
        guard case let .data(cipherState) = state.loadingState,
              case let .existing(cipher) = cipherState.configuration else {
            return
        }
        Task {
            let hasPremium = await services.vaultRepository.doesActiveAccountHavePremium()
            coordinator.navigate(to: .editItem(cipher, hasPremium), context: self)
        }
    }

    /// Loads the feature flags required for this processor.
    private func loadFeatureFlags() async {
        isVfo1FoundationFeatureFlagEnabled = await services.configService.getFeatureFlag(.vfo1Foundation)
        isAutotypeGAFeatureFlagEnabled = await services.configService.getFeatureFlag(.windowsDesktopAutotypeGA)
    }

    /// Permanently deletes the item currently stored in `state`.
    ///
    private func permanentDeleteItem(id: String) async {
        await performOperationAndDismiss(
            loadingTitle: Localizations.deleting,
            operation: { try await self.services.vaultRepository.deleteCipher(id) },
            onDismiss: { [delegate] in delegate?.itemDeleted() },
        )
    }

    /// Soft deletes the item currently stored in `state`.
    ///
    private func softDeleteItem(_ cipher: CipherView) async {
        await performOperationAndDismiss(
            loadingTitle: Localizations.softDeleting,
            operation: { try await self.services.vaultRepository.softDeleteCipher(cipher) },
            onDismiss: { [delegate] in delegate?.itemSoftDeleted() },
        )
    }

    /// Handles `ViewBankAccountItemAction` events.
    ///
    /// - Parameter action: The action to handle.
    ///
    private func handleBankAccountAction(_ action: ViewBankAccountItemAction) {
        guard case var .data(cipherState) = state.loadingState else {
            services.errorReporter.log(
                error: ActionError.dataNotLoaded("Cannot handle bank account action without loaded data"),
            )
            return
        }
        guard case .bankAccount = cipherState.type else {
            services.errorReporter.log(
                error: ActionError.nonBankAccountTypeToggle(
                    "Cannot handle bank account action on non-bank account type",
                ),
            )
            return
        }
        switch action {
        case let .toggleAccountNumberVisibilityChanged(isVisible):
            cipherState.bankAccountItemState.isAccountNumberVisible = isVisible
            state.loadingState = .data(cipherState)
        case let .toggleIbanVisibilityChanged(isVisible):
            cipherState.bankAccountItemState.isIbanVisible = isVisible
            state.loadingState = .data(cipherState)
        case let .togglePinVisibilityChanged(isVisible):
            cipherState.bankAccountItemState.isPinVisible = isVisible
            state.loadingState = .data(cipherState)
        }
    }

    /// Handles `ViewCardItemAction` events.
    ///
    /// - Parameter cardAction: The action to handle.
    ///
    private func handleCardAction(_ cardAction: ViewCardItemAction) {
        guard case var .data(cipherState) = state.loadingState else {
            services.errorReporter.log(
                error: ActionError.dataNotLoaded("Cannot handle card action without loaded data"),
            )
            return
        }
        guard case .card = cipherState.type else {
            services.errorReporter.log(
                error: ActionError.nonCardTypeToggle("Cannot handle card action on non-card type"),
            )
            return
        }
        switch cardAction {
        case let .toggleCodeVisibilityChanged(isVisible):
            cipherState.cardItemState.isCodeVisible = isVisible
            state.loadingState = .data(cipherState)
            if isVisible {
                Task {
                    await services.eventService.collect(
                        eventType: .cipherClientToggledCardCodeVisible,
                        cipherId: cipherState.cipher.id,
                    )
                }
            }
        case let .toggleNumberVisibilityChanged(isVisible):
            cipherState.cardItemState.isNumberVisible = isVisible
            state.loadingState = .data(cipherState)
            if isVisible {
                Task {
                    await services.eventService.collect(
                        eventType: .cipherClientToggledCardNumberVisible,
                        cipherId: cipherState.cipher.id,
                    )
                }
            }
        }
    }

    /// Handles `ViewDriversLicenseItemAction` events.
    ///
    /// - Parameter action: The action to handle.
    ///
    private func handleDriversLicenseAction(_ action: ViewDriversLicenseItemAction) {
        guard case var .data(cipherState) = state.loadingState else {
            services.errorReporter.log(
                error: ActionError.dataNotLoaded("Cannot handle driver's license action without loaded data"),
            )
            return
        }
        guard case .driversLicense = cipherState.type else {
            services.errorReporter.log(
                error: ActionError.nonDriversLicenseTypeToggle(
                    "Cannot handle driver's license action on non-driver's license type",
                ),
            )
            return
        }
        switch action {
        case .toggleLicenseNumberVisibilityChanged:
            cipherState.driversLicenseItemState.isLicenseNumberVisible.toggle()
            state.loadingState = .data(cipherState)
        }
    }

    /// Handles an action associated with the `VaultItemManagementMenuAction` menu.
    ///
    /// - Parameter action: The action that was sent from the menu.
    ///
    private func handleMenuAction(_ action: VaultItemManagementMenuAction) {
        guard let cipher = state.loadingState.data?.cipher else {
            coordinator.showAlert(.defaultAlert(title: Localizations.anErrorHasOccurred))
            services.errorReporter.log(
                error: ActionError.dataNotLoaded("Cannot perform action on cipher until it's loaded."),
            )
            return
        }

        switch action {
        case .attachments:
            Task {
                await vaultItemActionHelper.showAttachments(cipher: cipher) { [weak self] in
                    await self?.navigateToPremiumUpgrade()
                }
            }
        case .clone:
            Task {
                await cloneItem(cipher)
            }
        case .editCollections:
            coordinator.navigate(to: .editCollections(cipher), context: self)
        case .moveToOrganization:
            coordinator.navigate(to: .moveToOrganization(cipher), context: self)
        case .restore:
            showRestoreItemConfirmation()
        }
    }

    /// Handles `ViewPassportItemAction` events.
    ///
    /// - Parameter action: The action to handle.
    ///
    private func handlePassportAction(_ action: ViewPassportItemAction) {
        guard case var .data(cipherState) = state.loadingState else {
            services.errorReporter.log(
                error: ActionError.dataNotLoaded("Cannot handle passport action without loaded data"),
            )
            return
        }
        guard case .passport = cipherState.type else {
            services.errorReporter.log(
                error: ActionError.nonPassportTypeToggle("Cannot handle passport action on non-passport type"),
            )
            return
        }
        switch action {
        case let .toggleNationalIdentificationNumberVisibilityChanged(isVisible):
            cipherState.passportItemState.isNationalIdentificationNumberVisible = isVisible
            state.loadingState = .data(cipherState)
        case let .togglePassportNumberVisibilityChanged(isVisible):
            cipherState.passportItemState.isPassportNumberVisible = isVisible
            state.loadingState = .data(cipherState)
        }
    }

    /// Handles `ViewSSHKeyItemAction` events.
    /// - Parameter sshKeyAction: The action to handle
    private func handleSSHKeyAction(_ sshKeyAction: ViewSSHKeyItemAction) {
        guard case var .data(cipherState) = state.loadingState else {
            services.errorReporter.log(
                error: ActionError.dataNotLoaded("Cannot handle SSH key action without loaded data"),
            )
            return
        }
        guard case .sshKey = cipherState.type else {
            services.errorReporter.log(
                error: ActionError.nonSshKeyTypeToggle("Cannot handle SSH key action on non SSH key type"),
            )
            return
        }
        switch sshKeyAction {
        case let .copyPressed(value, field):
            copyValue(value, field)
        case .privateKeyVisibilityPressed:
            cipherState.sshKeyState.isPrivateKeyVisible.toggle()
            state.loadingState = .data(cipherState)
            // TODO: PM-11977 Collect visibility toggled event
        }
    }

    /// Performs an operation and dismisses the view with an action.
    /// - Parameters:
    ///   - loadingTitle: The title of the loading overlay.
    ///   - operation: The operation to execute.
    ///   - onDismiss: The action to execute when dismissing.
    private func performOperationAndDismiss(
        loadingTitle: String,
        operation: () async throws -> Void,
        onDismiss: @escaping () -> Void,
    ) async {
        defer { coordinator.hideLoadingOverlay() }
        do {
            coordinator.showLoadingOverlay(.init(title: loadingTitle))
            try await operation()
            coordinator.navigate(to: .dismiss(DismissAction(action: onDismiss)))
        } catch {
            await coordinator.showErrorAlert(error: error)
            services.errorReporter.log(error: error)
        }
    }

    /// Restores the item currently stored in `state`.
    ///
    private func restoreItem(_ cipher: CipherView) async {
        await performOperationAndDismiss(
            loadingTitle: Localizations.restoring,
            operation: { try await self.services.vaultRepository.restoreCipher(cipher) },
            onDismiss: { [delegate] in delegate?.itemRestored() },
        )
    }

    /// Shows a permanent delete cipher confirmation alert.
    ///
    private func showPermanentDeleteConfirmation(_ cipher: CipherView) async {
        guard let id = cipher.id else { return }
        let alert = Alert.deleteCipherConfirmation(isSoftDelete: false) { [weak self] in
            guard let self else { return }
            await permanentDeleteItem(id: id)
        }
        coordinator.showAlert(alert)
    }

    /// Shows a soft delete cipher confirmation alert.
    ///
    private func showSoftDeleteConfirmation(_ cipher: CipherView) async {
        let alert = Alert.deleteCipherConfirmation(isSoftDelete: true) { [weak self] in
            guard let self else { return }
            await softDeleteItem(cipher)
        }
        coordinator.showAlert(alert)
    }

    /// Shows restore cipher confirmation alert.
    ///
    private func showRestoreItemConfirmation() {
        guard case let .data(cipherState) = state.loadingState else { return }
        let alert = Alert(
            title: Localizations.doYouReallyWantToRestoreCipher,
            message: nil,
            alertActions: [
                AlertAction(
                    title: Localizations.yes,
                    style: .default,
                    handler: { [weak self] _ in
                        guard let self else { return }
                        await restoreItem(cipherState.cipher)
                    },
                ),
                AlertAction(title: Localizations.cancel, style: .cancel),
            ],
        )
        coordinator.showAlert(alert)
    }

    /// Stream the cipher details.
    private func streamCipherDetails() async {
        do {
            await services.eventService.collect(eventType: .cipherClientViewed, cipherId: itemId)
            for try await cipher in try await services.vaultRepository.cipherDetailsPublisher(id: itemId) {
                guard let cipher else { continue }

                let hasPremium = await services.vaultRepository.doesActiveAccountHavePremium()
                let collections = try await services.vaultRepository.fetchCollections(includeReadOnly: true)
                var folder: FolderView?
                if let folderId = cipher.folderId {
                    folder = try await services.vaultRepository.fetchFolder(withId: folderId)
                }
                var organization: Organization?
                if let orgId = cipher.organizationId {
                    organization = try await services.vaultRepository.fetchOrganization(withId: orgId)
                }
                let ownershipOptions = try await services.vaultRepository
                    .fetchCipherOwnershipOptions(includePersonal: false)
                let showWebIcons = await services.stateService.getShowWebIcons()

                var totpState = LoginTOTPState(cipher.login?.totp)
                if let key = totpState.authKeyModel,
                   let updatedState = try? await services.vaultRepository.refreshTOTPCode(for: key) {
                    totpState = updatedState
                }

                guard var newState = ViewItemState(
                    cipherView: cipher,
                    hasPremium: hasPremium,
                    iconBaseURL: services.environmentService.iconsURL,
                ) else { continue }

                if case var .data(itemState) = newState.loadingState {
                    itemState.loginState.isAutotypeGAFeatureFlagEnabled = isAutotypeGAFeatureFlagEnabled
                    itemState.loginState.totpState = totpState
                    itemState.allUserCollections = collections
                    itemState.folderName = folder?.name
                    itemState.isPremiumTrialActive = await services.billingService.premiumTrialState().isActive
                    itemState.isVfo1FoundationFeatureFlagEnabled = isVfo1FoundationFeatureFlagEnabled
                    itemState.organizationName = organization?.name
                    itemState.ownershipOptions = ownershipOptions
                    itemState.showWebIcons = showWebIcons

                    newState.loadingState = .data(itemState)
                }

                // Carry over any toast, so that a toast shown in response to saving the item isn't
                // cleared out from under the user by the cipher update that the save triggers.
                newState.toast = state.toast
                state = newState
            }
        } catch {
            services.errorReporter.log(error: error)
        }
    }

    /// Toggles whether to show one or multiple collections the cipher belongs to, if any.
    private func toggleDisplayMultipleCollections() {
        guard case var .data(cipherState) = state.loadingState,
              !cipherState.cipherCollections.isEmpty else {
            return
        }

        cipherState.isShowingMultipleCollections.toggle()

        state.loadingState = .data(cipherState)
    }

    /// Unarchives cipher.
    ///
    private func unarchiveItem() async {
        guard case let .data(cipherState) = state.loadingState else { return }
        await vaultItemActionHelper.unarchive(cipher: cipherState.cipher) { [weak self, delegate] in
            self?.dismiss { delegate?.itemUnarchived() }
        }
    }
}

// MARK: TOTP

private extension ViewItemProcessor {
    /// Updates the TOTP code for the view.
    func updateTOTPCode() async {
        // Only update the code if the user has Premium and there is a valid TOTP key model.
        guard state.hasPremiumFeatures,
              case let .data(cipherItemState) = state.loadingState,
              let calculationKey = cipherItemState.loginState.totpState.authKeyModel
        else { return }
        do {
            // Get an updated TOTP code for the present key model.
            let newLoginTOTP = try await services.vaultRepository.refreshTOTPCode(for: calculationKey)

            // Don't update the state if the state is presently loading.
            guard case let .data(cipherItemState) = state.loadingState else { return }

            // Make a copy for the update.
            var updatedState = cipherItemState

            // Update the copy with the new TOTP state.
            updatedState.loginState.totpState = newLoginTOTP

            // Set the loading state with the updated model.
            state.loadingState = .data(updatedState)
        } catch {
            services.errorReporter.log(error: error)
        }
    }
}

// MARK: - CipherItemOperationDelegate

extension ViewItemProcessor: CipherItemOperationDelegate {
    func didFinishAddingItem(id: String, type: CipherType) {
        coordinator.navigate(to: .viewItem(id: id, toastTitle: type.savedToastTitle), context: delegate)
    }

    func itemArchived() {
        coordinator.navigate(to: .dismiss(DismissAction(action: { [delegate] in delegate?.itemArchived() })))
    }

    func itemDeleted() {
        coordinator.navigate(to: .dismiss(DismissAction(action: { [delegate] in delegate?.itemDeleted() })))
    }

    func itemRestored() {
        delegate?.itemRestored()
    }

    func itemSoftDeleted() {
        coordinator.navigate(to: .dismiss(DismissAction(action: { [delegate] in delegate?.itemSoftDeleted() })))
    }

    func itemUnarchived() {
        coordinator.navigate(to: .dismiss(DismissAction(action: { [delegate] in delegate?.itemUnarchived() })))
    }

    func itemUpdated(type: CipherType) -> Bool {
        state.toast = Toast(title: type.savedToastTitle)
        return true
    }
}

// MARK: - EditCollectionsProcessorDelegate

extension ViewItemProcessor: EditCollectionsProcessorDelegate {
    func didUpdateCipher() {
        let title = state.loadingState.data?.type.savedToastTitle ?? Localizations.itemUpdated
        state.toast = Toast(title: title)
    }
}

// MARK: - MoveToOrganizationProcessorDelegate

extension ViewItemProcessor: MoveToOrganizationProcessorDelegate {
    func didMoveCipher(_ cipher: CipherView, to organization: CipherOwner) {
        state.toast = Toast(title: Localizations.movedItemToOrg(cipher.name, organization.localizedName))
    }
} // swiftlint:disable:this file_length
