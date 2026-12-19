// swiftlint:disable:this file_name
import BitwardenKit
import BitwardenKitMocks
import BitwardenResources
import Foundation
import TestHelpers
import Testing

@testable import BitwardenShared
@testable import BitwardenSharedMocks

// swiftlint:disable file_length

// MARK: - SettingsProcessorBillingTests

@MainActor
struct SettingsProcessorBillingTests { // swiftlint:disable:this type_body_length
    // MARK: Properties

    let billingRepository: MockBillingRepository
    let billingService: MockBillingService
    let coordinator: MockCoordinator<SettingsRoute, SettingsEvent>
    let delegate: MockSettingsProcessorDelegate
    let errorReporter: MockErrorReporter
    let premiumStatusService: MockPremiumStatusService
    let premiumUpgradeHelper: MockPremiumUpgradeHelper
    let stateService: MockStateService
    let subject: SettingsProcessor
    let vaultRepository: MockVaultRepository

    // MARK: Initialization

    init() {
        billingRepository = MockBillingRepository()
        billingRepository.isInAppUpgradeAvailableOutsideSelfHostedReturnValue = true
        billingService = MockBillingService()
        billingService.isPlanBadgeDismissedReturnValue = false
        billingService.isPremiumTrialEndedNoticeVisibleReturnValue = false
        billingService.isSelfHostedReturnValue = false
        billingService.premiumTrialStateReturnValue = .noTrial
        billingService.shouldShowUpgradedToPremiumActionCardReturnValue = false
        coordinator = MockCoordinator()
        delegate = MockSettingsProcessorDelegate()
        errorReporter = MockErrorReporter()
        premiumStatusService = MockPremiumStatusService.withDefaults()
        premiumUpgradeHelper = MockPremiumUpgradeHelper()
        stateService = MockStateService()
        vaultRepository = MockVaultRepository()
        subject = SettingsProcessor(
            coordinator: coordinator.asAnyCoordinator(),
            delegate: delegate,
            services: ServiceContainer.withMocks(
                billingRepository: billingRepository,
                billingService: billingService,
                errorReporter: errorReporter,
                premiumStatusService: premiumStatusService,
                stateService: stateService,
                vaultRepository: vaultRepository,
            ),
            state: SettingsState(presentationMode: .tab),
        )
        subject.premiumUpgradeHelper = premiumUpgradeHelper
    }

    // MARK: Tests - perform(.appeared) — plan badge

    /// `perform(_:)` with `.appeared` sets `showPlanBadge` across the combinations of the Plan row
    /// visibility, Premium ownership, personal subscription, and badge dismissal.
    @Test(arguments: [
        PlanBadgeTestCase(
            hasPersonalSubscription: nil,
            hasPremiumBeyondTrial: false,
            isDismissed: false,
            isPlanBadgeShown: true,
            isRowShown: true,
        ),
        PlanBadgeTestCase(
            hasPersonalSubscription: false,
            hasPremiumBeyondTrial: false,
            isDismissed: false,
            isPlanBadgeShown: true,
            isRowShown: true,
        ),
        PlanBadgeTestCase(
            hasPersonalSubscription: true,
            hasPremiumBeyondTrial: false,
            isDismissed: false,
            isPlanBadgeShown: false,
            isRowShown: true,
        ),
        PlanBadgeTestCase(
            hasPersonalSubscription: nil,
            hasPremiumBeyondTrial: true,
            isDismissed: false,
            isPlanBadgeShown: false,
            isRowShown: true,
        ),
        PlanBadgeTestCase(
            hasPersonalSubscription: nil,
            hasPremiumBeyondTrial: false,
            isDismissed: true,
            isPlanBadgeShown: false,
            isRowShown: true,
        ),
        PlanBadgeTestCase(
            hasPersonalSubscription: nil,
            hasPremiumBeyondTrial: false,
            isDismissed: false,
            isPlanBadgeShown: false,
            isRowShown: false,
        ),
    ])
    func perform_appeared_planBadge(testCase: PlanBadgeTestCase) async {
        billingService.hasPersonalSubscriptionReturnValue = testCase.hasPersonalSubscription
        billingService.isPlanBadgeDismissedReturnValue = testCase.isDismissed
        premiumStatusService.doesAccountHavePremiumPersonallyReturnValue = testCase.hasPremiumBeyondTrial
        billingRepository.isInAppUpgradeAvailableOutsideSelfHostedReturnValue = testCase.isRowShown
        premiumStatusService.doesAccountHavePremiumBeyondTrialReturnValue = testCase.hasPremiumBeyondTrial

        await subject.perform(.appeared)

        #expect(subject.state.showPlanRow == testCase.isRowShown)
        #expect(subject.state.showPlanBadge == testCase.isPlanBadgeShown)
    }

