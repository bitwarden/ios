import BitwardenKit
import BitwardenResources
import Foundation

// MARK: - PremiumUpgradeProcessorDelegate

/// A delegate for `PremiumUpgradeProcessor` to start a web authentication session for Stripe checkout.
///
@MainActor
protocol PremiumUpgradeProcessorDelegate: AnyObject { // sourcery: AutoMockable
    /// Starts an `ASWebAuthenticationSession` for the Stripe checkout and returns the result.
    ///
    /// - Parameter url: The Stripe checkout URL to open.
    /// - Returns: `.success(callbackURL)` if Stripe redirected back, or `.failure` if canceled or an error occurred.
    ///
    func performCheckoutWebAuthSession(url: URL) async -> Result<URL, Error>
}

// MARK: - PremiumUpgradeProcessor

/// The processor used to manage state and handle actions for the `PremiumUpgradeView`.
///
final class PremiumUpgradeProcessor: StateProcessor<
    PremiumUpgradeState,
    PremiumUpgradeAction,
    PremiumUpgradeEffect,
> {
    // MARK: Types

    typealias Services = HasBillingService
        & HasErrorReporter
        & HasPremiumStatusService

    // MARK: Properties

    /// The coordinator used to manage navigation.
    private let coordinator: AnyCoordinator<BillingRoute, Void>

    /// The helper used to run the Stripe checkout.
    private let checkoutHelper: PremiumCheckoutHelper

    /// The services used by this processor.
    private let services: Services

    // MARK: Initialization

    /// Initializes a `PremiumUpgradeProcessor`.
    ///
    /// - Parameters:
    ///   - coordinator: The coordinator used for navigation.
    ///   - delegate: The delegate used to start the Stripe web authentication session.
    ///   - services: The services used by this processor.
    ///   - state: The initial state of the processor.
    ///
    init(
        coordinator: AnyCoordinator<BillingRoute, Void>,
        delegate: PremiumUpgradeProcessorDelegate?,
        services: Services,
        state: PremiumUpgradeState,
    ) {
        checkoutHelper = PremiumCheckoutHelper(coordinator: coordinator, delegate: delegate, services: services)
        self.coordinator = coordinator
        self.services = services
        super.init(state: state)
        checkoutHelper.onLoadingChanged = { [weak self] isLoading in
            self?.state.isLoading = isLoading
        }
    }

    // MARK: Methods

    override func perform(_ effect: PremiumUpgradeEffect) async {
        switch effect {
        case .appeared:
            await services.billingService.setPlanBadgeDismissed()
            state.isSelfHosted = await services.billingService.isSelfHosted()
            if !state.isSelfHosted {
                await fetchPremiumPrice()
            }
        case .retryFetchPriceTapped:
            state.showPricingErrorBanner = false
            await fetchPremiumPrice()
        case .upgradeNowTapped:
            await checkoutHelper.startCheckout()
        }
    }

    override func receive(_ action: PremiumUpgradeAction) {
        switch action {
        case .cancelTapped:
            coordinator.navigate(to: .dismiss)
        case .dismissBannerTapped:
            state.isBannerDismissed = true
        case .dismissPricingErrorBannerTapped:
            state.showPricingErrorBanner = false
        }
    }

    // MARK: Private Methods

    /// Fetches the Premium plan price from the billing service and updates state.
    /// Shows the pricing error banner on failure.
    ///
    private func fetchPremiumPrice() async {
        defer { coordinator.hideLoadingOverlay() }
        coordinator.showLoadingOverlay(title: Localizations.loading)
        do {
            guard await !services.premiumStatusService.doesActiveAccountHavePremiumBeyondTrial() else {
                coordinator.navigate(to: .dismiss)
                return
            }
            let plan = try await services.billingService.getPremiumPlan()
            state.premiumSeatPrice = plan.seat.price
            state.showPricingErrorBanner = false
        } catch {
            services.errorReporter.log(error: error)
            state.showPricingErrorBanner = true
        }
    }
}
