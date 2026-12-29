import BitwardenKit
import BitwardenResources
@preconcurrency import BitwardenSdk
import Foundation

// MARK: - AddEditSendItemProcessor

/// The processor used to manage state and handle actions for the add/edit send item screen.
///
class AddEditSendItemProcessor: // swiftlint:disable:this type_body_length
    StateProcessor<AddEditSendItemState, AddEditSendItemAction, AddEditSendItemEffect> {
    // MARK: Types

    typealias Services = HasAuthRepository
        & HasBillingRepository
        & HasBillingService
        & HasConfigService
        & HasEnvironmentService
        & HasErrorReporter
        & HasPasteboardService
        & HasPolicyService
        & HasReviewPromptService
        & HasSendRepository

    // MARK: Private Properties

    /// A block to execute the next time the toast is cleared. This value is cleared once the block
    /// is executed once.
    private var onNextToastClear: (() -> Void)?

    // MARK: Properties

    /// The `Coordinator` that handles navigation for this processor.
    let coordinator: AnyCoordinator<SendItemRoute, AuthAction>

    /// The helper used to navigate to the Premium upgrade flow.
    lazy var premiumUpgradeHelper: PremiumUpgradeHelper = DefaultPremiumUpgradeHelper(
        services: services,
        coordinator: coordinator,
        setURL: { [weak self] url in self?.state.url = url },
    )

    /// The services required by this processor.
    let services: Services

    // MARK: Initialization

    /// Creates a new `AddEditSendItemProcessor`.
    ///
    /// - Parameters:
    ///   - coordinator: The coordinator that handles navigation for this processor.
    ///   - services: The services required by this processor.
    ///   - state: The initial state of this processor.
    ///
    init(
        coordinator: AnyCoordinator<SendItemRoute, AuthAction>,
        services: Services,
        state: AddEditSendItemState,
    ) {
        self.coordinator = coordinator
        self.services = services
        super.init(state: state)
    }

    // MARK: Methods

    override func perform(_ effect: AddEditSendItemEffect) async {
        switch effect {
        case .copyLinkPressed:
            guard let sendView = state.originalSendView else { return }
            await copyLink(to: sendView)
        case .copyPasswordPressed:
            copyPassword()
        case .deletePressed:
            guard let sendView = state.originalSendView else { return }
            let alert = Alert.confirmationDestructive(title: Localizations.areYouSureDeleteSend) { [weak self] in
                await self?.deleteSend(sendView)
            }
            coordinator.showAlert(alert)
        case .loadData:
            await loadData()
        case let .profileSwitcher(profileEffect):
            await handle(profileEffect)
        case .removePassword:
            guard let sendView = state.originalSendView else { return }
            let alert = Alert.confirmationDestructive(
                title: Localizations.areYouSureRemoveSendPassword,
                destructiveTitle: Localizations.remove,
            ) { [weak self] in
                await self?.removePassword(sendView)
            }
            coordinator.showAlert(alert)
        case .savePressed:
            await saveSendItem()
        case .shareLinkPressed:
            guard let sendView = state.originalSendView else { return }
            await shareSaveURL(sendView)
        }
    }

    override func receive(_ action: AddEditSendItemAction) { // swiftlint:disable:this function_body_length
        switch action {
        case let .accessTypeChanged(newValue):
            // Check if non-Premium user is trying to select "Specific People"
            if newValue == .specificPeople, !state.hasPremium {
                showSpecificPeoplePremiumRequiredAlert()
                return
            }
            state.accessType = newValue
        case .addRecipientEmail:
            state.recipientEmails.append("")
            state.focusedRecipientEmailIndex = state.recipientEmails.count - 1
        case .chooseFilePressed:
            presentFileSelectionAlert()
        case .clearURL:
            state.url = nil
        case let .deletionDateChanged(newValue):
            state.deletionDate = newValue
        case .dismissPressed:
            coordinator.navigate(to: .cancel)
        case let .focusedRecipientEmailIndexChanged(newValue):
            guard state.focusedRecipientEmailIndex != newValue else { return }
            state.focusedRecipientEmailIndex = newValue
        case .generatePasswordPressed:
            guard !state.isPasswordFieldDisabled else { return }
            if state.password.isEmpty {
                coordinator.navigate(to: .generator, context: self)
            } else {
                presentReplacePasswordAlert()
            }
        case let .hideMyEmailChanged(newValue):
            state.isHideMyEmailOn = newValue
        case let .hideTextByDefaultChanged(newValue):
            state.isHideTextByDefaultOn = newValue
        case .optionsPressed:
            state.isOptionsExpanded.toggle()
        case let .passwordChanged(newValue):
            guard !state.isPasswordFieldDisabled else { return }
            state.password = newValue
        case let .passwordVisibleChanged(newValue):
            state.isPasswordVisible = newValue
        case let .profileSwitcher(profileAction):
            handle(profileAction)
        case let .recipientEmailChanged(index, value):
            guard index >= 0, index < state.recipientEmails.count else { return }
            state.recipientEmails[index] = value
        case let .removeRecipientEmail(index):
            guard index >= 0, index < state.recipientEmails.count else { return }
            if index == 0, state.recipientEmails.count == 1 {
                state.recipientEmails[0] = ""
            } else {
                state.recipientEmails.remove(at: index)
            }
            state.focusedRecipientEmailIndex = nil
        case let .maximumAccessCountStepperChanged(newValue):
            state.maximumAccessCount = newValue
            state.maximumAccessCountText = "\(state.maximumAccessCount)"
        case let .nameChanged(newValue):
            state.name = newValue
        case let .notesChanged(newValue):
            state.notes = newValue
        case let .textChanged(newValue):
            state.text = newValue
        case let .toastShown(toast):
            state.toast = toast
            if toast == nil {
                onNextToastClear?()
                onNextToastClear = nil
            }
        }
    }

    // MARK: Private Methods

    /// Copies the share link for the provided send.
    ///
    /// - Parameter sendView: The send to copy the link to.
    ///
    private func copyLink(to sendView: SendView) async {
        guard let url = try? await services.sendRepository.shareURL(for: sendView) else { return }

        services.pasteboardService.copy(url.absoluteString)
        state.toast = Toast(title: Localizations.valueHasBeenCopied(Localizations.sendLink))
    }

    /// Copies the password to the clipboard.
    private func copyPassword() {
        services.pasteboardService.copy(state.password)
        state.toast = Toast(title: Localizations.valueHasBeenCopied(Localizations.password))
    }

    /// Presents an alert confirming that the user wants to replace the existing password.
    private func presentReplacePasswordAlert() {
        let alert = Alert(
            title: Localizations.passwordOverrideAlert,
            message: nil,
            alertActions: [
                AlertAction(title: Localizations.no, style: .default),
                AlertAction(
                    title: Localizations.yes,
                    style: .default,
                    handler: { [weak self] _ in
                        self?.coordinator.navigate(to: .generator, context: self)
                    },
                ),
            ],
        )
        coordinator.showAlert(alert)
    }

    /// Deletes the provided send.
    ///
    /// - Parameter sendView: The send to be deleted.
    ///
    private func deleteSend(_ sendView: SendView) async {
        coordinator.showLoadingOverlay(LoadingOverlayState(title: Localizations.deleting))
        do {
            try await services.sendRepository.deleteSend(sendView)
            coordinator.hideLoadingOverlay()
            coordinator.navigate(to: .deleted)
        } catch {
            coordinator.hideLoadingOverlay()
            await coordinator.showErrorAlert(error: error) {
                await self.deleteSend(sendView)
            }
        }
    }

    /// Load any initial data for the view.
    ///
    private func loadData() async {
        state.isSendControlsPolicyEnabled = await services.configService.getFeatureFlag(.sendControls)
        state.sendPolicyOptions = await services.policyService.getSendPolicyOptions()

        // The share extension sets `state.type` directly from the shared content (file vs. text)
        // without going through `SendListProcessor`'s `restrictedSendType`, so it's the only mode
        // that can actually reach here with a disallowed type; `.add` is already constrained by
        // the Send list's add button before this screen is shown. Only block creating a new Send
        // of a disallowed type; editing an existing Send whose type no longer matches the policy
        // (e.g. the policy was enforced after the Send was created) should still be allowed.
        if state.mode != .edit,
           let enforcedSendType = state.sendPolicyOptions.enforcedSendType,
           enforcedSendType != state.type {
            coordinator.showAlert(.sendTypeRestrictedByPolicy(enforcedSendType) { [weak self] in
                self?.coordinator.navigate(to: .cancel)
            })
            return
        }

        if let enforcedAccessType = state.sendPolicyOptions.enforcedAccessType {
            state.accessType = enforcedAccessType
        }
        // Only default new Sends to the policy-enforced deletion date; overwriting an existing
        // Send's date would recalculate a preset like `.sevenDays` from now instead of its
        // original creation date, risking a value the policy would reject on save.
        if state.mode != .edit, let enforcedDeletionDate = state.policyEnforcedDeletionDate {
            state.deletionDate = enforcedDeletionDate
        }
        if state.mode != .edit, state.sendPolicyOptions.isHideEmailDisabled {
            state.isHideMyEmailOn = false
        }
        state.hasPremium = await services.sendRepository.doesActiveAccountHavePremium()
        state.isPremiumTrialActive = await services.billingService.premiumTrialState().isActive
        await refreshProfileState()

        if state.maximumAccessCount != 0 {
            state.maximumAccessCountText = "\(state.maximumAccessCount)"
        }
    }

    /// A method to respond to a `ProfileSwitcherAction`
    ///    No-Op unless the `state.mode` is `.shareExtension` with a `ProfileSwitcherState`.
    ///
    /// - Parameter profileAction: The action to be handled.
    ///
    private func handle(_ profileAction: ProfileSwitcherAction) {
        guard case .shareExtension = state.mode else { return }
        handleProfileSwitcherAction(profileAction)
    }

    /// A method to respond to a `ProfileSwitcherEffect`
    ///    No-Op unless the `state.mode` is `.shareExtension` with a `ProfileSwitcherState`.
    ///
    /// - Parameter profileAction: The action to be handled.
    ///
    private func handle(_ profileEffect: ProfileSwitcherEffect) async {
        guard case .shareExtension = state.mode else { return }
        switch profileEffect {
        case .accountLongPressed,
             .addAccountPressed:
            // No-Op for the extension
            break
        default:
            await handleProfileSwitcherEffect(profileEffect)
        }
    }

    /// Presents the file selection alert.
    ///
    private func presentFileSelectionAlert() {
        let alert = Alert.fileSelectionOptions { [weak self] route in
            guard let self else { return }
            coordinator.navigate(to: .fileSelection(route), context: self)
        }
        coordinator.showAlert(alert)
    }

    /// Removes the password from the provided send.
    ///
    /// - Parameter sendView: The send to remove the password from.
    ///
    private func removePassword(_ sendView: SendView) async {
        coordinator.showLoadingOverlay(LoadingOverlayState(title: Localizations.removingSendPassword))
        do {
            let newSend = try await services.sendRepository.removePassword(from: sendView)
            var newState = AddEditSendItemState(sendView: newSend)
            newState.isOptionsExpanded = state.isOptionsExpanded
            newState.isSendControlsPolicyEnabled = state.isSendControlsPolicyEnabled
            newState.sendPolicyOptions = state.sendPolicyOptions
            newState.hasPremium = state.hasPremium
            newState.isPremiumTrialActive = state.isPremiumTrialActive
            if let enforcedAccessType = state.sendPolicyOptions.enforcedAccessType {
                newState.accessType = enforcedAccessType
            }
            // Deliberately not reapplying the policy-enforced deletion date here (unlike
            // `accessType` above) — see the comment in `loadData()` for why overwriting an
            // existing Send's date is unsafe.
            state = newState

            coordinator.hideLoadingOverlay()
            state.toast = Toast(title: Localizations.sendPasswordRemoved)
        } catch {
            coordinator.hideLoadingOverlay()
            await coordinator.showErrorAlert(error: error) {
                await self.removePassword(sendView)
            }
        }
    }

    /// Saves the current send item.
    ///
    private func saveSendItem() async {
        guard await validateSend() else { return }

        coordinator.showLoadingOverlay(LoadingOverlayState(title: Localizations.saving))
        defer { coordinator.hideLoadingOverlay() }

        do {
            let sendView = try state.newSendView()
            let newSendView: SendView
            switch state.mode {
            case .add, .shareExtension:
                switch state.type {
                case .file:
                    guard let fileData = state.fileData else { return }
                    newSendView = try await services.sendRepository.addFileSend(sendView, data: fileData)
                case .text:
                    newSendView = try await services.sendRepository.addTextSend(sendView)
                case .unknown:
                    return
                }
                await services.reviewPromptService.trackUserAction(.createdNewSend)
            case .edit:
                newSendView = try await services.sendRepository.updateSend(sendView)
            }
            coordinator.hideLoadingOverlay()
            switch state.mode {
            case .add:
                coordinator.navigate(to: .complete(newSendView))
                coordinator.showToast(Localizations.newSendCreated)
            case .edit:
                coordinator.navigate(to: .complete(newSendView))
                coordinator.showToast(Localizations.sendUpdated)
            case .shareExtension:
                onNextToastClear = { [weak self] in
                    self?.coordinator.navigate(to: .complete(newSendView))
                }
                await copyLink(to: newSendView)
            }
        } catch {
            await coordinator.showErrorAlert(error: error) {
                await self.saveSendItem()
            }
        }
    }

    /// Navigates to the `.share` route for the provided send view.
    ///
    /// - Parameter sendView: The send that is being shared.
    ///
    private func shareSaveURL(_ sendView: SendView) async {
        guard let url = try? await services.sendRepository.shareURL(for: sendView)
        else { return }

        coordinator.navigate(to: .share(url: url))
    }

    /// Validates that the content in the state comprises a valid send. If any validation issue is
    /// found, an alert will be presented.
    ///
    /// - Returns: A flag indicating if the state holds valid information for creating a send.
    ///
    private func validateSend() async -> Bool { // swiftlint:disable:this function_body_length cyclomatic_complexity
        guard !state.name.isEmpty else {
            let alert = Alert.validationFieldRequired(fieldName: Localizations.sendName)
            coordinator.showAlert(alert)
            return false
        }

        // The text to share is required for text sends.
        if state.type == .text,
           state.text.isEmpty {
            let alert = Alert.validationFieldRequired(fieldName: Localizations.textToShare)
            coordinator.showAlert(alert)
            return false
        }

        // A password is required whenever "Anyone with password" access is selected, whether by
        // policy or by the user, unless the send being edited already has one.
        if state.accessType == .anyoneWithPassword,
           state.password.isEmpty,
           state.originalSendView?.hasPassword != true {
            coordinator.showAlert(.validationFieldRequired(fieldName: Localizations.password))
            return false
        }

        // Validate recipient emails for "Specific people" access type.
        if state.accessType == .specificPeople {
            // Check if at least one email is provided
            guard !state.normalizedRecipientEmails.isEmpty else {
                coordinator.showAlert(.noEmailAddressesEntered)
                return false
            }

            // Validate each email address
            for email in state.normalizedRecipientEmails {
                guard email.isValidEmail() else {
                    coordinator.showAlert(.invalidEmailAddresses)
                    return false
                }
            }

            // When the policy restricts recipients to specific domains, validate each email's domain.
            let allowedDomains = state.sendPolicyOptions.allowedDomains
            if !allowedDomains.isEmpty {
                let normalizedAllowedDomains = Set(allowedDomains.map { $0.lowercased() })
                for email in state.normalizedRecipientEmails {
                    let domain = email.split(separator: "@").last.map(String.init) ?? ""
                    guard normalizedAllowedDomains.contains(domain) else {
                        coordinator.showAlert(.invalidEmailAddressesForDomains(allowedDomains))
                        return false
                    }
                }
            }
        }

        // Only perform further checks for file sends.
        guard state.type == .file else { return true }

        let hasPremium = await services.sendRepository.doesActiveAccountHavePremium()
        guard hasPremium else {
            let isInAppUpgradeAvailable = await services.billingRepository.isInAppUpgradeAvailable()
            coordinator.showAlert(
                .fileSendPremiumRequired(
                    isInAppUpgradeAvailable: isInAppUpgradeAvailable,
                    action: { [weak self] in
                        guard let self else { return }
                        Task { await self.premiumUpgradeHelper.navigateToPremiumUpgrade() }
                    },
                ),
            )
            return false
        }

        // Only perform further checks when adding a new file send.
        guard state.mode == .add else { return true }

        guard let fileData = state.fileData, state.fileName != nil else {
            let alert = Alert.defaultAlert(
                title: Localizations.anErrorHasOccurred,
                message: Localizations.youMustAttachAFileToSaveThisSend,
            )
            coordinator.showAlert(alert)
            return false
        }

        guard fileData.count <= Constants.maxFileSizeBytes else {
            let alert = Alert.defaultAlert(
                title: Localizations.anErrorHasOccurred,
                message: Localizations.maxFileSize,
            )
            coordinator.showAlert(alert)
            return false
        }

        return true
    }

    /// Shows an alert indicating that the "Specific People" feature requires a Premium subscription.
    ///
    private func showSpecificPeoplePremiumRequiredAlert() {
        Task {
            let isInAppUpgradeAvailable = await services.billingRepository.isInAppUpgradeAvailable()
            let alert = Alert.specificPeopleUnavailable(
                isInAppUpgradeAvailable: isInAppUpgradeAvailable,
                action: { [weak self] in
                    guard let self else { return }
                    Task {
                        await self.premiumUpgradeHelper.navigateToPremiumUpgrade()
                    }
                },
            )
            coordinator.showAlert(alert)
        }
    }
}

