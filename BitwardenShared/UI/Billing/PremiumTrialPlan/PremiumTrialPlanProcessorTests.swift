import BitwardenKit
import BitwardenKitMocks
import BitwardenResources
import Combine
import Foundation
import TestHelpers
import Testing

@testable import BitwardenShared
@testable import BitwardenSharedMocks

// MARK: - PremiumTrialPlanProcessorTests

@MainActor
struct PremiumTrialPlanProcessorTests {
    // MARK: Properties

    let billingRepository: MockBillingRepository
    let billingService: MockBillingService
    let coordinator: MockCoordinator<BillingRoute, Void>
    let delegate: MockPremiumCheckoutHelperDelegate
    let endDate = Date(year: 2027, month: 1, day: 2)
    let errorReporter: MockErrorReporter
    let premiumCheckoutStatusSubject = PassthroughSubject<PremiumCheckoutStatus, Never>()
    let stateService: MockStateService
    let subject: PremiumTrialPlanProcessor

    // MARK: Initialization

    init() {
        billingRepository = MockBillingRepository()
        billingRepository.isInAppUpgradeAvailableOutsideSelfHostedReturnValue = true
        billingService = MockBillingService()
        billingService.getPremiumPlanReturnValue = PremiumPlanResponseModel(
            available: true,
            legacyYear: nil,
            name: "Premium",
            seat: PlanPricingResponseModel(price: 19.80, provided: 0, stripePriceId: "premium-annually"),
            storage: PlanPricingResponseModel(price: 4, provided: 1, stripePriceId: "storage-annually"),
        )
        billingService.isPremiumTrialEndAcknowledgedReturnValue = false
        billingService.premiumCheckoutStatusPublisherReturnValue = premiumCheckoutStatusSubject.eraseToAnyPublisher()
        billingService.premiumUpgradeLifecycleStateReturnValue = .notPremium
        billingService.premiumTrialStateReturnValue = .active(daysLeft: 30, endDate: endDate)
        coordinator = MockCoordinator<BillingRoute, Void>()
        delegate = MockPremiumCheckoutHelperDelegate()
        delegate.performCheckoutWebAuthSessionReturnValue = .failure(CancellationError())
        errorReporter = MockErrorReporter()
        stateService = MockStateService()
        stateService.activeAccount = .fixture(profile: .fixture(creationDate: Date(year: 2026, month: 12, day: 3)))
        subject = PremiumTrialPlanProcessor(
            coordinator: coordinator.asAnyCoordinator(),
            delegate: delegate,
            services: ServiceContainer.withMocks(
                billingRepository: billingRepository,
                billingService: billingService,
                errorReporter: errorReporter,
                stateService: stateService,
            ),
            state: PremiumTrialPlanState(),
        )
    }

    // MARK: Tests

