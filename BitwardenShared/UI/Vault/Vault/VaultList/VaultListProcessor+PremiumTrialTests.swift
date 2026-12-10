// swiftlint:disable:this file_name
import BitwardenKit
import BitwardenKitMocks
import BitwardenResources
import Combine
import Foundation
import TestHelpers
import Testing

@testable import BitwardenShared
@testable import BitwardenSharedMocks

// MARK: - VaultListProcessorPremiumTrialTests

@MainActor
struct VaultListProcessorPremiumTrialTests {
    // MARK: Properties

    let billingRepository: MockBillingRepository
    let billingService: MockBillingService
    let coordinator: MockCoordinator<VaultRoute, AuthAction>
    let endDate = Date(year: 2027, month: 1, day: 2)
    let errorReporter: MockErrorReporter
    let premiumUpgradeHelper: MockPremiumUpgradeHelper
    let searchProcessorMediator: MockSearchProcessorMediator
    let searchProcessorMediatorFactory: MockSearchProcessorMediatorFactory
    let services: ServiceContainer
    let stateService: MockStateService
    let storefrontService: MockStorefrontService
    let subject: VaultListProcessor
    let timeProvider: MockTimeProvider
    let vaultRepository: MockVaultRepository

    // MARK: Initialization

    init() {
        billingRepository = MockBillingRepository()
        billingRepository.isInAppUpgradeAvailableReturnValue = false
        billingRepository.isPremiumUpgradeBannerAvailableReturnValue = false
        billingService = MockBillingService()
        billingService.getPremiumPlanReturnValue = PremiumPlanResponseModel(
            available: true,
            legacyYear: nil,
            name: "Premium",
            seat: PlanPricingResponseModel(price: 19.80, provided: 0, stripePriceId: "premium-annually"),
            storage: PlanPricingResponseModel(price: 4, provided: 1, stripePriceId: "storage-annually"),
        )
        billingService.isPremiumTrialEndedNoticeVisibleReturnValue = false
        billingService.isSelfHostedReturnValue = false
        billingService.shouldShowSubscriptionAttentionCardReturnValue = false
        billingService.isPremiumUpgradeBannerDismissedReturnValue = false
        billingService.premiumTrialStateReturnValue = .noTrial
        billingService.premiumUpgradeLifecycleStateReturnValue = .notPremium
        billingService.shouldShowPremiumTrialLastDayAlertReturnValue = false
        billingService.shouldShowPremiumTrialWelcomeReturnValue = false
        billingService.shouldShowUpgradedToPremiumActionCardReturnValue = false
        coordinator = MockCoordinator()
        errorReporter = MockErrorReporter()
        premiumUpgradeHelper = MockPremiumUpgradeHelper()
        searchProcessorMediator = MockSearchProcessorMediator()
        searchProcessorMediatorFactory = MockSearchProcessorMediatorFactory()
        searchProcessorMediatorFactory.makeReturnValue = searchProcessorMediator
        stateService = MockStateService()
        storefrontService = MockStorefrontService()
        storefrontService.isUSStorefrontReturnValue = true
        timeProvider = MockTimeProvider(.mockTime(Date(year: 2027, month: 1, day: 3)))
        vaultRepository = MockVaultRepository()
        services = ServiceContainer.withMocks(
            billingRepository: billingRepository,
            billingService: billingService,
            errorReporter: errorReporter,
            searchProcessorMediatorFactory: searchProcessorMediatorFactory,
            stateService: stateService,
            storefrontService: storefrontService,
            timeProvider: timeProvider,
            vaultRepository: vaultRepository,
        )
        subject = Self.makeSubject(coordinator: coordinator, services: services)
        subject.premiumUpgradeHelper = premiumUpgradeHelper
    }

    // MARK: Helpers