    // MARK: Tests - perform(.appeared) — plan row

    /// `perform(_:)` with `.appeared` sets `showPlanRow` across the combinations of
    /// in-app upgrade availability, Premium ownership, and whether the user has a Stripe subscription.
    @Test(arguments: [
        PlanRowTestCase(
            expectedShowPlanRow: false,
            hasPersonalSubscription: nil,
            hasPremiumBeyondTrial: false,
            hasPremiumPersonally: false,
            isInAppUpgradeAvailable: false,
        ),
        PlanRowTestCase(
            expectedShowPlanRow: false,
            hasPersonalSubscription: nil,
            hasPremiumBeyondTrial: false,
            hasPremiumPersonally: false,
            isInAppUpgradeAvailable: false,
        ),
        PlanRowTestCase(
            expectedShowPlanRow: true,
            hasPersonalSubscription: nil,
            hasPremiumBeyondTrial: false,
            hasPremiumPersonally: false,
            isInAppUpgradeAvailable: true,
        ),
        PlanRowTestCase(
            expectedShowPlanRow: true,
            hasPersonalSubscription: true,
            hasPremiumBeyondTrial: false,
            hasPremiumPersonally: false,
            isInAppUpgradeAvailable: true,
        ),
        PlanRowTestCase(
            expectedShowPlanRow: true,
            hasPersonalSubscription: false,
            hasPremiumBeyondTrial: false,
            hasPremiumPersonally: false,
            isInAppUpgradeAvailable: true,
        ),
        PlanRowTestCase(
            expectedShowPlanRow: false,
            hasPersonalSubscription: nil,
            hasPremiumBeyondTrial: true,
            hasPremiumPersonally: false,
            isInAppUpgradeAvailable: true,
        ),
        PlanRowTestCase(
            expectedShowPlanRow: false,
            hasPersonalSubscription: true,
            hasPremiumBeyondTrial: true,
            hasPremiumPersonally: false,
            isInAppUpgradeAvailable: true,
        ),
        PlanRowTestCase(
            expectedShowPlanRow: false,
            hasPersonalSubscription: false,
            hasPremiumBeyondTrial: true,
            hasPremiumPersonally: false,
            isInAppUpgradeAvailable: true,
        ),
        PlanRowTestCase(
            expectedShowPlanRow: true,
            hasPersonalSubscription: nil,
            hasPremiumBeyondTrial: true,
            hasPremiumPersonally: true,
            isInAppUpgradeAvailable: true,
        ),
        PlanRowTestCase(
            expectedShowPlanRow: true,
            hasPersonalSubscription: true,
            hasPremiumBeyondTrial: true,
            hasPremiumPersonally: true,
            isInAppUpgradeAvailable: true,
        ),
        PlanRowTestCase(
            expectedShowPlanRow: false,
            hasPersonalSubscription: false,
            hasPremiumBeyondTrial: true,
            hasPremiumPersonally: true,
            isInAppUpgradeAvailable: true,
        ),
    ])
    func perform_appeared_planRow(testCase: PlanRowTestCase) async {
        billingService.hasPersonalSubscriptionReturnValue = testCase.hasPersonalSubscription
        billingRepository.isInAppUpgradeAvailableOutsideSelfHostedReturnValue = testCase.isInAppUpgradeAvailable
        premiumStatusService.doesAccountHavePremiumPersonallyReturnValue = testCase.hasPremiumPersonally
        premiumStatusService.doesAccountHavePremiumBeyondTrialReturnValue = testCase.hasPremiumBeyondTrial

        await subject.perform(.appeared)

        #expect(subject.state.hasPremium == testCase.hasPremiumBeyondTrial)
        #expect(subject.state.showPlanRow == testCase.expectedShowPlanRow)
    }

