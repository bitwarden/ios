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
    let premiumUpgradeHelper: MockPremiumUpgradeHelper
    let searchProcessorMediator: MockSearchProcessorMediator
    let searchProcessorMediatorFactory: MockSearchProcessorMediatorFactory
    let services: ServiceContainer
    let stateService: MockStateService
    let subject: VaultListProcessor
    let vaultRepository: MockVaultRepository

    // MARK: Initialization

    init() {
        billingRepository = MockBillingRepository()
        billingRepository.isInAppUpgradeAvailableReturnValue = false
        billingRepository.isPremiumUpgradeBannerAvailableReturnValue = false
        billingService = MockBillingService()
        billingService.isSelfHostedReturnValue = false
        billingService.shouldShowSubscriptionAttentionCardReturnValue = false
        billingService.isPremiumUpgradeBannerDismissedReturnValue = false
        billingService.premiumTrialStateReturnValue = .noTrial
        billingService.premiumUpgradeLifecycleStateReturnValue = .notPremium
        billingService.shouldShowPremiumTrialWelcomeReturnValue = false
        billingService.shouldShowUpgradedToPremiumActionCardReturnValue = false
        coordinator = MockCoordinator()
        premiumUpgradeHelper = MockPremiumUpgradeHelper()
        searchProcessorMediator = MockSearchProcessorMediator()
        searchProcessorMediatorFactory = MockSearchProcessorMediatorFactory()
        searchProcessorMediatorFactory.makeReturnValue = searchProcessorMediator
        stateService = MockStateService()
        vaultRepository = MockVaultRepository()
        services = ServiceContainer.withMocks(
            billingRepository: billingRepository,
            billingService: billingService,
            searchProcessorMediatorFactory: searchProcessorMediatorFactory,
            stateService: stateService,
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
}
