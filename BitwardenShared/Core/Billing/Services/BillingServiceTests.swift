import BitwardenKit
import BitwardenKitMocks
import Combine
import Foundation
import TestHelpers
import Testing

@testable import BitwardenShared
@testable import BitwardenSharedMocks

// MARK: - BillingServiceTests

// swiftlint:disable file_length

/// Tests for the `BillingService` methods that don't touch cached billing state — checkout,
/// subscription/plan lookups, self-hosted detection, and the `premiumStatusChanged` push handler.
@MainActor
struct BillingServiceTests { // swiftlint:disable:this type_body_length
    // MARK: Properties

    var billingAPIService: MockBillingAPIService!
    var billingStateService: MockBillingStateService!
    var configService: MockConfigService!
    var environmentService: MockEnvironmentService!
    var errorReporter: MockErrorReporter!
    var stateService: MockStateService!
    var syncService: MockSyncService!
    var subject: DefaultBillingService!

    // MARK: Initialization

    init() {
        billingAPIService = MockBillingAPIService()
        billingAPIService.getSubscriptionReturnValue = .fixture()
        billingStateService = MockBillingStateService()
        billingStateService.getSubscriptionAttentionCardVisibleReturnValue = false
        billingStateService.getUpgradedToPremiumActionCardVisibleReturnValue = false
        configService = MockConfigService()
        environmentService = MockEnvironmentService.withDefaults()
        environmentService.region = .unitedStates
        errorReporter = MockErrorReporter()
        stateService = MockStateService()
        stateService.activeAccount = .fixture()
        syncService = MockSyncService()
        subject = DefaultBillingService(
            billingAPIService: billingAPIService,
            billingStateService: billingStateService,
            configService: configService,
            environmentService: environmentService,
            errorReporter: errorReporter,
            stateService: stateService,
            syncService: syncService,
            timeProvider: MockTimeProvider(.currentTime),
            debounceInterval: .milliseconds(100),
        )
    }

    // MARK: Tests

    /// A new server config with the reverse Premium trial flag off clears the user's trial
    /// without syncing.
    @Test
    func configPublisher_premiumTrialDisabled_clearsTrial() async throws {
        configService.featureFlagsBool[.reversePremiumTrial] = false

        configService.configSubject.send(MetaServerConfig(isPreAuth: false, userId: "1", serverConfig: nil))

        try await waitForAsync { billingStateService.clearPremiumTrialEndDateCallsCount == 1 }
        #expect(billingStateService.clearPremiumTrialEndDateReceivedUserId == "1")
        #expect(!syncService.didFetchSync)
    }

    /// A new server config with the reverse Premium trial flag on leaves the user's trial alone
    /// and doesn't sync.
    @Test
    func configPublisher_premiumTrialEnabled_keepsTrial() async throws {
        configService.featureFlagsBool[.reversePremiumTrial] = true

        configService.configSubject.send(MetaServerConfig(isPreAuth: false, userId: "1", serverConfig: nil))

        try await Task.sleep(nanoseconds: 200_000_000)
        #expect(billingStateService.clearPremiumTrialEndDateCallsCount == 0)
        #expect(!syncService.didFetchSync)
    }

    /// A pre-auth server config, or one without a user, doesn't clear a trial.
    @Test(arguments: [(true, "1"), (false, nil)])
    func configPublisher_premiumTrialDisabled_noUser(isPreAuth: Bool, userId: String?) async throws {
        configService.featureFlagsBool[.reversePremiumTrial] = false

        configService.configSubject.send(MetaServerConfig(isPreAuth: isPreAuth, userId: userId, serverConfig: nil))

        try await Task.sleep(nanoseconds: 200_000_000)
        #expect(billingStateService.clearPremiumTrialEndDateCallsCount == 0)
    }

