import BitwardenKit
import Combine
import Foundation

// swiftlint:disable file_length

// MARK: - BillingService

/// A protocol for a service used to manage billing operations.
///
protocol BillingService: AnyObject { // sourcery: AutoMockable
    /// The callback URL scheme used by the Stripe checkout web authentication session.
    var checkoutCallbackUrlScheme: String { get }

    /// Clears the account's pending Premium upgrade and reveals the "Upgraded to Premium" action
    /// card once the personally purchased Premium has arrived. Does nothing for an account with no
    /// pending upgrade, so this can safely run after every sync.
    ///
    /// This is the only place a pending upgrade completes.
    ///
    /// - Parameters:
    ///   - userId: The account to complete the pending upgrade for.
    ///
    func completeUpgradeIfPending(userId: String) async

    /// Creates a checkout session for Premium upgrade and returns the checkout URL.
    ///
    /// - Returns: A validated HTTPS URL for the checkout session.
    /// - Throws: `BillingError.invalidCheckoutUrl` if the URL is invalid or not HTTPS.
    ///
    func createCheckoutSession() async throws -> URL

    /// Reveals the "Upgraded to Premium" action card when the account's personal Premium has
    /// changed from `false` to `true` since the last sync, and records the current value for the
    /// next comparison. Does nothing but record when no value has been recorded yet, so this can
    /// safely run after every sync.
    ///
    /// - Parameters:
    ///   - userId: The account that synced.
    ///
    func detectOutOfBandUpgrade(userId: String) async

    /// Creates a customer portal session for managing the Premium subscription.
    ///
    /// - Returns: A validated HTTPS URL for the customer portal.
    /// - Throws: `BillingError.invalidPortalUrl` if the URL is not HTTPS.
    ///
    func getPortalUrl() async throws -> URL

    /// Gets the Premium subscription plan details.
    ///
    /// - Returns: A `PremiumPlanResponseModel` containing the Premium plan details.
    ///
    func getPremiumPlan() async throws -> PremiumPlanResponseModel

    /// Gets the user's subscription details.
    ///
    /// - Returns: A `PremiumSubscription` containing the flattened subscription details.
    ///
    func getSubscription() async throws -> PremiumSubscription

    /// Gets whether the active account has a Stripe subscription for personal Premium, as last
    /// recorded by `refreshSubscriptionStatus(subscription:)`.
    ///
    /// - Returns: Whether the account has a Stripe subscription, or `nil` if the server hasn't yet
    ///   answered or the stored value couldn't be read.
    ///
    func hasPersonalSubscription() async -> Bool?

    /// Gets whether the Plan badge has been dismissed by the active account.
    ///
    /// If the stored value can't be read, the error is logged and the badge is treated as not
    /// dismissed.
    ///
    /// - Returns: Whether the Plan badge has been dismissed.
    ///
    func isPlanBadgeDismissed() async -> Bool

    /// Returns whether the active account has acknowledged the end of its reverse Premium trial.
    ///
    /// - Returns: Whether the end of the trial has been acknowledged.
    ///
    func isPremiumTrialEndAcknowledged() async -> Bool

    /// Returns whether the active account is being told that its reverse Premium trial has ended:
    /// for `Constants.premiumTrialEndedNoticeDays` days after the trial ends, or until the user
    /// acknowledges it.
    ///
    /// - Returns: Whether the notice that the trial has ended is showing.
    ///
    func isPremiumTrialEndedNoticeVisible() async -> Bool

    /// Gets whether the Premium upgrade banner has been dismissed by the active account.
    ///
    /// - Returns: Whether the banner has been dismissed.
    ///
    func isPremiumUpgradeBannerDismissed() async -> Bool

    /// Returns whether the current environment is effectively self-hosted for Premium upgrade checks.
    /// Returns `false` when the debug override flag is enabled, regardless of the actual region.
    ///
    func isSelfHosted() async -> Bool

    /// Notifies that the user canceled the Stripe checkout without completing payment,
    /// and publishes a `.canceled` status update.
    ///
    func premiumCheckoutCanceled()

    /// A publisher that emits the status of the Premium checkout sync process.
    ///
    func premiumCheckoutStatusPublisher() -> AnyPublisher<PremiumCheckoutStatus, Never>

