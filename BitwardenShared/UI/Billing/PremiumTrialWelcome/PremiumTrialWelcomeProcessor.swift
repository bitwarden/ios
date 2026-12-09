import BitwardenKit
import Foundation

// MARK: - PremiumTrialWelcomeProcessor

/// The processor used to manage state and handle actions for the `PremiumTrialWelcomeView`.
///
final class PremiumTrialWelcomeProcessor: StateProcessor<
    Void,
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
    ///
    init(
        coordinator: AnyCoordinator<BillingRoute, Void>,
        services: Services,
    ) {
        self.coordinator = coordinator
        self.services = services
        super.init(state: ())
    }

    // MARK: Methods

    override func perform(_ effect: PremiumTrialWelcomeEffect) async {
        switch effect {
        case .appeared:
            // Recorded as soon as the welcome is on screen, so it isn't shown again however it's
            // dismissed: the continue button or swiping the sheet down.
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