    /// Creates a `VaultListProcessor` with its default `PremiumUpgradeHelper`.
    ///
    /// - Parameters:
    ///   - coordinator: The mock coordinator the processor navigates with.
    ///   - services: The services the processor uses.
    ///   - state: The processor's initial state.
    /// - Returns: A `VaultListProcessor` configured with the given dependencies.
    ///
    private static func makeSubject(
        coordinator: MockCoordinator<VaultRoute, AuthAction>,
        services: ServiceContainer,
        state: VaultListState = VaultListState(),
    ) -> VaultListProcessor {
        VaultListProcessor(
            coordinator: coordinator.asAnyCoordinator(),
            masterPasswordRepromptHelper: MockMasterPasswordRepromptHelper(),
            services: services,
            state: state,
            vaultItemMoreOptionsHelper: MockVaultItemMoreOptionsHelper(),
        )
    }

    // MARK: Tests

    /// `perform(_:)` with `.appeared` sets `isPremiumTrialActive` from the trial state.
    @Test
    func perform_appeared_premiumTrial_setsIsPremiumTrialActive() async {
        billingService.premiumTrialStateReturnValue = .active(
            daysLeft: 30,
            endDate: Date(year: 2027, month: 1, day: 2),
        )

        await subject.perform(.appeared)

        #expect(subject.state.isPremiumTrialActive)
    }

    /// `perform(_:)` with `.appeared` leaves `isPremiumTrialActive` off once the trial has ended.
    @Test
    func perform_appeared_premiumTrialEnded_isPremiumTrialActiveOff() async {
        billingService.premiumTrialStateReturnValue = .ended(endDate: Date(year: 2027, month: 1, day: 2))

        await subject.perform(.appeared)

        #expect(!subject.state.isPremiumTrialActive)
    }

    /// `perform(_:)` with `.appeared` sets the days left for the Premium trial row and hides the
    /// Premium upgrade action card while the trial is running.
    @Test
    func perform_appeared_premiumTrial_setsDaysLeft() async {
        billingRepository.isPremiumUpgradeBannerAvailableReturnValue = true
        billingService.premiumTrialStateReturnValue = .active(
            daysLeft: 30,
            endDate: Date(year: 2027, month: 1, day: 2),
        )

        await subject.perform(.appeared)

        #expect(subject.state.premiumTrialDaysLeft == 30)
        #expect(!subject.state.shouldShowPremiumUpgradeActionCard)
    }

    /// `perform(_:)` with `.appeared` doesn't show the Premium trial row on a self-hosted server.
    @Test
    func perform_appeared_premiumTrial_selfHosted() async {
        billingService.isSelfHostedReturnValue = true
        billingService.premiumTrialStateReturnValue = .active(
            daysLeft: 30,
            endDate: Date(year: 2027, month: 1, day: 2),
        )

        await subject.perform(.appeared)

        #expect(subject.state.isPremiumTrialActive)
        #expect(subject.state.premiumTrialDaysLeft == nil)
    }

    /// `receive(_:)` with `.premiumTrialRowTapped` navigates to the reverse Premium trial details.
    @Test
    func receive_premiumTrialRowTapped() {
        subject.receive(.premiumTrialRowTapped)

        #expect(coordinator.routes.last == .premiumTrialPlan)
    }

    /// `perform(_:)` with `.appeared` shows the reverse Premium trial welcome with the length of
    /// the trial when it should be shown.
    @Test
    func perform_appeared_premiumTrialWelcome_shown() async {
        billingService.premiumTrialLengthInDaysReturnValue = 14
        billingService.shouldShowPremiumTrialWelcomeReturnValue = true

        await subject.perform(.appeared)

        #expect(coordinator.routes.last == .premiumTrialWelcome(trialLengthInDays: 14))
    }

    /// `perform(_:)` with `.appeared` doesn't show the reverse Premium trial welcome when the
    /// length of the trial can't be derived.
    @Test
    func perform_appeared_premiumTrialWelcome_noTrialLength() async {
        billingService.shouldShowPremiumTrialWelcomeReturnValue = true

        await subject.perform(.appeared)

        #expect(coordinator.routes.isEmpty)
    }

    /// `perform(_:)` with `.appeared` doesn't show the reverse Premium trial welcome otherwise.
    @Test
    func perform_appeared_premiumTrialWelcome_notShown() async {
        billingService.premiumTrialLengthInDaysReturnValue = 14

        await subject.perform(.appeared)

        #expect(coordinator.routes.isEmpty)
    }