    /// Notifies that the user completed payment in the Stripe checkout, marking the active
    /// account's upgrade pending, then force-syncing and publishing `.confirmed` or `.pending`.
    /// Does nothing if the account isn't eligible for the Premium upgrade path. The upgrade stays
    /// pending until a sync reports the purchased Premium.
    ///
    /// Marking the upgrade pending asserts that a purchase was made, so only call this after
    /// observing a successful Stripe callback. Use `retryPendingUpgrade()` for a user-initiated
    /// retry, which makes no such assertion.
    ///
    func premiumCheckoutSucceeded() async

    /// Notifies that a `premiumStatusChanged` push notification arrived, and force-syncs the
    /// active account. The sync's own completion handling reconciles a pending upgrade and
    /// refreshes the cached subscription status; this publishes no checkout status.
    ///
    /// This always syncs, whichever account the push names and whether or not the account already
    /// has Premium or is eligible for the Premium upgrade path. The server sends this push for
    /// changes that don't bump the account's revision date (e.g. a payment on a past-due
    /// subscription, or a self-hosted license change), so a non-forced sync would skip them.
    ///
    func premiumStatusChanged() async

    /// Returns the length in days of the active account's reverse Premium trial, from the
    /// account's creation date to the trial's end date.
    ///
    /// - Returns: The length of the trial in days, or
    ///   `Constants.premiumTrialDefaultLengthInDays` if it can't be derived.
    ///
    func premiumTrialLengthInDays() async -> Int

    /// Returns the state of the active account's reverse Premium trial for display.
    ///
    /// - Returns: The state of the trial, or `.noTrial` if the reverse Premium trial feature flag
    ///   is off, the account has Premium personally or from an organization, or the state can't
    ///   be read.
    ///
    func premiumTrialState() async -> PremiumTrialState

    /// Derives an account's position in the Premium upgrade lifecycle from its Premium status
    /// and its persisted pending flag.
    ///
    /// If the account can't be resolved, the error is logged and `.notPremium` is returned. If the
    /// pending flag can't be read, the error is logged and the account is treated as not pending.
    ///
    /// - Parameters:
    ///   - userId: The account to derive the state for. Defaults to the active account if `nil`.
    /// - Returns: The account's current `PremiumUpgradeLifecycleState`.
    ///
    func premiumUpgradeLifecycleState(userId: String?) async -> PremiumUpgradeLifecycleState

    /// Fetches the current subscription status, updates the visibility of the subscription
    /// attention action card, and stores whether the account has a Stripe subscription.
    ///
    /// This runs for all accounts eligible for the Premium upgrade path regardless of their
    /// current premium status.
    /// A user whose subscription has lapsed (e.g. unpaid after repeated payment failures) still
    /// needs their payment-problem state surfaced even though the server reports them as
    /// non-premium. Accounts with no personal subscription (free users) receive a
    /// `GetSubscriptionRequestError` and are handled silently — the card is hidden for them and
    /// the account is recorded as having no Stripe subscription. Any other failure leaves the
    /// stored Stripe subscription state unchanged.
    ///
    /// - Parameters:
    ///   - subscription: A previously fetched subscription to use, or `nil` to fetch fresh.
    ///
    func refreshSubscriptionStatus(subscription: PremiumSubscription?) async

    /// Retries an upgrade that is already pending. Like `premiumCheckoutSucceeded()`, but never
    /// marks an upgrade pending, so it's safe for a user-initiated retry that may not follow a
    /// real checkout.
    ///
    func retryPendingUpgrade() async

    /// Sets the Plan badge as dismissed for the active account, so it is not shown again until the
    /// account logs out.
    ///
    func setPlanBadgeDismissed() async

    /// Sets the end of the reverse Premium trial as acknowledged for the active account.
    ///
    func setPremiumTrialEndAcknowledged() async

    /// Sets the reverse Premium trial last day alert as shown for the active account.
    ///
    func setPremiumTrialLastDayAlertShown() async

    /// Sets the reverse Premium trial welcome as shown for the active account.
    ///
    func setPremiumTrialWelcomeShown() async

    /// Sets the Premium upgrade banner as dismissed for the active account, so it is not shown again.
    ///
    func setPremiumUpgradeBannerDismissed() async throws

    /// Sets the "Upgraded to Premium" action card as dismissed and clears its visibility flag.
    ///
    func setUpgradedToPremiumActionCardDismissed() async

