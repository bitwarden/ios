import BitwardenKit
import BitwardenResources
@preconcurrency import BitwardenSdk
import Foundation

// MARK: - MoveToOrganizationProcessor

/// The processor used to manage state and handle actions for `AttachmentsView`.
///
class AttachmentsProcessor: StateProcessor<AttachmentsState, AttachmentsAction, AttachmentsEffect> {
    // MARK: Types

    typealias Services = HasBillingRepository
        & HasBillingService
        & HasConfigService
        & HasEnvironmentService
        & HasErrorReporter
        & HasVaultRepository

    // MARK: Private Properties

    /// The helper used to download and preview an attachment.
    private let attachmentPreviewHelper: AttachmentPreviewHelper

    /// The `Coordinator` that handles navigation.
    private var coordinator: AnyCoordinator<VaultItemRoute, VaultItemEvent>

    /// The helper used to navigate to the Premium upgrade flow.
    lazy var premiumUpgradeHelper: PremiumUpgradeHelper = DefaultPremiumUpgradeHelper(
        services: services,
        coordinator: coordinator,
        setURL: { [weak self] url in self?.state.url = url },
    )

    /// The services used by this processor.
    private var services: Services

    // MARK: Initialization

    /// Initialize a `MoveToOrganizationProcessor`.
    ///
    /// - Parameters:
    ///   - attachmentPreviewHelper: The helper used to download and preview an attachment.
    ///   - coordinator: The coordinator that handles navigation.
    ///   - services: The services used by this processor.
    ///   - state: The initial state of the processor.
    ///
    init(
        attachmentPreviewHelper: AttachmentPreviewHelper,
        coordinator: AnyCoordinator<VaultItemRoute, VaultItemEvent>,
        services: Services,
        state: AttachmentsState,
    ) {
        self.attachmentPreviewHelper = attachmentPreviewHelper
        self.coordinator = coordinator
        self.services = services

        var initialState = state
        initialState.isPreviewAvailable = attachmentPreviewHelper.isPreviewAvailable
        super.init(state: initialState)
    }

    // MARK: Methods

    override func perform(_ effect: AttachmentsEffect) async {
        switch effect {
        case .appeared:
            state.isMobileAttachmentUpdatesEnabled = await services.configService.getFeatureFlag(
                .mobileAttachmentUpdates,
            )
        case .save:
            await save()
        }
    }

    override func receive(_ action: AttachmentsAction) {
        switch action {
        case let .attachmentTapped(attachment):
            guard let cipher = state.cipher, attachmentPreviewHelper.isPreviewAvailable else { return }
            Task {
                await attachmentPreviewHelper.showPreview(
                    for: attachment,
                    cipher: cipher,
                ) { [weak self] in
                    await self?.navigateToPremiumUpgrade()
                }
            }
        case .chooseFilePressed:
            presentFileSelectionAlert()
        case .clearURL:
            state.url = nil
        case let .deletePressed(attachment):
            confirmDeleteAttachment(attachment)
        case .dismissPressed:
            coordinator.navigate(to: .dismiss())
        case let .fileNameChanged(stem):
            guard state.isMobileAttachmentUpdatesEnabled, state.fileName != nil else { return }
            state.fileName = stem + state.fileNameExtension
        case let .toastShown(toast):
            state.toast = toast
        }
    }

    // MARK: Private Methods

    /// Confirm that the user wants to delete the attachment then delete it.
    private func confirmDeleteAttachment(_ attachment: AttachmentView) {
        coordinator.showAlert(.confirmDeleteAttachment {
            await self.deleteAttachment(attachment)
        })
    }

    /// Delete the attachment.
    private func deleteAttachment(_ attachment: AttachmentView) async {
        defer { coordinator.hideLoadingOverlay() }
        do {
            guard let attachmentId = attachment.id, let cipherId = state.cipher?.id else {
                throw CipherAPIServiceError.updateMissingId
            }

            // Delete the attachment.
            coordinator.showLoadingOverlay(title: Localizations.deleting)
            let updatedCipher = try await services.vaultRepository.deleteAttachment(
                withId: attachmentId,
                cipherId: cipherId,
            )

            // Update the view and display the toast.
            state.cipher = updatedCipher
            state.toast = Toast(title: Localizations.attachmentDeleted)
        } catch {
            await coordinator.showErrorAlert(error: error)
            services.errorReporter.log(error: error)
        }
    }

