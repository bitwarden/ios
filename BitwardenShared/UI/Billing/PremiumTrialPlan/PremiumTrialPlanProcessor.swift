import BitwardenKit
import Foundation

// MARK: - PremiumTrialPlanProcessor

/// The processor used to manage state and handle actions for the `PremiumTrialPlanView`.
///
final class PremiumTrialPlanProcessor: StateProcessor<
    PremiumTrialPlanState,
    PremiumTrialPlanAction,
    PremiumTrialPlanEffect,
> {
    // MARK: Types

    typealias Services = HasBillingService
        & HasErrorReporter
        & HasStateService
        & HasStorefrontService

    // MARK: Properties

    /// The helper used to run the Stripe checkout.
    private let checkoutHelper: PremiumCheckoutHelper

    /// The coordinator used to manage navigation.
    private let coordinator: AnyCoordinator<BillingRoute, Void>

    /// The services used by this processor.
    private let services: Services

    // MARK: Initialization

    /// Initializes a `PremiumTrialPlanProcessor`.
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
        state: PremiumTrialPlanState,
    ) {
        checkoutHelper = PremiumCheckoutHelper(coordinator: coordinator, delegate: delegate, services: services)
        self.coordinator = coordinator
        self.services = services
        super.init(state: state)
        checkoutHelper.onPending = { [weak self] in
            self?.showUpgradePendingAlert()
        }
    }

    // MARK: Methods

    override func perform(_ effect: PremiumTrialPlanEffect) async {
        switch effect {
        case .appeared:
            await loadTrial()
        case .keepPremiumTapped:
            guard await services.billingService.premiumUpgradeLifecycleState() != .pending else {
                showUpgradePendingAlert()
                return
            }
            await checkoutHelper.startCheckout()
        }
    }

    override func receive(_ action: PremiumTrialPlanAction) {
        switch action {
        case .seeWhatsIncludedTapped:
            coordinator.navigate(to: .premiumUpgrade)
        }
    }

    // MARK: Private Methods

    /// Fetches the yearly Premium price.
    ///
    private func fetchPremiumPrice() async {
        do {
            state.premiumSeatPrice = try await services.billingService.getPremiumPlan().seat.price
        } catch {
            services.errorReporter.log(error: error)
        }
    }

    /// Shows the upgrade pending alert. Sync now retries the pending upgrade.
    ///
    private func showUpgradePendingAlert() {
        coordinator.showAlert(.upgradePending { [weak self] in
            await self?.checkoutHelper.retryPendingUpgrade()
        })
    }

    /// Loads the trial's details, or dismisses the view if the trial is no longer running.
    ///
    private func loadTrial() async {
        guard case let .active(daysLeft, endDate) = await services.billingService.premiumTrialState() else {
            coordinator.navigate(to: .dismiss)
            return
        }
        state.daysLeft = daysLeft
        state.endDate = endDate
        state.startDate = try? await services.stateService.getActiveAccount().profile.creationDate

        let isSelfHosted = await services.billingService.isSelfHosted()
        let isUSStorefront = await services.storefrontService.isUSStorefront()
        state.isInAppUpgradeAvailable = !isSelfHosted && isUSStorefront

        if state.isInAppUpgradeAvailable {
            await fetchPremiumPrice()
        }
    }
}