    /// Returns whether the reverse Premium trial last day alert should be shown to the active
    /// account: its trial has one day left, the alert hasn't been shown on this device, and the
    /// server isn't self-hosted.
    ///
    /// - Returns: Whether the reverse Premium trial last day alert should be shown.
    ///
    func shouldShowPremiumTrialLastDayAlert() async -> Bool

    /// Returns whether the reverse Premium trial welcome should be shown to the active account:
    /// its trial is running with more than `Constants.premiumTrialEndingSoonDaysLeft` days left
    /// and the welcome hasn't been shown on this device.
    ///
    /// - Returns: Whether the reverse Premium trial welcome should be shown.
    ///
    func shouldShowPremiumTrialWelcome() async -> Bool

    /// Gets whether the subscription attention action card should be shown for the active account.
    ///
    /// - Returns: Whether the action card should be shown.
    ///
    func shouldShowSubscriptionAttentionCard() async -> Bool

    /// Gets whether the "Upgraded to Premium" action card should be shown for the active account.
    ///
    /// - Returns: Whether the action card should be shown.
    ///
    func shouldShowUpgradedToPremiumActionCard() async -> Bool
}

// MARK: - BillingService Convenience Methods

extension BillingService {
    /// Derives the active account's position in the Premium upgrade lifecycle.
    ///
    /// - Returns: The active account's current `PremiumUpgradeLifecycleState`.
    ///
    func premiumUpgradeLifecycleState() async -> PremiumUpgradeLifecycleState {
        await premiumUpgradeLifecycleState(userId: nil)
    }
}

// MARK: - DefaultBillingService

/// The default implementation of `BillingService`.
///
class DefaultBillingService: BillingService {
    // MARK: Properties

    /// The API service used for billing requests.
    private let billingAPIService: BillingAPIService

    /// The service used to manage the app's billing state.
    private let billingStateService: BillingStateService

    let checkoutCallbackUrlScheme = "bitwarden"

    /// The service used to manage feature flags.
    private let configService: ConfigService

    /// The debounce interval applied to the Premium checkout status publisher.
    private let debounceInterval: DispatchQueue.SchedulerTimeType.Stride

    /// The service used to manage the app's environment URLs.
    private let environmentService: EnvironmentService

    /// The service used by the application to report non-fatal errors.
    private let errorReporter: ErrorReporter

    /// Subject that emits the Premium checkout sync status.
    private let premiumCheckoutStatusSubject = PassthroughSubject<PremiumCheckoutStatus, Never>()

    /// The service used to manage the app's state.
    private let stateService: StateService

    /// The service used to handle syncing vault data with the API.
    private let syncService: SyncService

    /// The service used to get the present time.
    private let timeProvider: TimeProvider

    // MARK: Initialization

    /// Creates a new `DefaultBillingService`.
    ///
    /// - Parameters:
    ///   - billingAPIService: The API service used for billing requests.
    ///   - billingStateService: The service used to manage the app's billing state.
    ///   - configService: The service used to manage feature flags.
    ///   - environmentService: The service used to manage the app's environment URLs.
    ///   - errorReporter: The service used to report non-fatal errors.
    ///   - stateService: The service used to query premium account status.
    ///   - syncService: The service used to handle syncing vault data with the API.
    ///   - timeProvider: The service used to get the present time.
    ///   - debounceInterval: The debounce interval for the status publisher. Defaults to
    ///     `Constants.premiumCheckoutStatusDebounceInterval`.
    ///
    init(
        billingAPIService: BillingAPIService,
        billingStateService: BillingStateService,
        configService: ConfigService,
        environmentService: EnvironmentService,
        errorReporter: ErrorReporter,
        stateService: StateService,
        syncService: SyncService,
        timeProvider: TimeProvider,
        debounceInterval: DispatchQueue.SchedulerTimeType.Stride = Constants.premiumCheckoutStatusDebounceInterval,
    ) {
        self.billingAPIService = billingAPIService
        self.billingStateService = billingStateService
        self.configService = configService
        self.environmentService = environmentService
        self.errorReporter = errorReporter
        self.stateService = stateService
        self.syncService = syncService
        self.timeProvider = timeProvider
        self.debounceInterval = debounceInterval

        clearPremiumTrialWhenDisabled()
    }

