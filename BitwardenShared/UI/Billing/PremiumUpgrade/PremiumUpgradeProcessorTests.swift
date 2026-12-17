import BitwardenKit
import BitwardenKitMocks
import BitwardenResources
import Combine
import Foundation
import TestHelpers
import Testing

@testable import BitwardenShared
@testable import BitwardenSharedMocks

// MARK: - PremiumUpgradeProcessorTests

@MainActor
struct PremiumUpgradeProcessorTests {
    // MARK: Properties

    let billingService: MockBillingService
    let coordinator: MockCoordinator<BillingRoute, Void>
    let delegate: MockPremiumUpgradeProcessorDelegate
    let errorReporter: MockErrorReporter
    let premiumStatusService: MockPremiumStatusService
    let stateService: MockStateService
    let subject: PremiumUpgradeProcessor

    // MARK: Initialization

    init() {
        billingService = MockBillingService()
        billingService.isSelfHostedReturnValue = false
        billingService.getPremiumPlanReturnValue = PremiumPlanResponseModel(
            available: true,
            legacyYear: nil,
            name: "Premium",
            seat: PlanPricingResponseModel(price: 19.80, provided: 0, stripePriceId: "premium-annually"),
            storage: PlanPricingResponseModel(price: 4, provided: 1, stripePriceId: "storage-annually"),
        )
        billingService.premiumCheckoutStatusPublisherReturnValue = PassthroughSubject<PremiumCheckoutStatus, Never>()
            .eraseToAnyPublisher()
        coordinator = MockCoordinator<BillingRoute, Void>()
        delegate = MockPremiumUpgradeProcessorDelegate()
        delegate.performCheckoutWebAuthSessionReturnValue = .failure(CancellationError())
        errorReporter = MockErrorReporter()
        premiumStatusService = MockPremiumStatusService.withDefaults()
        premiumStatusService.doesAccountHavePremiumBeyondTrialReturnValue = false
        stateService = MockStateService()
        let services = ServiceContainer.withMocks(
            billingService: billingService,
            errorReporter: errorReporter,
            premiumStatusService: premiumStatusService,
            stateService: stateService,
        )
        subject = PremiumUpgradeProcessor(
            coordinator: coordinator.asAnyCoordinator(),
            delegate: delegate,
            services: services,
            state: PremiumUpgradeState(),
        )
    }

    // MARK: Tests

    /// `perform(_:)` with `.appeared` marks the Plan badge as dismissed.
    @Test
    func perform_appeared_dismissesPlanBadge() async {
        await subject.perform(.appeared)

        #expect(billingService.setPlanBadgeDismissedCallsCount == 1)
    }

    /// `perform(_:)` with `.appeared` fetches the Premium price and sets it in state on success.
    @Test
    func perform_appeared_fetchesPremiumPrice_success() async {
        await subject.perform(.appeared)

        #expect(subject.state.premiumPrice != nil)
        #expect(subject.state.showPricingErrorBanner == false)
        #expect(billingService.getPremiumPlanCalled)
        #expect(coordinator.loadingOverlaysShown.last?.title == Localizations.loading)
        #expect(coordinator.isLoadingOverlayShowing == false)
    }

    /// `perform(_:)` with `.appeared` shows the pricing error banner on failure.
    @Test
    func perform_appeared_fetchesPremiumPrice_failure() async {
        billingService.getPremiumPlanThrowableError = BitwardenTestError.example

        await subject.perform(.appeared)

        #expect(subject.state.premiumPrice == nil)
        #expect(subject.state.showPricingErrorBanner == true)
        #expect(errorReporter.errors.first as? BitwardenTestError == .example)
        #expect(coordinator.loadingOverlaysShown.last?.title == Localizations.loading)
        #expect(coordinator.isLoadingOverlayShowing == false)
    }

    /// `perform(_:)` with `.appeared` dismisses the view when the user already has Premium.
    @Test
    func perform_appeared_hasPremium_dismisses() async {
        premiumStatusService.doesAccountHavePremiumBeyondTrialReturnValue = true
        premiumStatusService.doesAccountHavePremiumReturnValue = true

        await subject.perform(.appeared)

        #expect(coordinator.routes.last == .dismiss)
        #expect(!billingService.getPremiumPlanCalled)
    }

    /// `perform(_:)` with `.appeared` keeps the view open and fetches the price for a reverse
    /// Premium trial user.
    @Test
    func perform_appeared_premiumTrial_fetchesPremiumPrice() async {
        premiumStatusService.doesAccountHavePremiumReturnValue = true
        premiumStatusService.doesAccountHavePremiumBeyondTrialReturnValue = false

        await subject.perform(.appeared)

        #expect(coordinator.routes.isEmpty)
        #expect(billingService.getPremiumPlanCalled)
    }

    /// `perform(_:)` with `.appeared` sets `isSelfHosted` to `false` when the billing service reports not self-hosted.
    @Test
    func perform_appeared_notSelfHosted() async {
        await subject.perform(.appeared)

        #expect(subject.state.isSelfHosted == false)
    }