    /// `perform(_:)` with `.appeared` shows that the trial has ended in the Premium trial row while
    /// the ended notice is showing, and hides the Premium upgrade action card while it does.
    @Test
    func perform_appeared_premiumTrialEnded_rowVisible() async {
        billingRepository.isPremiumUpgradeBannerAvailableReturnValue = true
        billingService.isPremiumTrialEndedNoticeVisibleReturnValue = true
        billingService.premiumTrialStateReturnValue = .ended(endDate: endDate)

        await subject.perform(.appeared)

        #expect(subject.state.isPremiumTrialEndedRowVisible)
        #expect(subject.state.premiumTrialDaysLeft == nil)
        #expect(!subject.state.shouldShowPremiumUpgradeActionCard)
    }

    /// `perform(_:)` with `.appeared` stops showing that the trial has ended once the ended notice
    /// is no longer showing, and shows the Premium upgrade action card again.
    @Test
    func perform_appeared_premiumTrialEnded_rowHidden() async {
        billingRepository.isPremiumUpgradeBannerAvailableReturnValue = true
        billingService.premiumTrialStateReturnValue = .ended(endDate: endDate)

        await subject.perform(.appeared)

        #expect(!subject.state.isPremiumTrialEndedRowVisible)
        #expect(subject.state.shouldShowPremiumUpgradeActionCard)
    }

    /// `perform(_:)` with `.appeared` shows the last day alert with the monthly Premium price in
    /// the US storefront, and tapping keep Premium starts the upgrade.
    @Test
    func perform_appeared_premiumTrialLastDayAlert() async throws {
        billingService.premiumTrialStateReturnValue = .active(daysLeft: 1, endDate: endDate)
        billingService.shouldShowPremiumTrialLastDayAlertReturnValue = true

        await subject.perform(.appeared)

        #expect(billingService.setPremiumTrialLastDayAlertShownCallsCount == 1)
        let alert = try #require(coordinator.alertShown.last)
        #expect(alert == .premiumTrialLastDay(daysLeft: 1, monthlyPrice: "$1.65") {})

        try await alert.tapAction(title: Localizations.keepPremium)
        #expect(premiumUpgradeHelper.startInAppPremiumUpgradeCalled)
    }

    /// `perform(_:)` with `.appeared` shows the last day alert without a price when the price
    /// can't be fetched.
    @Test
    func perform_appeared_premiumTrialLastDayAlert_priceError() async throws {
        billingService.getPremiumPlanThrowableError = BitwardenTestError.example
        billingService.premiumTrialStateReturnValue = .active(daysLeft: 1, endDate: endDate)
        billingService.shouldShowPremiumTrialLastDayAlertReturnValue = true

        await subject.perform(.appeared)

        let alert = try #require(coordinator.alertShown.last)
        #expect(alert == .premiumTrialLastDay(daysLeft: 1, monthlyPrice: nil) {})
        #expect(errorReporter.errors.contains { $0 as? BitwardenTestError == .example })
    }

    /// `perform(_:)` with `.appeared` shows the web upgrade last day alert outside the US storefront.
    @Test
    func perform_appeared_premiumTrialLastDayAlert_notUSStorefront() async throws {
        billingService.premiumTrialStateReturnValue = .active(daysLeft: 1, endDate: endDate)
        billingService.shouldShowPremiumTrialLastDayAlertReturnValue = true
        storefrontService.isUSStorefrontReturnValue = false

        await subject.perform(.appeared)

        #expect(billingService.setPremiumTrialLastDayAlertShownCallsCount == 1)
        #expect(coordinator.alertShown.last == .premiumTrialLastDayWebUpgrade(daysLeft: 1))
        #expect(!billingService.getPremiumPlanCalled)
    }

    /// `perform(_:)` with `.appeared` doesn't show the last day alert otherwise.
    @Test
    func perform_appeared_premiumTrialLastDayAlert_notShown() async {
        await subject.perform(.appeared)

        #expect(!coordinator.alertShown.contains { $0.title == Localizations.yourPremiumTrialEndsInXDays(1) })
        #expect(billingService.setPremiumTrialLastDayAlertShownCallsCount == 0)
    }
}
