import BitwardenKit
import Foundation

// MARK: - BillingRepository

/// A protocol for a `BillingRepository` which manages access to billing-related data
/// needed by the UI layer.
///
protocol BillingRepository { // sourcery: AutoMockable
    /// Returns `true` when the in-app Premium upgrade path is available on this device.
    ///
    /// Only checks the App Store storefront. It does not check the user's Premium
    /// status, account age, or vault size -- callers that need those checks must do so separately.
    ///
    /// - Returns: Whether the in-app Premium upgrade path is available.
    ///
    func isInAppUpgradeAvailable() async -> Bool

    /// Returns `true` when the in-app Premium upgrade path is available and the server isn't self-hosted.
    ///
    /// Like `isInAppUpgradeAvailable()`, it does not check the user's Premium status, account age,
    /// or vault size.
    ///
    /// - Returns: Whether the in-app Premium upgrade path is available outside a self-hosted server.
    ///
    func isInAppUpgradeAvailableOutsideSelfHosted() async -> Bool

    /// Returns `true` when the Upgrade to Premium banner can be shown for the active user.
    ///
    /// Requires the in-app upgrade path to be available, the user to be eligible for the upgrade
    /// (not Premium and account old enough), and the vault to contain the minimum number of items.
    /// Does **not** check banner dismissal -- callers that need that check must do so separately.
    ///
    /// - Returns: Whether the Upgrade to Premium banner can be shown.
    ///
    func isPremiumUpgradeBannerAvailable() async -> Bool
}

// MARK: - DefaultBillingRepository

/// The default implementation of `BillingRepository`.
///
class DefaultBillingRepository: BillingRepository {
    // MARK: Properties

    /// The provider used to get information about the active account.
    private let activeAccountStateProvider: ActiveAccountStateProvider

    /// The service used by the application to manage billing operations.
    private let billingService: BillingService

    /// The service used to manage the app's billing state.
    private let billingStateService: BillingStateService

    /// The service used by the application to report non-fatal errors.
    private let errorReporter: ErrorReporter

    /// The service used to determine whether an account has access to Premium features.
    private let premiumStatusService: PremiumStatusService

    /// The service used to retrieve App Store storefront information.
    private let storefrontService: StorefrontService

    /// The service used to get the present time.
    private let timeProvider: TimeProvider

    /// The repository used to manage vault data.
    private let vaultRepository: VaultRepository

    // MARK: Initialization

    /// Creates a new `DefaultBillingRepository`.
    ///
    /// - Parameters:
    ///   - activeAccountStateProvider: The provider used to get information about the active account.
    ///   - billingService: The service used by the application to manage billing operations.
    ///   - billingStateService: The service used to manage the app's billing state.
    ///   - errorReporter: The service used by the application to report non-fatal errors.
    ///   - premiumStatusService: The service used to determine whether an account has access to Premium features.
    ///   - storefrontService: The service used to retrieve App Store storefront information.
    ///   - timeProvider: The service used to get the present time.
    ///   - vaultRepository: The repository used to manage vault data.
    ///
    init(
        activeAccountStateProvider: ActiveAccountStateProvider,
        billingService: BillingService,
        billingStateService: BillingStateService,
        errorReporter: ErrorReporter,
        premiumStatusService: PremiumStatusService,
        storefrontService: StorefrontService,
        timeProvider: TimeProvider,
        vaultRepository: VaultRepository,
    ) {
        self.activeAccountStateProvider = activeAccountStateProvider
        self.billingService = billingService
        self.billingStateService = billingStateService
        self.errorReporter = errorReporter
        self.premiumStatusService = premiumStatusService
        self.storefrontService = storefrontService
        self.timeProvider = timeProvider
        self.vaultRepository = vaultRepository
    }

    // MARK: Methods

    func isInAppUpgradeAvailable() async -> Bool {
        await storefrontService.isUSStorefront()
    }

    func isInAppUpgradeAvailableOutsideSelfHosted() async -> Bool {
        guard await !billingService.isSelfHosted() else { return false }
        return await isInAppUpgradeAvailable()
    }

    func isPremiumUpgradeBannerAvailable() async -> Bool {
        guard await isInAppUpgradeAvailable(),
              await !premiumStatusService.doesActiveAccountHavePremium(),
              await isAccountOldEnoughForPremiumUpgrade()
        else { return false }
        do {
            guard try await vaultRepository
                .hasMinimumCipherCount(Constants.minimumPremiumUpgradeBannerCipherCount)
            else { return false }
        } catch {
            errorReporter.log(error: error)
            return false
        }
        return true
    }

    // MARK: Private

    /// Returns whether the active account is old enough to be offered the Premium upgrade.
    ///
    /// - Returns: `true` if the account is old enough to be offered the Premium upgrade.
    ///
    private func isAccountOldEnoughForPremiumUpgrade() async -> Bool {
        guard let creationDate = await activeAccountStateProvider.getActiveAccountCreationDate() else { return false }
        return timeProvider.timeSince(creationDate) >= Constants.premiumUpgradeBannerAccountAge
    }
}