    /// `perform(_:)` with `.appeared` sets `showPlanRow` from the cached subscription status, then
    /// refreshes the subscription status for a user with personal Premium and sets `showPlanRow`
    /// from the refreshed status.
    @Test(arguments: [
        PlanRowRefreshTestCase(
            cachedSubscriptionAfterRefresh: false,
            cachedSubscriptionBeforeRefresh: nil,
            expectedShowPlanRowAfterRefresh: false,
            expectedShowPlanRowBeforeRefresh: true,
        ),
        PlanRowRefreshTestCase(
            cachedSubscriptionAfterRefresh: false,
            cachedSubscriptionBeforeRefresh: true,
            expectedShowPlanRowAfterRefresh: false,
            expectedShowPlanRowBeforeRefresh: true,
        ),
        PlanRowRefreshTestCase(
            cachedSubscriptionAfterRefresh: true,
            cachedSubscriptionBeforeRefresh: false,
            expectedShowPlanRowAfterRefresh: true,
            expectedShowPlanRowBeforeRefresh: false,
        ),
    ])
    func perform_appeared_planRow_refreshesSubscriptionStatus(testCase: PlanRowRefreshTestCase) async {
        billingService.hasPersonalSubscriptionReturnValue = testCase.cachedSubscriptionBeforeRefresh
        premiumStatusService.doesAccountHavePremiumPersonallyReturnValue = true
        premiumStatusService.doesAccountHavePremiumBeyondTrialReturnValue = true
        var showPlanRowBeforeRefresh: Bool?
        billingService.refreshSubscriptionStatusClosure = { _ in
            showPlanRowBeforeRefresh = subject.state.showPlanRow
            billingService.hasPersonalSubscriptionReturnValue = testCase.cachedSubscriptionAfterRefresh
        }

        await subject.perform(.appeared)

        #expect(billingService.refreshSubscriptionStatusCallsCount == 1)
        #expect(billingService.refreshSubscriptionStatusReceivedSubscription == nil)
        #expect(showPlanRowBeforeRefresh == testCase.expectedShowPlanRowBeforeRefresh)
        #expect(subject.state.showPlanRow == testCase.expectedShowPlanRowAfterRefresh)
    }

    /// `perform(_:)` with `.appeared` shows the Plan row and doesn't set `hasPremium` for a reverse
    /// Premium trial user.
    @Test
    func perform_appeared_planRow_premiumTrial() async {
        billingService.hasPersonalSubscriptionReturnValue = Bool?.none
        premiumStatusService.doesAccountHavePremiumBeyondTrialReturnValue = false
        premiumStatusService.doesAccountHavePremiumPersonallyReturnValue = false
        premiumStatusService.doesAccountHavePremiumReturnValue = true
        vaultRepository.doesActiveAccountHavePremiumResult = true

        await subject.perform(.appeared)

        #expect(subject.state.showPlanRow)
        #expect(!subject.state.hasPremium)
    }

    /// `perform(_:)` with `.appeared` sets the days left in the reverse Premium trial and shows
    /// the Plan row without its badge, including where the in-app upgrade isn't available and the Plan row is
    /// otherwise hidden.
    @Test(arguments: [true, false])
    func perform_appeared_planRow_premiumTrialDaysLeft(isInAppUpgradeAvailable: Bool) async {
        billingService.hasPersonalSubscriptionReturnValue = Bool?.none
        billingService.premiumTrialStateReturnValue = .active(
            daysLeft: 30,
            endDate: Date(year: 2027, month: 1, day: 2),
        )
        premiumStatusService.doesAccountHavePremiumBeyondTrialReturnValue = false
        premiumStatusService.doesAccountHavePremiumPersonallyReturnValue = false
        billingRepository.isInAppUpgradeAvailableOutsideSelfHostedReturnValue = isInAppUpgradeAvailable

        await subject.perform(.appeared)

        #expect(subject.state.isInAppUpgradeAvailable == isInAppUpgradeAvailable)
        #expect(subject.state.premiumTrialDaysLeft == 30)
        #expect(!subject.state.showPlanBadge)
        #expect(subject.state.showPlanRow)
    }

    /// `perform(_:)` with `.appeared` sets `isPremiumTrialEnded` and shows the Plan row without
    /// its badge while the notice that the reverse Premium trial has ended is showing, including
    /// where the in-app upgrade isn't available and the Plan row is otherwise hidden.
    @Test(arguments: [true, false])
    func perform_appeared_premiumTrialEnded(isInAppUpgradeAvailable: Bool) async {
        billingService.hasPersonalSubscriptionReturnValue = Bool?.none
        billingService.isPremiumTrialEndedNoticeVisibleReturnValue = true
        billingService.premiumTrialStateReturnValue = .ended(endDate: Date(year: 2027, month: 1, day: 2))
        premiumStatusService.doesAccountHavePremiumBeyondTrialReturnValue = false
        premiumStatusService.doesAccountHavePremiumPersonallyReturnValue = false
        billingRepository.isInAppUpgradeAvailableOutsideSelfHostedReturnValue = isInAppUpgradeAvailable

        await subject.perform(.appeared)

        #expect(subject.state.isPremiumTrialEnded)
        #expect(subject.state.premiumTrialDaysLeft == nil)
        #expect(!subject.state.showPlanBadge)
        #expect(subject.state.showPlanRow)
    }

