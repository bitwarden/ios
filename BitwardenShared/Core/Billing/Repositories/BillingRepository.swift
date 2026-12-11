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

    /// The service used by the application to report non-fatal errors.
    private let errorReporter: ErrorReporter

    /// The service used to determine whether an account has access to Premium features.
    private let premiumStatusService: PremiumStatusService

    /// The service used by the application to manage account state.
    private let stateService: StateService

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
    ///   - errorReporter: The service used by the application to report non-fatal errors.
    ///   - premiumStatusService: The service used to determine whether an account has access to Premium features.
    ///   - stateService: The service used by the application to manage account state.
    ///   - storefrontService: The service used to retrieve App Store storefront information.
    ///   - timeProvider: The service used to get the present time.
    ///   - vaultRepository: The repository used to manage vault data.
    ///
    init(
        errorReporter: ErrorReporter,
        premiumStatusService: PremiumStatusService,
        stateService: StateService,
        storefrontService: StorefrontService,
        timeProvider: TimeProvider,
        vaultRepository: VaultRepository,
    ) {
        self.errorReporter = errorReporter
        self.premiumStatusService = premiumStatusService
        self.stateService = stateService
        self.storefrontService = storefrontService
        self.timeProvider = timeProvider
        self.vaultRepository = vaultRepository
    }

    // MARK: Methods

    func isInAppUpgradeAvailable() async -> Bool {
        await storefrontService.isUSStorefront()
    }

    func isPremiumUpgradeBannerAvailable() async -> Bool {
        guard await isInAppUpgradeAvailable(),
              await !premiumStatusService.doesActiveAccountHavePremiumBeyondTrial(),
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
        guard let account = try? await stateService.getActiveAccount(),
              let creationDate = account.profile.creationDate else { return false }
        return timeProvider.timeSince(creationDate) >= Constants.premiumUpgradeBannerAccountAge
    }
}
