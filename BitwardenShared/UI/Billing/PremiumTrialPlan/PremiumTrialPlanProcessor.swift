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

    /// The coordinator used to manage navigation.
    private let coordinator: AnyCoordinator<BillingRoute, Void>

    /// The services used by this processor.
    private let services: Services

    // MARK: Initialization

    /// Initializes a `PremiumTrialPlanProcessor`.
    ///
    /// - Parameters:
    ///   - coordinator: The coordinator used for navigation.
    ///   - services: The services used by this processor.
    ///   - state: The initial state of the processor.
    ///
    init(
        coordinator: AnyCoordinator<BillingRoute, Void>,
        services: Services,
        state: PremiumTrialPlanState,
    ) {
        self.coordinator = coordinator
        self.services = services
        super.init(state: state)
    }

    // MARK: Methods

    override func perform(_ effect: PremiumTrialPlanEffect) async {
        switch effect {
        case .appeared:
            await loadTrial()
        }
    }

    override func receive(_ action: PremiumTrialPlanAction) {
        switch action {
        case .keepPremiumTapped:
            coordinator.navigate(to: .premiumUpgradeCheckout)
        case .seeWhatsIncludedTapped:
            coordinator.navigate(to: .premiumUpgrade)
        }
    }

    // MARK: Private Methods

    /// Fetches the yearly Premium price. If it can't be fetched, the error is logged and the price
    /// isn't shown.
    ///
    private func fetchPremiumPrice() async {
        do {
            state.premiumSeatPrice = try await services.billingService.getPremiumPlan().seat.price
        } catch {
            services.errorReporter.log(error: error)
        }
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