    /// `createCheckoutSession()` returns the URL when it uses HTTPS scheme.
    @Test
    func createCheckoutSession_success() async throws {
        let expectedURL = URL(string: "https://checkout.stripe.com/session")!
        billingAPIService.createCheckoutSessionReturnValue = CheckoutSessionResponseModel(
            checkoutSessionUrl: expectedURL,
        )

        let result = try await subject.createCheckoutSession()

        #expect(billingAPIService.createCheckoutSessionCallsCount == 1)
        #expect(result == expectedURL)
    }

    /// `createCheckoutSession()` throws `invalidCheckoutUrl` when the URL uses HTTP scheme.
    @Test
    func createCheckoutSession_invalidUrl_http() async throws {
        let httpURL = URL(string: "http://checkout.stripe.com/session")!
        billingAPIService.createCheckoutSessionReturnValue = CheckoutSessionResponseModel(
            checkoutSessionUrl: httpURL,
        )

        await #expect(throws: BillingError.invalidCheckoutUrl) {
            _ = try await subject.createCheckoutSession()
        }

        #expect(billingAPIService.createCheckoutSessionCallsCount == 1)
    }

    /// `createCheckoutSession()` throws `invalidCheckoutUrl` when the URL has no scheme.
    @Test
    func createCheckoutSession_invalidUrl_noScheme() async throws {
        let noSchemeURL = URL(string: "checkout.stripe.com/session")!
        billingAPIService.createCheckoutSessionReturnValue = CheckoutSessionResponseModel(
            checkoutSessionUrl: noSchemeURL,
        )

        await #expect(throws: BillingError.invalidCheckoutUrl) {
            _ = try await subject.createCheckoutSession()
        }

        #expect(billingAPIService.createCheckoutSessionCallsCount == 1)
    }

    /// `createCheckoutSession()` propagates errors from the API service.
    @Test
    func createCheckoutSession_apiError() async throws {
        billingAPIService.createCheckoutSessionThrowableError = URLError(.notConnectedToInternet)

        await #expect(throws: URLError.self) {
            try await subject.createCheckoutSession()
        }

        #expect(billingAPIService.createCheckoutSessionCallsCount == 1)
    }

    /// `getPortalUrl()` returns the URL when it uses HTTPS scheme.
    @Test
    func getPortalUrl_success() async throws {
        let expectedURL = URL(string: "https://billing.stripe.com/portal/session")!
        billingAPIService.getPortalUrlReturnValue = .init(url: expectedURL)

        let result = try await subject.getPortalUrl()

        #expect(billingAPIService.getPortalUrlCallsCount == 1)
        #expect(result == expectedURL)
    }

    /// `getPortalUrl()` throws `invalidPortalUrl` when the URL uses HTTP scheme.
    @Test
    func getPortalUrl_nonHttpsUrl_throwsInvalidPortalUrl() async throws {
        let httpURL = URL(string: "http://billing.stripe.com/portal/session")!
        billingAPIService.getPortalUrlReturnValue = .init(url: httpURL)

        await #expect(throws: BillingError.invalidPortalUrl) {
            _ = try await subject.getPortalUrl()
        }

        #expect(billingAPIService.getPortalUrlCallsCount == 1)
    }

    /// `getPremiumPlan()` returns the Premium plan from the API service.
    @Test
    func getPremiumPlan_success() async throws {
        let expectedPlan = PremiumPlanResponseModel(
            available: true,
            legacyYear: nil,
            name: "Premium",
            seat: PlanPricingResponseModel(
                price: 19.80,
                provided: 0,
                stripePriceId: "premium-annually-2026",
            ),
            storage: PlanPricingResponseModel(
                price: 4,
                provided: 5,
                stripePriceId: "personal-storage-gb-annually",
            ),
        )
        billingAPIService.getPremiumPlanReturnValue = expectedPlan

        let result = try await subject.getPremiumPlan()

        #expect(billingAPIService.getPremiumPlanCallsCount == 1)
        #expect(result == expectedPlan)
    }

    /// `getPremiumPlan()` propagates errors from the API service.
    @Test
    func getPremiumPlan_apiError() async throws {
        billingAPIService.getPremiumPlanThrowableError = URLError(.notConnectedToInternet)

        await #expect(throws: URLError.self) {
            try await subject.getPremiumPlan()
        }

        #expect(billingAPIService.getPremiumPlanCallsCount == 1)
    }

    /// `getSubscription()` propagates errors from the API service.
    @Test
    func getSubscription_apiError() async throws {
        billingAPIService.getSubscriptionThrowableError = URLError(.notConnectedToInternet)

        await #expect(throws: URLError.self) {
            try await subject.getSubscription()
        }

        #expect(billingAPIService.getSubscriptionCallsCount == 1)
    }

    /// `getSubscription()` maps canceled status correctly.
    @Test
    func getSubscription_canceled() async throws {
        billingAPIService.getSubscriptionReturnValue = .fixture(
            canceled: Date(timeIntervalSince1970: 1_800_000_000),
            status: .canceled,
        )

        let result = try await subject.getSubscription()

        #expect(result.status == .canceled)
        #expect(result.canceled != nil)
    }

    /// `getSubscription()` includes cart-level discount in the total discount.
    @Test
    func getSubscription_cartDiscount() async throws {
        billingAPIService.getSubscriptionReturnValue = .fixture(
            cart: .fixture(
                discount: BitwardenDiscountResponseModel(type: .amountOff, value: 5),
                passwordManager: PasswordManagerCartItemsResponseModel(
                    additionalStorage: nil,
                    seats: CartItemResponseModel(
                        cost: 20,
                        discount: nil,
                        quantity: 1,
                        translationKey: "premiumMembership",
                    ),
                ),
            ),
        )

        let result = try await subject.getSubscription()

        #expect(result.discount == 5)
    }

    /// `getSubscription()` maps past_due status correctly.
    @Test
    func getSubscription_pastDue() async throws {
        billingAPIService.getSubscriptionReturnValue = .fixture(
            gracePeriod: 14,
            status: .pastDue,
            suspension: Date(timeIntervalSince1970: 1_803_219_691),
        )

        let result = try await subject.getSubscription()

        #expect(result.status == .pastDue)
        #expect(result.gracePeriod == 14)
        #expect(result.suspension != nil)
    }

    /// `getSubscription()` maps the API response to a `PremiumSubscription` domain model.
    @Test
    func getSubscription_success() async throws {
        billingAPIService.getSubscriptionReturnValue = .fixture(
            cart: .fixture(
                estimatedTax: 4.55,
                passwordManager: PasswordManagerCartItemsResponseModel(
                    additionalStorage: CartItemResponseModel(
                        cost: 4,
                        discount: nil,
                        quantity: 2,
                        translationKey: "additionalStorage",
                    ),
                    seats: CartItemResponseModel(
                        cost: 19.8,
                        discount: BitwardenDiscountResponseModel(type: .percentOff, value: 10),
                        quantity: 1,
                        translationKey: "premiumMembership",
                    ),
                ),
            ),
            gracePeriod: 14,
            nextCharge: Date(timeIntervalSince1970: 1_803_219_691),
        )

        let result = try await subject.getSubscription()

        #expect(billingAPIService.getSubscriptionCallsCount == 1)
        #expect(result.cadence == .annually)
        #expect(result.seatsCost == 19.8)
        #expect(result.storageCost == 8)
        #expect(result.discount == 1.98)
        #expect(result.estimatedTax == 4.55)
        #expect(result.gracePeriod == 14)
        #expect(result.status == .active)
        #expect(result.nextCharge != nil)
    }

    /// `getSubscription()` maps unpaid status to its own `.unpaid` plan status.
    @Test
    func getSubscription_unpaid() async throws {
        billingAPIService.getSubscriptionReturnValue = .fixture(
            cancelAt: Date(timeIntervalSince1970: 1_803_219_691),
            status: .unpaid,
        )

        let result = try await subject.getSubscription()

        #expect(result.status == .unpaid)
        #expect(result.cancelAt != nil)
    }

    /// `isPlanBadgeDismissed()` returns the dismissed value read from the state service.
    @Test(arguments: [false, true])
    func isPlanBadgeDismissed(dismissed: Bool) async {
        billingStateService.getPlanBadgeDismissedReturnValue = dismissed

        let result = await subject.isPlanBadgeDismissed()

        #expect(result == dismissed)
    }

    /// `isPlanBadgeDismissed()` logs the error and returns `false` when the state read throws.
    @Test
    func isPlanBadgeDismissed_error() async {
        billingStateService.getPlanBadgeDismissedThrowableError = StateServiceError.noActiveAccount

        let result = await subject.isPlanBadgeDismissed()

        #expect(result == false)
        #expect(errorReporter.errors as? [StateServiceError] == [.noActiveAccount])
    }

    /// `premiumCheckoutCanceled()` publishes `.canceled`.
    @Test
    func premiumCheckoutCanceled() async throws {
        var statuses = [PremiumCheckoutStatus]()
        let cancellable = subject.premiumCheckoutStatusPublisher()
            .sink { statuses.append($0) }
        defer { cancellable.cancel() }

        subject.premiumCheckoutCanceled()

        try await waitForAsync { !statuses.isEmpty }
        #expect(statuses == [.canceled])
    }

    /// `premiumCheckoutStatusPublisher()` doesn't replay an earlier status to a later subscriber.
    @Test
    func premiumCheckoutStatusPublisher_doesNotReplayToLateSubscriber() async throws {
        var earlyStatuses = [PremiumCheckoutStatus]()
        let earlyCancellable = subject.premiumCheckoutStatusPublisher()
            .sink { earlyStatuses.append($0) }
        defer { earlyCancellable.cancel() }
        subject.premiumCheckoutCanceled()
        try await waitForAsync { earlyStatuses.count == 1 }

        var lateStatuses = [PremiumCheckoutStatus]()
        let lateCancellable = subject.premiumCheckoutStatusPublisher()
            .sink { lateStatuses.append($0) }
        defer { lateCancellable.cancel() }
        try await Task.sleep(nanoseconds: 200_000_000)
        subject.premiumCheckoutCanceled()

        try await waitForAsync { earlyStatuses.count == 2 }
        #expect(lateStatuses.count == 1)
    }

    /// `premiumStatusChanged()` force-syncs an account that already has Premium — the server
    /// sends this push after every successful Premium payment (e.g. a past-due user paying),
    /// which a Premium account's attention card needs to pick up.
    @Test
    func premiumStatusChanged_alreadyHasPremium_forceSyncs() async {
        stateService.doesActiveAccountHavePremiumResult = true

        await subject.premiumStatusChanged()

        #expect(syncService.didFetchSync)
        #expect(syncService.fetchSyncForceSync == true)
    }

    /// `premiumStatusChanged()` only syncs: it publishes no checkout status, writes neither action
    /// card, and leaves the subscription attention refresh to the sync's own completion handling,
    /// even when the sync lands Premium.
    @Test
    func premiumStatusChanged_premiumLanded_onlySyncs() async throws {
        stateService.doesActiveAccountHavePremiumResult = false
        syncService.fetchSyncHandler = {
            stateService.doesActiveAccountHavePremiumResult = true
        }
        var statuses = [PremiumCheckoutStatus]()
        let cancellable = subject.premiumCheckoutStatusPublisher()
            .sink { statuses.append($0) }
        defer { cancellable.cancel() }

        await subject.premiumStatusChanged()

        // Wait out the 100ms debounce so a published status would have been delivered.
        try await Task.sleep(nanoseconds: 200_000_000)
        #expect(statuses.isEmpty)
        #expect(syncService.didFetchSync)
        #expect(syncService.fetchSyncForceSync == true)
        #expect(!billingAPIService.getSubscriptionCalled)
        #expect(!billingStateService.setSubscriptionAttentionCardVisibleCalled)
        #expect(!billingStateService.setUpgradedToPremiumActionCardVisibleCalled)
    }

    /// `premiumStatusChanged()` force-syncs a self-hosted account — self-hosted license changes
    /// send this push without bumping the account revision date.
    @Test
    func premiumStatusChanged_selfHosted_forceSyncs() async {
        environmentService.region = .selfHosted

        await subject.premiumStatusChanged()

        #expect(syncService.didFetchSync)
        #expect(syncService.fetchSyncForceSync == true)
    }

    /// `premiumStatusChanged()` logs the error and publishes no checkout status when the sync fails.
    @Test
    func premiumStatusChanged_syncError_logsError() async throws {
        syncService.fetchSyncResult = .failure(URLError(.notConnectedToInternet))
        var statuses = [PremiumCheckoutStatus]()
        let cancellable = subject.premiumCheckoutStatusPublisher()
            .sink { statuses.append($0) }
        defer { cancellable.cancel() }

        await subject.premiumStatusChanged()

        // Wait out the 100ms debounce so a published status would have been delivered.
        try await Task.sleep(nanoseconds: 200_000_000)
        #expect(statuses.isEmpty)
        #expect(errorReporter.errors.first is URLError)
    }

    /// `isSelfHosted()` returns `false` when the region is not self-hosted.
    @Test
    func isSelfHosted_cloudRegion_returnsFalse() async {
        environmentService.region = .unitedStates

        let result = await subject.isSelfHosted()

        #expect(result == false)
    }

    /// `isSelfHosted()` returns `true` when self-hosted and the debug flag is off.
    @Test
    func isSelfHosted_selfHostedRegion_debugFlagOff_returnsTrue() async {
        environmentService.region = .selfHosted
        configService.featureFlagsBool[.debugDisableSelfHostPremiumCheck] = false

        let result = await subject.isSelfHosted()

        #expect(result == true)
    }

    /// `isSelfHosted()` returns `false` when self-hosted but the debug override flag is enabled.
    @Test
    func isSelfHosted_selfHostedRegion_debugFlagOn_returnsFalse() async {
        environmentService.region = .selfHosted
        configService.featureFlagsBool[.debugDisableSelfHostPremiumCheck] = true

        let result = await subject.isSelfHosted()

        #expect(result == false)
    }

    /// `isSelfHosted()` returns `true` for the internal QA region (any `bitwarden.pw` host) when
    /// the debug flag is off, matching how `.internal` is treated as self-hosted elsewhere.
    @Test
    func isSelfHosted_internalRegion_debugFlagOff_returnsTrue() async {
        environmentService.region = .internal
        configService.featureFlagsBool[.debugDisableSelfHostPremiumCheck] = false

        let result = await subject.isSelfHosted()

        #expect(result == true)
    }

    /// `isSelfHosted()` returns `false` for the internal QA region when the debug override flag is enabled.
    @Test
    func isSelfHosted_internalRegion_debugFlagOn_returnsFalse() async {
        environmentService.region = .internal
        configService.featureFlagsBool[.debugDisableSelfHostPremiumCheck] = true

        let result = await subject.isSelfHosted()

        #expect(result == false)
    }

    /// `setPlanBadgeDismissed()` records the Plan badge as dismissed.
    @Test
    func setPlanBadgeDismissed() async {
        await subject.setPlanBadgeDismissed()

        #expect(billingStateService.setPlanBadgeDismissedReceivedArguments?.dismissed == true)
        #expect(billingStateService.setPlanBadgeDismissedReceivedArguments?.userId == nil)
    }

    /// `setPlanBadgeDismissed()` logs the error when the state write throws.
    @Test
    func setPlanBadgeDismissed_error() async {
        billingStateService.setPlanBadgeDismissedThrowableError = StateServiceError.noActiveAccount

        await subject.setPlanBadgeDismissed()

        #expect(errorReporter.errors as? [StateServiceError] == [.noActiveAccount])
    }
}