    // MARK: Methods

    func completeUpgradeIfPending(userId: String) async {
        do {
            // A pending upgrade always comes from a personal checkout, so only personal Premium
            // completes it — an organization grant arriving mid-flight isn't the purchase landing.
            guard try await billingStateService.getPremiumUpgradePending(userId: userId),
                  await stateService.doesAccountHavePremiumPersonally(userId: userId)
            else {
                return
            }
            try await billingStateService.setPremiumUpgradePending(false, userId: userId)
            try await billingStateService.setUpgradedToPremiumActionCardVisible(true, userId: userId)
        } catch {
            errorReporter.log(error: error)
        }
    }

    func createCheckoutSession() async throws -> URL {
        let response = try await billingAPIService.createCheckoutSession()
        let url = response.checkoutSessionUrl
        // Ensure the checkout URL uses HTTPS to prevent man-in-the-middle attacks
        // when redirecting users to the payment provider.
        guard url.scheme == "https" else {
            throw BillingError.invalidCheckoutUrl
        }
        return url
    }

    func detectOutOfBandUpgrade(userId: String) async {
        do {
            let previous = try await billingStateService.getPreviousPersonalPremium(userId: userId)
            let current = await stateService.doesAccountHavePremiumPersonally(userId: userId)
            if previous != current {
                try await billingStateService.setPreviousPersonalPremium(current, userId: userId)
            }

            guard previous == false, current, await isEligibleForPremiumUpgradePath() else {
                return
            }
            try await billingStateService.setUpgradedToPremiumActionCardVisible(true, userId: userId)
        } catch {
            errorReporter.log(error: error)
        }
    }

    func getPortalUrl() async throws -> URL {
        let response = try await billingAPIService.getPortalUrl()
        let url = response.url
        guard url.scheme == "https" else {
            throw BillingError.invalidPortalUrl
        }
        return url
    }

    func getPremiumPlan() async throws -> PremiumPlanResponseModel {
        try await billingAPIService.getPremiumPlan()
    }

    func getSubscription() async throws -> PremiumSubscription {
        let response = try await billingAPIService.getSubscription()
        return PremiumSubscription(response: response)
    }

    func hasPersonalSubscription() async -> Bool? {
        do {
            return try await billingStateService.getHasPersonalSubscription()
        } catch {
            errorReporter.log(error: error)
            return nil
        }
    }

    func isPlanBadgeDismissed() async -> Bool {
        do {
            return try await billingStateService.getPlanBadgeDismissed()
        } catch {
            errorReporter.log(error: error)
            return false
        }
    }

    func isPremiumUpgradeBannerDismissed() async -> Bool {
        do {
            return try await billingStateService.getPremiumUpgradeBannerDismissed()
        } catch {
            errorReporter.log(error: error)
            return false
        }
    }

    func isSelfHosted() async -> Bool {
        guard environmentService.region == .selfHosted || environmentService.region == .internal else {
            return false
        }
        return await !configService.getFeatureFlag(.debugDisableSelfHostPremiumCheck)
    }

    func premiumCheckoutCanceled() {
        premiumCheckoutStatusSubject.send(.canceled)
    }

    func premiumCheckoutStatusPublisher() -> AnyPublisher<PremiumCheckoutStatus, Never> {
        premiumCheckoutStatusSubject
            .debounce(for: debounceInterval, scheduler: DispatchQueue.main)
            .eraseToAnyPublisher()
    }

    func premiumCheckoutSucceeded() async {
        guard await isEligibleForPremiumUpgradePath() else { return }

        let userId: String
        do {
            userId = try await stateService.getActiveAccountId()
        } catch {
            errorReporter.log(error: error)
            premiumCheckoutStatusSubject.send(.pending)
            return
        }

        do {
            try await billingStateService.setPremiumUpgradePending(true, userId: userId)
        } catch {
            errorReporter.log(error: error)
        }

        await syncAndReport(userId: userId)
    }

    func premiumStatusChanged() async {
        do {
            try await syncService.fetchSync(forceSync: true)
        } catch {
            errorReporter.log(error: error)
        }
    }