// MARK: - AddEditSendItemProcessor:FileSelectionDelegate

extension AddEditSendItemProcessor: FileSelectionDelegate {
    func fileSelectionCompleted(fileName: String, data: Data) {
        state.fileName = fileName
        state.fileData = data
    }
}

// MARK: - ProfileSwitcherHandler

extension AddEditSendItemProcessor: ProfileSwitcherHandler {
    var allowLockAndLogout: Bool {
        false
    }

    var profileServices: ProfileServices {
        services
    }

    var profileSwitcherState: ProfileSwitcherState {
        get {
            guard case let .shareExtension(profileState) = state.mode else {
                return .empty()
            }
            return profileState
        }
        set {
            guard case .shareExtension = state.mode else {
                return
            }
            state.mode = .shareExtension(newValue)
        }
    }

    var shouldHideAddAccount: Bool {
        true
    }

    var toast: Toast? {
        get {
            state.toast
        }
        set {
            state.toast = newValue
        }
    }

    func dismissProfileSwitcher() {
        coordinator.navigate(to: .dismiss(nil))
    }

    func handleAuthEvent(_ authEvent: AuthEvent) async {
        guard case let .action(authAction) = authEvent else { return }
        await coordinator.handleEvent(authAction)
    }

    func showAddAccount() {
        // No-Op for the AddEditSendItemProcessor.
    }

    func showAlert(_ alert: BitwardenKit.Alert) {
        coordinator.showAlert(alert)
    }

    func showProfileSwitcher() {
        coordinator.navigate(to: .viewProfileSwitcher, context: self)
    }
}

// MARK: - GeneratorCoordinatorDelegate

extension AddEditSendItemProcessor: GeneratorCoordinatorDelegate {
    func didCancelGenerator() {
        coordinator.navigate(to: .dismiss(nil))
    }

    func didCompleteGenerator(for type: GeneratorType, with value: String) {
        switch type {
        case .passphrase,
             .password:
            state.password = value
        case .username:
            break
        }
        coordinator.navigate(to: .dismiss(nil))
    }
} // swiftlint:disable:this file_length