    /// `perform(_:)` with `.appeared` loads the trial's details and the Premium price where
    /// Premium can be purchased in the app.
    @Test
    func perform_appeared() async {
        await subject.perform(.appeared)

        #expect(subject.state == PremiumTrialPlanState(
            daysLeft: 30,
            endDate: endDate,
            isInAppUpgradeAvailable: true,
            premiumSeatPrice: 19.80,
            startDate: Date(year: 2026, month: 12, day: 3),
        ))
        #expect(coordinator.routes.isEmpty)
    }

    /// `perform(_:)` with `.appeared` doesn't fetch the Premium price when the in-app upgrade isn't available.
    @Test
    func perform_appeared_inAppUpgradeNotAvailable() async {
        billingRepository.isInAppUpgradeAvailableOutsideSelfHostedReturnValue = false

        await subject.perform(.appeared)

        #expect(subject.state.daysLeft == 30)
        #expect(!subject.state.isInAppUpgradeAvailable)
        #expect(subject.state.premiumSeatPrice == nil)
        #expect(!billingService.getPremiumPlanCalled)
    }

    /// `perform(_:)` with `.appeared` logs the error and leaves the price out when it can't be fetched.
    @Test
    func perform_appeared_priceError() async {
        billingService.getPremiumPlanThrowableError = BitwardenTestError.example

        await subject.perform(.appeared)

        #expect(subject.state.isInAppUpgradeAvailable)
        #expect(subject.state.premiumSeatPrice == nil)
        #expect(errorReporter.errors as? [BitwardenTestError] == [.example])
    }

    /// `perform(_:)` with `.appeared` dismisses the view when there's no trial.
    @Test
    func perform_appeared_noTrial() async {
        billingService.premiumTrialStateReturnValue = .noTrial

        await subject.perform(.appeared)

        #expect(coordinator.routes == [.dismiss])
    }

    /// `perform(_:)` with `.appeared` loads the ended trial's details.
    @Test
    func perform_appeared_trialEnded() async {
        billingService.premiumTrialStateReturnValue = .ended(endDate: endDate)

        await subject.perform(.appeared)

        #expect(subject.state.isEnded)
        #expect(subject.state.endDate == endDate)
        #expect(subject.state.isInAppUpgradeAvailable)
        #expect(subject.state.premiumSeatPrice == 19.80)
        #expect(coordinator.routes.isEmpty)
    }

    /// `perform(_:)` with `.appeared` dismisses the view when the user has acknowledged the end of
    /// the trial.
    @Test
    func perform_appeared_trialEnded_acknowledged() async {
        billingService.isPremiumTrialEndAcknowledgedReturnValue = true
        billingService.premiumTrialStateReturnValue = .ended(endDate: endDate)

        await subject.perform(.appeared)

        #expect(coordinator.routes == [.dismiss])
    }

    /// `perform(_:)` with `.continueWithFreePlanTapped` records the acknowledgment and shows the
    /// Free plan alert, which dismisses the view.
    @Test(arguments: [true, false])
    func perform_continueWithFreePlanTapped(isInAppUpgradeAvailable: Bool) async throws {
        subject.state.isInAppUpgradeAvailable = isInAppUpgradeAvailable

        await subject.perform(.continueWithFreePlanTapped)

        #expect(billingService.setPremiumTrialEndAcknowledgedCallsCount == 1)
        let alert = try #require(coordinator.alertShown.last)
        #expect(alert == .premiumTrialFreePlan(isInAppUpgradeAvailable: isInAppUpgradeAvailable) {})
        #expect(coordinator.routes.isEmpty)

        try await alert.tapAction(title: Localizations.gotIt)
        #expect(coordinator.routes == [.dismiss])
    }

    /// `perform(_:)` with `.appeared` leaves the start date out when the account's creation date
    /// isn't known.
    @Test
    func perform_appeared_unknownStartDate() async {
        stateService.activeAccount = .fixture(profile: .fixture(creationDate: nil))

        await subject.perform(.appeared)

        #expect(subject.state.startDate == nil)
    }

    /// `perform(_:)` with `.keepPremiumTapped` opens the Stripe checkout.
    @Test
    func perform_keepPremiumTapped() async {
        billingService.createCheckoutSessionReturnValue = .example

        await subject.perform(.keepPremiumTapped)

        #expect(delegate.performCheckoutWebAuthSessionReceivedUrl == .example)
        #expect(coordinator.isLoadingOverlayShowing == false)
    }

    /// `perform(_:)` with `.keepPremiumTapped` stays on the view and shows the payment not
    /// received alert when the checkout is canceled.
    @Test
    func perform_keepPremiumTapped_canceled() async {
        billingService.createCheckoutSessionReturnValue = .example

        await subject.perform(.keepPremiumTapped)

        #expect(coordinator.alertShown.last?.title == Localizations.paymentNotReceivedYet)
        #expect(coordinator.routes.isEmpty)
    }

    /// `perform(_:)` with `.keepPremiumTapped` navigates to the Premium upgrade complete screen
    /// once the upgrade is confirmed.
    @Test
    func perform_keepPremiumTapped_confirmed() async throws {
        billingService.createCheckoutSessionReturnValue = .example
        await subject.perform(.keepPremiumTapped)

        premiumCheckoutStatusSubject.send(.confirmed)

        try await waitForAsync { coordinator.routes.last == .premiumUpgradeComplete }
    }

    /// `perform(_:)` with `.keepPremiumTapped` logs the error and shows the secure checkout
    /// alert when the checkout session can't be created.
    @Test
    func perform_keepPremiumTapped_error() async {
        billingService.createCheckoutSessionThrowableError = BitwardenTestError.example

        await subject.perform(.keepPremiumTapped)

        #expect(errorReporter.errors as? [BitwardenTestError] == [.example])
        #expect(coordinator.alertShown.last?.title == Localizations.secureCheckoutDidntLoad)
        #expect(delegate.performCheckoutWebAuthSessionCallsCount == 0)
    }

    /// `perform(_:)` with `.keepPremiumTapped` shows the upgrade pending alert without opening the
    /// Stripe checkout when an earlier upgrade is still pending.
    @Test
    func perform_keepPremiumTapped_pendingUpgrade() async {
        billingService.premiumUpgradeLifecycleStateReturnValue = .pending

        await subject.perform(.keepPremiumTapped)

        #expect(coordinator.alertShown.last?.title == Localizations.upgradePending)
        #expect(billingService.createCheckoutSessionCallsCount == 0)
    }

    /// `perform(_:)` with `.keepPremiumTapped` shows the upgrade pending alert when the checkout
    /// ends with the upgrade still pending, and Sync now retries the pending upgrade.
    @Test
    func perform_keepPremiumTapped_pendingResult() async throws {
        billingService.createCheckoutSessionReturnValue = .example
        await subject.perform(.keepPremiumTapped)
        coordinator.alertShown.removeAll()

        premiumCheckoutStatusSubject.send(.pending)

        try await waitForAsync { coordinator.alertShown.last?.title == Localizations.upgradePending }
        try await coordinator.alertShown.last?.tapAction(title: Localizations.syncNow)
        #expect(billingService.retryPendingUpgradeCallsCount == 1)
    }

    /// `perform(_:)` with `.keepPremiumTapped` reports a successful checkout to the billing service.
    @Test
    func perform_keepPremiumTapped_success() async {
        billingService.createCheckoutSessionReturnValue = .example
        delegate.performCheckoutWebAuthSessionReturnValue = .success(
            URL(string: "bitwarden://premium-checkout-result?result=success")!,
        )

        await subject.perform(.keepPremiumTapped)

        #expect(billingService.premiumCheckoutSucceededCallsCount == 1)
    }

    /// `receive(_:)` with `.upgradeToPremiumTapped` navigates to the Premium upgrade screen.
    @Test
    func receive_upgradeToPremiumTapped() {
        subject.receive(.upgradeToPremiumTapped)

        #expect(coordinator.routes.last == .premiumUpgrade)
    }

    /// `receive(_:)` with `.seeWhatsIncludedTapped` navigates to the Premium upgrade screen.
    @Test
    func receive_seeWhatsIncludedTapped() {
        subject.receive(.seeWhatsIncludedTapped)

        #expect(coordinator.routes.last == .premiumUpgrade)
    }
}
