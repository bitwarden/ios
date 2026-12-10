import BitwardenKit
import Foundation

// MARK: - PremiumTrialWelcomeProcessor

/// The processor used to manage state and handle actions for the `PremiumTrialWelcomeView`.
///
final class PremiumTrialWelcomeProcessor: StateProcessor<
    PremiumTrialWelcomeState,
    PremiumTrialWelcomeAction,
    PremiumTrialWelcomeEffect,
> {
    // MARK: Types

    typealias Services = HasBillingService

    // MARK: Properties

    /// The coordinator used to manage navigation.
    private let coordinator: AnyCoordinator<BillingRoute, Void>

    /// The services used by this processor.
    private let services: Services

    // MARK: Initialization

    /// Initializes a `PremiumTrialWelcomeProcessor`.
    ///
    /// - Parameters:
    ///   - coordinator: The coordinator used for navigation.
    ///   - services: The services used by this processor.
    ///   - state: The initial state of the processor.
    ///
    init(
        coordinator: AnyCoordinator<BillingRoute, Void>,
        services: Services,
        state: PremiumTrialWelcomeState,
    ) {
        self.coordinator = coordinator
        self.services = services
        super.init(state: state)
    }

    // MARK: Methods

    override func perform(_ effect: PremiumTrialWelcomeEffect) async {
        switch effect {
        case .appeared:
            state.trialLengthInDays = await services.billingService.premiumTrialLengthInDays()
            await services.billingService.setPremiumTrialWelcomeShown()
        }
    }

    override func receive(_ action: PremiumTrialWelcomeAction) {
        switch action {
        case .continueTapped:
            coordinator.navigate(to: .dismiss)
        }
    }
}
