import BitwardenKit
import BitwardenResources
import BitwardenSdk
import Foundation

/// A protocol for a helper to centralize and execute vault item actions.
protocol VaultItemActionHelper { // sourcery: AutoMockable
    /// Archives a cipher.
    ///
    /// - Parameters:
    ///   - cipher: The cipher to archive.
    ///   - handleNavigateToPremiumUpgrade: A closure called to navigate to the Premium upgrade flow.
    ///   - completionHandler: The closure to execute when completing the archive process.
    func archive(
        cipher: CipherView,
        handleNavigateToPremiumUpgrade: @escaping () async -> Void,
        completionHandler: @escaping () -> Void,
    ) async

    /// Navigates to the attachments screen for a cipher, or shows an alert offering the Premium
    /// upgrade if the user doesn't have access to Premium features and the cipher isn't owned by an
    /// organization.
    ///
    /// - Parameters:
    ///   - cipher: The cipher to show the attachments for.
    ///   - handleNavigateToPremiumUpgrade: A closure called to navigate to the Premium upgrade flow.
    func showAttachments(
        cipher: CipherView,
        handleNavigateToPremiumUpgrade: @escaping () async -> Void,
    ) async

    /// Unarchives a cipher.
    ///
    /// - Parameters:
    ///   - cipher: The cipher to archive
    ///   - completionHandler: The closure to execute when completing the unarchive process
    func unarchive(
        cipher: CipherView,
        completionHandler: @escaping () -> Void,
    ) async
}

/// The default implementation of `VaultItemActionHelper`.
class DefaultVaultItemActionHelper: VaultItemActionHelper {
    // MARK: Types

    typealias Services = HasBillingRepository
        & HasErrorReporter
        & HasVaultRepository

    // MARK: Private Properties

    /// The `Coordinator` that handles navigation.
    private var coordinator: AnyCoordinator<VaultItemRoute, VaultItemEvent>

    /// The services used by this helper.
    private var services: Services

    // MARK: Initialization

    /// Initialize a `DefaultVaultItemActionHelper`.
    ///
    /// - Parameters:
    ///   - coordinator: The coordinator that handles navigation.
    ///   - services: The services used by this helper.
    ///
    init(
        coordinator: AnyCoordinator<VaultItemRoute, VaultItemEvent>,
        services: Services,
    ) {
        self.coordinator = coordinator
        self.services = services
    }

    // MARK: Methods

    func archive(
        cipher: CipherView,
        handleNavigateToPremiumUpgrade: @escaping () async -> Void,
        completionHandler: @escaping () -> Void,
    ) async {
        guard await services.vaultRepository.doesActiveAccountHavePremium() else {
            let isInAppUpgradeAvailable = await services.billingRepository.isInAppUpgradeAvailable()
            await coordinator.showAlert(
                Alert.archiveUnavailable(
                    isInAppUpgradeAvailable: isInAppUpgradeAvailable,
                    action: {
                        await handleNavigateToPremiumUpgrade()
                    },
                ),
            )
            return
        }

        await coordinator.showAlert(Alert.confirmArchiveItem {
            await self.performOperation(
                loadingTitle: Localizations.sendingToArchive,
                operation: {
                    try await self.services.vaultRepository.archiveCipher(cipher)
                },
                completionHandler: completionHandler,
            )
        })
    }

    func showAttachments(
        cipher: CipherView,
        handleNavigateToPremiumUpgrade: @escaping () async -> Void,
    ) async {
        guard await services.vaultRepository.canAccessAttachments(for: cipher) else {
            let isInAppUpgradeAvailable = await services.billingRepository.isInAppUpgradeAvailable()
            await coordinator.showAlert(.attachmentPreviewUnavailable(
                isInAppUpgradeAvailable: isInAppUpgradeAvailable,
                action: handleNavigateToPremiumUpgrade,
            ))
            return
        }

        await coordinator.navigate(to: .attachments(cipher))
    }

    func unarchive(
        cipher: CipherView,
        completionHandler: @escaping () -> Void,
    ) async {
        await performOperation(
            loadingTitle: Localizations.movingItemToVault,
            operation: {
                try await self.services.vaultRepository.unarchiveCipher(cipher)
            },
            completionHandler: completionHandler,
        )
    }

    // MARK: Private methods

    /// Performs an operation and dismisses the view with an action.
    /// - Parameters:
    ///   - loadingTitle: The title of the loading overlay.
    ///   - operation: The operation to execute.
    ///   - onSucceed: The action to execute when operation succeeds.
    @MainActor
    private func performOperation(
        loadingTitle: String,
        operation: () async throws -> Void,
        completionHandler: @escaping () -> Void,
    ) async {
        defer { coordinator.hideLoadingOverlay() }
        do {
            coordinator.showLoadingOverlay(.init(title: loadingTitle))

            try await operation()

            completionHandler()
        } catch {
            await coordinator.showErrorAlert(error: error)
            services.errorReporter.log(error: error)
        }
    }
}