    func premiumUpgradeLifecycleState(userId: String?) async -> PremiumUpgradeLifecycleState {
        // Resolved once so all three reads see the same account, even if the active account
        // changes partway through.
        let resolvedUserId: String
        do {
            resolvedUserId = try await stateService.getAccountIdOrActiveId(userId: userId)
        } catch {
            errorReporter.log(error: error)
            return .notPremium
        }

        // Personal Premium wins over the pending flag. `completeUpgradeIfPending(userId:)` clears
        // the flag in a separate write after a sync reports Premium, so between the two — or if
        // that write fails — the flag is stale.
        if await stateService.doesAccountHavePremiumPersonally(userId: resolvedUserId) { return .premium }

        // The pending flag wins over organization-granted Premium. Only a personal checkout sets
        // the flag, so an organization grant arriving while that purchase is in flight isn't the
        // purchase landing.
        do {
            if try await billingStateService.getPremiumUpgradePending(userId: resolvedUserId) { return .pending }
        } catch {
            errorReporter.log(error: error)
        }

        // Personal Premium was ruled out above, so any Premium here is organization-granted.
        return await stateService.doesAccountHavePremiumBeyondTrial(userId: resolvedUserId) ? .premium : .notPremium
    }

    func refreshSubscriptionStatus(subscription: PremiumSubscription?) async {
        guard await isEligibleForPremiumUpgradePath() else {
            do {
                try await billingStateService.setSubscriptionAttentionCardVisible(false)
            } catch {
                errorReporter.log(error: error)
            }
            return
        }
        do {
            let sub: PremiumSubscription = if let subscription {
                subscription
            } else {
                try await getSubscription()
            }
            try await billingStateService.setSubscriptionAttentionCardVisible(sub.status.isPaymentProblemState)
            try await billingStateService.setHasPersonalSubscription(true)
        } catch GetSubscriptionRequestError.noSubscription {
            // No personal subscription — free user or subscription fully gone.
            do {
                try await billingStateService.setSubscriptionAttentionCardVisible(false)
                try await billingStateService.setHasPersonalSubscription(false)
            } catch {
                errorReporter.log(error: error)
            }
        } catch {
            errorReporter.log(error: error)
        }
    }

    func retryPendingUpgrade() async {
        guard await isEligibleForPremiumUpgradePath() else { return }

        let userId: String
        do {
            userId = try await stateService.getActiveAccountId()
        } catch {
            errorReporter.log(error: error)
            premiumCheckoutStatusSubject.send(.pending)
            return
        }

        await syncAndReport(userId: userId)
    }

    func setPlanBadgeDismissed() async {
        do {
            try await billingStateService.setPlanBadgeDismissed(true)
        } catch {
            errorReporter.log(error: error)
        }
    }

    func setPremiumUpgradeBannerDismissed() async throws {
        try await billingStateService.setPremiumUpgradeBannerDismissed(true)
    }

    func setUpgradedToPremiumActionCardDismissed() async {
        do {
            try await billingStateService.setUpgradedToPremiumActionCardVisible(false)
        } catch {
            errorReporter.log(error: error)
        }
    }

    func shouldShowSubscriptionAttentionCard() async -> Bool {
        do {
            return try await billingStateService.getSubscriptionAttentionCardVisible()
        } catch {
            errorReporter.log(error: error)
            return false
        }
    }

    func shouldShowUpgradedToPremiumActionCard() async -> Bool {
        do {
            return try await billingStateService.getUpgradedToPremiumActionCardVisible()
        } catch {
            errorReporter.log(error: error)
            return false
        }
    }

    // MARK: Private Methods

    /// Reports whether the Premium upgrade path is available, which requires the environment not
    /// to be self-hosted.
    ///
    /// - Returns: Whether the Premium upgrade path is available.
    ///
    private func isEligibleForPremiumUpgradePath() async -> Bool {
        await !isSelfHosted()
    }

    /// Publishes `.syncing`, force-syncs, and publishes whether the sync landed `userId`'s
    /// purchased Premium: `.confirmed` if the sync succeeded and the account has personal
    /// Premium, and `.pending` if the sync threw or the account has no personal Premium.
    ///
    /// The outcome is decided from the sync result and personal Premium alone, not the pending
    /// flag, so a failed pending write can't leave the waiting overlay without a result, and
    /// organization-granted Premium can't pass for the purchase landing.
    ///
    /// - Parameters:
    ///   - userId: The account whose purchased Premium to check for after the sync.
    ///
    private func syncAndReport(userId: String) async {
        premiumCheckoutStatusSubject.send(.syncing)
        do {
            try await syncService.fetchSync(forceSync: true)
        } catch {
            errorReporter.log(error: error)
            premiumCheckoutStatusSubject.send(.pending)
            return
        }
        let hasPremium = await stateService.doesAccountHavePremiumPersonally(userId: userId)
        premiumCheckoutStatusSubject.send(hasPremium ? .confirmed : .pending)
    }
}