    /// Load the user's Premium status and display an alert if they do not have access to Premium features.
    private func loadPremiumStatus() async {
        state.hasPremium = await services.vaultRepository.doesActiveAccountHavePremium()
        if !state.hasPremium {
            let isInAppUpgradeAvailable = await services.billingRepository.isInAppUpgradeAvailable()
            coordinator.showAlert(
                .attachmentsUnavailable(
                    isInAppUpgradeAvailable: isInAppUpgradeAvailable,
                    action: {
                        await self.navigateToPremiumUpgrade()
                    },
                ),
            )
        }
    }

    /// Navigates to the Premium upgrade flow. Uses the in-app upgrade path when available;
    /// otherwise opens the web vault upgrade URL as a fallback.
    ///
    private func navigateToPremiumUpgrade() async {
        await premiumUpgradeHelper.navigateToPremiumUpgrade()
    }

    /// Presents the file selection alert.
    private func presentFileSelectionAlert() {
        let alert = Alert.fileSelectionOptions { [weak self] route in
            guard let self else { return }
            coordinator.navigate(to: .fileSelection(route), context: self)
        }
        coordinator.showAlert(alert)
    }

    /// Attempt to save the attachment, or show an alert if the user doesn't have access to Premium features.
    private func save() async {
        defer { coordinator.hideLoadingOverlay() }
        do {
            // Ensure the user has selected a file to save.
            try EmptyInputValidator(fieldName: Localizations.file)
                .validate(input: state.fileName)

            // Ensure the user has entered a name before the file's extension.
            try EmptyInputValidator(fieldName: Localizations.fileName)
                .validate(input: state.fileNameStem)

            // Show the upgrade alert and stop if the user doesn't have Premium.
            await loadPremiumStatus()
            guard state.hasPremium else { return }

            // Display an alert if the attachment is too large.
            guard let fileSize = state.fileData?.count, fileSize < Constants.maxFileSize else {
                return coordinator.showAlert(.defaultAlert(
                    title: Localizations.anErrorHasOccurred,
                    message: Localizations.maxFileSize,
                ))
            }

            // Save the attachment.
            guard let cipherView = state.cipher, let data = state.fileData, state.fileName != nil else { return }
            let name = state.fileNameStem.trimmingCharacters(in: .whitespacesAndNewlines) + state.fileNameExtension
            coordinator.showLoadingOverlay(title: Localizations.saving)
            let updatedCipherView = try await services.vaultRepository.saveAttachment(
                cipherView: cipherView,
                fileData: data,
                fileName: name,
            )

            // Update the view, reset the inputs, and display the toast.
            state.cipher = updatedCipherView
            state.fileName = nil
            state.fileNameExtension = ""
            state.fileData = nil
            state.toast = Toast(title: Localizations.attachmentAdded)
        } catch let error as InputValidationError {
            coordinator.showAlert(.inputValidationAlert(error: error))
        } catch {
            await coordinator.showErrorAlert(error: error)
            services.errorReporter.log(error: error)
        }
    }
}

// MARK: - FileSelectionDelegate

extension AttachmentsProcessor: FileSelectionDelegate {
    func fileSelectionCompleted(fileName: String, data: Data) {
        state.fileData = data

        guard state.isMobileAttachmentUpdatesEnabled else {
            state.fileName = fileName
            state.fileNameExtension = ""
            return
        }

        // The extension is lowercased so the saved name matches the lowercased extension shown to the user.
        let fileExtension = URL(fileURLWithPath: fileName).pathExtension
        let stem = fileExtension.isEmpty ? fileName : String(fileName.dropLast(fileExtension.count + 1))
        let extensionSuffix = fileExtension.isEmpty ? "" : ".\(fileExtension.lowercased())"
        state.fileName = stem + extensionSuffix
        state.fileNameExtension = extensionSuffix
    }
}