    /// `perform(_:)` with `.appeared` goes back to the usual Plan row once the notice that the
    /// reverse Premium trial has ended is no longer showing.
    @Test(arguments: [true, false])
    func perform_appeared_premiumTrialEnded_noticeHidden(isInAppUpgradeAvailable: Bool) async {
        billingService.hasPersonalSubscriptionReturnValue = Bool?.none
        billingService.premiumTrialStateReturnValue = .ended(endDate: Date(year: 2027, month: 1, day: 2))
        premiumStatusService.doesAccountHavePremiumBeyondTrialReturnValue = false
        premiumStatusService.doesAccountHavePremiumPersonallyReturnValue = false
        billingRepository.isInAppUpgradeAvailableOutsideSelfHostedReturnValue = isInAppUpgradeAvailable

        await subject.perform(.appeared)

        #expect(!subject.state.isPremiumTrialEnded)
        #expect(subject.state.showPlanRow == isInAppUpgradeAvailable)
    }

    /// `perform(_:)` with `.appeared` doesn't show the reverse Premium trial on a self-hosted server.
    @Test
    func perform_appeared_planRow_premiumTrial_selfHosted() async {
        billingRepository.isInAppUpgradeAvailableOutsideSelfHostedReturnValue = false
        billingService.hasPersonalSubscriptionReturnValue = Bool?.none
        billingService.isSelfHostedReturnValue = true
        billingService.premiumTrialStateReturnValue = .active(
            daysLeft: 30,
            endDate: Date(year: 2027, month: 1, day: 2),
        )
        premiumStatusService.doesAccountHavePremiumBeyondTrialReturnValue = false
        premiumStatusService.doesAccountHavePremiumPersonallyReturnValue = false

        await subject.perform(.appeared)

        #expect(subject.state.premiumTrialDaysLeft == nil)
        #expect(!subject.state.showPlanRow)
    }

    // MARK: Tests - perform(.appeared) — upgraded to Premium action card

    /// `perform(_:)` with `.appeared` sets `shouldShowUpgradedToPremiumActionCard` to the value
    /// returned by the billing service.
    @Test(arguments: [true, false])
    func perform_appeared_showUpgradedToPremiumActionCard(shouldShow: Bool) async {
        billingService.shouldShowUpgradedToPremiumActionCardReturnValue = shouldShow

        await subject.perform(.appeared)

        #expect(subject.state.shouldShowUpgradedToPremiumActionCard == shouldShow)
    }

    // MARK: Tests - perform(.dismissUpgradedToPremiumActionCard)

    /// `perform(_:)` with `.dismissUpgradedToPremiumActionCard` hides the card and persists the
    /// dismissal.
    @Test
    func perform_dismissUpgradedToPremiumActionCard() async {
        subject.state.shouldShowUpgradedToPremiumActionCard = true

        await subject.perform(.dismissUpgradedToPremiumActionCard)

        #expect(!subject.state.shouldShowUpgradedToPremiumActionCard)
        #expect(billingService.setUpgradedToPremiumActionCardDismissedCallsCount == 1)
    }

    // MARK: Tests - perform(.planPressed)

    /// `perform(_:)` with `.planPressed` starts the in-app Premium upgrade with a loading overlay
    /// when the subscription fetch returns a 404.
    @Test
    func perform_planPressed_freeUser_noSubscription() async {
        subject.state.hasPremium = false
        billingService.getSubscriptionThrowableError = GetSubscriptionRequestError.noSubscription

        await subject.perform(.planPressed)

        #expect(premiumUpgradeHelper.startInAppPremiumUpgradeCalled)
        #expect(coordinator.loadingOverlaysShown == [LoadingOverlayState(title: Localizations.loading)])
        #expect(!errorReporter.errors.contains { $0 is GetSubscriptionRequestError })
    }

    /// `perform(_:)` with `.planPressed` shows an error alert with a loading overlay and reports
    /// the error when the subscription fetch fails with a non-404 error.
    @Test
    func perform_planPressed_freeUser_subscriptionFetchError() async {
        subject.state.hasPremium = false
        billingService.getSubscriptionThrowableError = BitwardenTestError.example

        await subject.perform(.planPressed)

        #expect(coordinator.errorAlertsShown.count == 1)
        #expect(coordinator.loadingOverlaysShown == [LoadingOverlayState(title: Localizations.loading)])
        #expect(errorReporter.errors.contains { $0 as? BitwardenTestError == .example })
    }