    /// `perform(_:)` with `.appeared` sets `isSelfHosted` to `true` and skips price fetch when self-hosted.
    @Test
    func perform_appeared_selfHosted() async {
        billingService.isSelfHostedReturnValue = true

        await subject.perform(.appeared)

        #expect(subject.state.isSelfHosted == true)
        #expect(!billingService.getPremiumPlanCalled)
    }

    /// `perform(_:)` with `.appeared` fetches price when billing service overrides self-hosted for QA.
    @Test
    func perform_appeared_selfHosted_debugOverrideEnabled_fetchesPremiumPrice() async {
        billingService.isSelfHostedReturnValue = false

        await subject.perform(.appeared)

        #expect(subject.state.isSelfHosted == false)
        #expect(billingService.getPremiumPlanCalled)
    }

    /// `perform(_:)` with `.retryFetchPriceTapped` hides then re-shows the banner on failure.
    @Test
    func perform_retryFetchPriceTapped_failure() async {
        subject.state.showPricingErrorBanner = true
        billingService.getPremiumPlanThrowableError = BitwardenTestError.example

        await subject.perform(.retryFetchPriceTapped)

        #expect(subject.state.premiumPrice == nil)
        #expect(subject.state.showPricingErrorBanner == true)
    }

    /// `perform(_:)` with `.retryFetchPriceTapped` dismisses the view when the user already has Premium.
    @Test
    func perform_retryFetchPriceTapped_hasPremium_dismisses() async {
        premiumStatusService.doesAccountHavePremiumBeyondTrialReturnValue = true
        premiumStatusService.doesAccountHavePremiumReturnValue = true

        await subject.perform(.retryFetchPriceTapped)

        #expect(coordinator.routes.last == .dismiss)
        #expect(!billingService.getPremiumPlanCalled)
    }

    /// `perform(_:)` with `.retryFetchPriceTapped` hides the banner and shows price on success.
    @Test
    func perform_retryFetchPriceTapped_success() async {
        subject.state.showPricingErrorBanner = true

        await subject.perform(.retryFetchPriceTapped)

        #expect(subject.state.premiumPrice != nil)
        #expect(subject.state.showPricingErrorBanner == false)
    }

    /// `perform(_:)` with `.upgradeNowTapped` logs the error and shows an error alert on failure.
    @Test
    func perform_upgradeNowTapped_failure() async throws {
        billingService.createCheckoutSessionThrowableError = BitwardenTestError.example

        await subject.perform(.upgradeNowTapped)

        #expect(billingService.createCheckoutSessionCallsCount == 1)
        #expect(subject.state.isLoading == false)
        #expect(errorReporter.errors.first as? BitwardenTestError == .example)
        #expect(coordinator.alertShown.count == 1)
    }

    /// `perform(_:)` with `.upgradeNowTapped` shows an error when the service returns an invalid URL error.
    @Test
    func perform_upgradeNowTapped_invalidUrl() async throws {
        billingService.createCheckoutSessionThrowableError = BillingError.invalidCheckoutUrl

        await subject.perform(.upgradeNowTapped)

        #expect(subject.state.isLoading == false)
        #expect(errorReporter.errors.first as? BillingError == .invalidCheckoutUrl)
        #expect(coordinator.alertShown.count == 1)
    }

    /// `perform(_:)` with `.upgradeNowTapped` calls `premiumCheckoutSucceeded` when the session
    /// returns a success URL, so the upgrade is marked pending.
    @Test
    func perform_upgradeNowTapped_checkoutSucceeded() async throws {
        let checkoutURL = URL(string: "https://checkout.stripe.com/session")!
        let callbackURL = URL(string: "bitwarden://premium-checkout-result?result=success")!
        billingService.createCheckoutSessionReturnValue = checkoutURL
        billingService.premiumCheckoutStatusPublisherReturnValue = PassthroughSubject<PremiumCheckoutStatus, Never>()
            .eraseToAnyPublisher()
        delegate.performCheckoutWebAuthSessionReturnValue = .success(callbackURL)

        await subject.perform(.upgradeNowTapped)

        #expect(billingService.createCheckoutSessionCallsCount == 1)
        #expect(delegate.performCheckoutWebAuthSessionReceivedUrl == checkoutURL)
        #expect(billingService.premiumCheckoutSucceededCalled)
        #expect(subject.state.isLoading == false)
    }

    /// `perform(_:)` with `.upgradeNowTapped` shows the retry alert when the user cancels the session.
    @Test
    func perform_upgradeNowTapped_checkoutCanceled() async throws {
        let checkoutURL = URL(string: "https://checkout.stripe.com/session")!
        billingService.createCheckoutSessionReturnValue = checkoutURL
        billingService.premiumCheckoutStatusPublisherReturnValue = PassthroughSubject<PremiumCheckoutStatus, Never>()
            .eraseToAnyPublisher()
        delegate.performCheckoutWebAuthSessionReturnValue = .failure(CancellationError())

        await subject.perform(.upgradeNowTapped)

        #expect(delegate.performCheckoutWebAuthSessionReceivedUrl == checkoutURL)
        let alert = try #require(coordinator.alertShown.last)
        #expect(alert.title == Localizations.paymentNotReceivedYet)
    }

