import BitwardenKit
import BitwardenKitMocks
import Foundation
import Testing

@testable import BitwardenShared
@testable import BitwardenSharedMocks

// MARK: - PremiumTrialWelcomeProcessorTests

@MainActor
struct PremiumTrialWelcomeProcessorTests {
    // MARK: Properties

    let billingService: MockBillingService
    let coordinator: MockCoordinator<BillingRoute, Void>
    let subject: PremiumTrialWelcomeProcessor

    // MARK: Initialization

    init() {
        billingService = MockBillingService()
        billingService.premiumTrialLengthInDaysReturnValue = 14
        coordinator = MockCoordinator<BillingRoute, Void>()
        subject = PremiumTrialWelcomeProcessor(
            coordinator: coordinator.asAnyCoordinator(),
            services: ServiceContainer.withMocks(billingService: billingService),
            state: PremiumTrialWelcomeState(),
        )
    }

    // MARK: Tests

    /// `perform(_:)` with `.appeared` sets the length of the trial.
    @Test
    func perform_appeared_setsTrialLength() async {
        #expect(subject.state.trialLengthInDays == 30)

        await subject.perform(.appeared)

        #expect(subject.state.trialLengthInDays == 14)
    }

    /// `perform(_:)` with `.appeared` records that the welcome has been shown.
    @Test
    func perform_appeared_setsWelcomeShown() async {
        await subject.perform(.appeared)

        #expect(billingService.setPremiumTrialWelcomeShownCallsCount == 1)
    }

    /// `receive(_:)` with `.continueTapped` navigates to dismiss.
    @Test
    func receive_continueTapped() {
        subject.receive(.continueTapped)

        #expect(coordinator.routes.last == .dismiss)
    }
}