    /// `perform(_:)` with `.planPressed` navigates to the reverse Premium trial details while the
    /// trial is running.
    @Test
    func perform_planPressed_premiumTrial() async {
        subject.state.premiumTrialDaysLeft = 30

        await subject.perform(.planPressed)

        #expect(coordinator.routes.last == .premiumTrialPlan)
        #expect(coordinator.loadingOverlaysShown.isEmpty)
    }

    /// `perform(_:)` with `.planPressed` navigates to the reverse Premium trial details while the
    /// user is being told that the trial has ended.
    @Test
    func perform_planPressed_premiumTrialEnded() async {
        subject.state.isPremiumTrialEnded = true

        await subject.perform(.planPressed)

        #expect(coordinator.routes.last == .premiumTrialPlan)
        #expect(coordinator.loadingOverlaysShown.isEmpty)
    }

    /// `perform(_:)` with `.planPressed` navigates to the Premium plan screen without a loading
    /// overlay when the user has Premium.
    @Test
    func perform_planPressed_hasPremium() async {
        subject.state.hasPremium = true

        await subject.perform(.planPressed)

        #expect(coordinator.routes.last == .premiumPlan(nil))
        #expect(coordinator.loadingOverlaysShown.isEmpty)
    }

    /// `perform(_:)` with `.planPressed` starts the in-app Premium upgrade with a loading overlay
    /// when the subscription status is not a trouble state.
    @Test(arguments: [PremiumPlanStatus.active, .unknown])
    func perform_planPressed_nonTroubleStatus(status: PremiumPlanStatus) async {
        subject.state.hasPremium = false
        billingService.getSubscriptionReturnValue = .fixture(status: status)

        await subject.perform(.planPressed)

        #expect(premiumUpgradeHelper.startInAppPremiumUpgradeCalled)
        #expect(coordinator.loadingOverlaysShown == [LoadingOverlayState(title: Localizations.loading)])
    }

    /// `perform(_:)` with `.planPressed` navigates to the Premium plan screen with a loading
    /// overlay when the subscription status is a trouble state.
    @Test(arguments: [
        PremiumPlanStatus.canceled,
        .expired,
        .pastDue,
        .pendingCancellation,
        .unpaid,
        .updatePayment,
    ])
    func perform_planPressed_troubleStatus(status: PremiumPlanStatus) async {
        subject.state.hasPremium = false
        let subscription = PremiumSubscription.fixture(status: status)
        billingService.getSubscriptionReturnValue = subscription

        await subject.perform(.planPressed)

        #expect(coordinator.routes.last == .premiumPlan(subscription))
        #expect(coordinator.loadingOverlaysShown == [LoadingOverlayState(title: Localizations.loading)])
    }

    // MARK: Tests - receive(.learnMoreAboutPremium)

    /// `receive(_:)` with `.learnMoreAboutPremium` sets the learn more URL, hides the card, and
    /// persists the dismissal.
    @Test
    func receive_learnMoreAboutPremium() async throws {
        subject.state.shouldShowUpgradedToPremiumActionCard = true

        subject.receive(.learnMoreAboutPremium)

        #expect(subject.state.url == ExternalLinksConstants.learnMoreAboutPremium)
        #expect(!subject.state.shouldShowUpgradedToPremiumActionCard)
        try await waitForAsync { billingService.setUpgradedToPremiumActionCardDismissedCallsCount == 1 }
        #expect(billingService.setUpgradedToPremiumActionCardDismissedCallsCount == 1)
    }
}

// MARK: - PlanBadgeTestCase

/// Input/output data for the `perform_appeared_planBadge` parameterized test.
struct PlanBadgeTestCase: Sendable {
    let hasPersonalSubscription: Bool?
    let hasPremiumBeyondTrial: Bool
    let isDismissed: Bool
    let isPlanBadgeShown: Bool
    let isRowShown: Bool
}

// MARK: - PlanRowRefreshTestCase

/// Input/output data for the `perform_appeared_planRow_refreshesSubscriptionStatus` parameterized
/// test.
struct PlanRowRefreshTestCase: Sendable {
    let cachedSubscriptionAfterRefresh: Bool
    let cachedSubscriptionBeforeRefresh: Bool?
    let expectedShowPlanRowAfterRefresh: Bool
    let expectedShowPlanRowBeforeRefresh: Bool
}

// MARK: - PlanRowTestCase

/// Input/output data for the `perform_appeared_planRow` parameterized test.
struct PlanRowTestCase: Sendable {
    let expectedShowPlanRow: Bool
    let hasPersonalSubscription: Bool?
    let hasPremiumBeyondTrial: Bool
    let hasPremiumPersonally: Bool
    let isInAppUpgradeAvailable: Bool
}