    /// `perform(_:)` with `.upgradeNowTapped` creates a new checkout session when the user taps
    /// "Try again" on the payment-not-received alert.
    @Test
    func perform_upgradeNowTapped_checkoutCanceled_tryAgainTapped() async throws {
        let checkoutURL = URL(string: "https://checkout.stripe.com/session")!
        billingService.createCheckoutSessionReturnValue = checkoutURL
        billingService.premiumCheckoutStatusPublisherReturnValue = PassthroughSubject<PremiumCheckoutStatus, Never>()
            .eraseToAnyPublisher()
        delegate.performCheckoutWebAuthSessionReturnValue = .failure(CancellationError())
        await subject.perform(.upgradeNowTapped)
        let alert = try #require(coordinator.alertShown.last)

        try await alert.tapAction(title: Localizations.tryAgain)

        #expect(billingService.createCheckoutSessionCallsCount == 2)
    }

    /// `receive(_:)` with `.cancelTapped` navigates to dismiss.
    @Test
    func receive_cancelTapped() {
        subject.receive(.cancelTapped)

        #expect(coordinator.routes.last == .dismiss)
    }

    /// `receive(_:)` with `.dismissBannerTapped` sets `isBannerDismissed` to `true`.
    @Test
    func receive_dismissBannerTapped() {
        subject.state.isSelfHosted = true
        #expect(subject.state.showSelfHostedBanner == true)

        subject.receive(.dismissBannerTapped)

        #expect(subject.state.isBannerDismissed == true)
        #expect(subject.state.showSelfHostedBanner == false)
    }

    /// `receive(_:)` with `.dismissPricingErrorBannerTapped` hides the pricing error banner.
    @Test
    func receive_dismissPricingErrorBannerTapped() {
        subject.state.showPricingErrorBanner = true

        subject.receive(.dismissPricingErrorBannerTapped)

        #expect(subject.state.showPricingErrorBanner == false)
    }

    /// When the billing service emits `.syncing` after checkout, the processor shows the
    /// confirming-upgrade loading overlay on the upgrade screen.
    @Test
    func perform_upgradeNowTapped_checkoutStatus_syncing() async throws {
        let expectedURL = URL(string: "https://checkout.stripe.com/session")!
        billingService.createCheckoutSessionReturnValue = expectedURL
        let statusSubject = PassthroughSubject<PremiumCheckoutStatus, Never>()
        billingService.premiumCheckoutStatusPublisherReturnValue = statusSubject.eraseToAnyPublisher()

        await subject.perform(.upgradeNowTapped)
        statusSubject.send(.syncing)

        try await waitForAsync { coordinator.loadingOverlaysShown.count > 1 }
        #expect(coordinator.loadingOverlaysShown.last?.title == Localizations.confirmingYourUpgrade)
    }

    /// When the billing service emits `.confirmed` after checkout, the processor hides the loading
    /// overlay and navigates to `.premiumUpgradeComplete`.
    @Test
    func perform_upgradeNowTapped_checkoutStatus_confirmed() async throws {
        let expectedURL = URL(string: "https://checkout.stripe.com/session")!
        billingService.createCheckoutSessionReturnValue = expectedURL
        let statusSubject = PassthroughSubject<PremiumCheckoutStatus, Never>()
        billingService.premiumCheckoutStatusPublisherReturnValue = statusSubject.eraseToAnyPublisher()
        delegate.performCheckoutWebAuthSessionReturnValue = .success(
            URL(string: "bitwarden://premium-checkout-result?result=success")!,
        )

        await subject.perform(.upgradeNowTapped)
        statusSubject.send(.confirmed)

        try await waitForAsync { coordinator.routes.last == .premiumUpgradeComplete }
        #expect(coordinator.routes.last == .premiumUpgradeComplete)
        #expect(coordinator.isLoadingOverlayShowing == false)
    }

    /// When the billing service emits `.pending` after checkout, the processor cancels the
    /// subscription, hides the loading overlay, and does not navigate (vault processors own
    /// dismiss + alert for .pending).
    @Test
    func perform_upgradeNowTapped_checkoutStatus_pending() async throws {
        let expectedURL = URL(string: "https://checkout.stripe.com/session")!
        billingService.createCheckoutSessionReturnValue = expectedURL
        let statusSubject = PassthroughSubject<PremiumCheckoutStatus, Never>()
        billingService.premiumCheckoutStatusPublisherReturnValue = statusSubject.eraseToAnyPublisher()
        delegate.performCheckoutWebAuthSessionReturnValue = .success(
            URL(string: "bitwarden://premium-checkout-result?result=success")!,
        )

        await subject.perform(.upgradeNowTapped)
        let routeCountBefore = coordinator.routes.count
        statusSubject.send(.syncing)
        await Task.yield()
        statusSubject.send(.pending)

        // Yield to the main actor so the .pending sink can fire.
        await Task.yield()
        #expect(coordinator.routes.count == routeCountBefore)
        #expect(!coordinator.isLoadingOverlayShowing)
    }
}