// MARK: - Reverse Premium Trial

extension DefaultBillingService {
    func isPremiumTrialEndAcknowledged() async -> Bool {
        do {
            return try await billingStateService.getPremiumTrialEndAcknowledged(userId: nil)
        } catch {
            errorReporter.log(error: error)
            return false
        }
    }

    func isPremiumTrialEndedNoticeVisible() async -> Bool {
        guard case let .ended(endDate) = await premiumTrialState() else {
            return false
        }
        if await isSelfHosted() {
            return false
        }
        if await isPremiumTrialEndAcknowledged() {
            return false
        }
        let lastDate = Calendar.current.date(
            byAdding: .day,
            value: Constants.premiumTrialEndedNoticeDays,
            to: endDate,
        ) ?? endDate
        return timeProvider.presentTime < lastDate
    }

    func premiumTrialLengthInDays() async -> Int {
        // The server sets the trial's end date from the account's creation date in UTC.
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(secondsFromGMT: 0) ?? calendar.timeZone
        guard case let .active(_, endDate) = await premiumTrialState(),
              let creationDate = try? await stateService.getActiveAccount().profile.creationDate,
              let days = calendar.dateComponents([.day], from: creationDate, to: endDate).day,
              days > 0
        else {
            return Constants.premiumTrialDefaultLengthInDays
        }
        return days
    }

    func premiumTrialState() async -> PremiumTrialState {
        guard await configService.getFeatureFlag(.reversePremiumTrial) else {
            return .noTrial
        }
        do {
            if await stateService.doesAccountHavePremiumBeyondTrial(userId: nil) {
                return .noTrial
            }
            return try await billingStateService.getPremiumTrialState(userId: nil)
        } catch {
            errorReporter.log(error: error)
            return .noTrial
        }
    }

    func setPremiumTrialEndAcknowledged() async {
        do {
            try await billingStateService.setPremiumTrialEndAcknowledged(true, userId: nil)
        } catch {
            errorReporter.log(error: error)
        }
    }

    func setPremiumTrialLastDayAlertShown() async {
        do {
            try await billingStateService.setPremiumTrialLastDayAlertShown(true, userId: nil)
        } catch {
            errorReporter.log(error: error)
        }
    }

    func setPremiumTrialWelcomeShown() async {
        do {
            try await billingStateService.setPremiumTrialWelcomeShown(true, userId: nil)
        } catch {
            errorReporter.log(error: error)
        }
    }

    func shouldShowPremiumTrialLastDayAlert() async -> Bool {
        guard case .active(daysLeft: 1, _) = await premiumTrialState() else {
            return false
        }
        if await isSelfHosted() {
            return false
        }
        do {
            return try await !billingStateService.getPremiumTrialLastDayAlertShown(userId: nil)
        } catch {
            errorReporter.log(error: error)
            return false
        }
    }

    func shouldShowPremiumTrialWelcome() async -> Bool {
        guard case let .active(daysLeft, _) = await premiumTrialState(),
              daysLeft > Constants.premiumTrialEndingSoonDaysLeft
        else {
            return false
        }
        do {
            return try await !billingStateService.getPremiumTrialWelcomeShown(userId: nil)
        } catch {
            errorReporter.log(error: error)
            return false
        }
    }
}

// MARK: - Premium Trial

private extension DefaultBillingService {
    /// Clears a user's reverse Premium trial when a new server config has the trial's feature
    /// flag off.
    ///
    func clearPremiumTrialWhenDisabled() {
        let billingStateService = billingStateService
        let configService = configService
        Task {
            for await config in await configService.configPublisher() {
                guard let config, !config.isPreAuth, let userId = config.userId else { continue }
                if await configService.getFeatureFlag(.reversePremiumTrial) {
                    continue
                }
                await billingStateService.clearPremiumTrialEndDate(userId: userId)
            }
        }
    }
}
