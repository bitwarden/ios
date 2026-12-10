import BitwardenKit
import Foundation

// MARK: - BillingStateService

/// A service that provides state management functionality around billing.
///
protocol BillingStateService { // sourcery: AutoMockable
    // MARK: Plan Badge

    /// Gets whether the Plan badge has been dismissed.
    ///
    /// - Parameters:
    ///   - userId: The user ID associated with the Plan badge dismissed value.
    ///     Defaults to the active account if `nil`.
    /// - Returns: Whether the Plan badge has been dismissed.
    ///
    func getPlanBadgeDismissed(userId: String?) async throws -> Bool

    /// Sets whether the Plan badge has been dismissed.
    ///
    /// - Parameters:
    ///   - dismissed: Whether the Plan badge has been dismissed.
    ///   - userId: The user ID associated with the Plan badge dismissed value.
    ///     Defaults to the active account if `nil`.
    ///
    func setPlanBadgeDismissed(_ dismissed: Bool, userId: String?) async throws

    // MARK: Premium Trial

    /// Clears the end date of the account's reverse Premium trial.
    ///
    /// - Parameter userId: The user ID of the account.
    ///
    func clearPremiumTrialEndDate(userId: String) async

    /// Returns the state of the account's reverse Premium trial.
    ///
    /// - Parameters:
    ///   - userId: The user ID of the account to check. Defaults to the active account if `nil`.
    /// - Returns: The state of the account's reverse Premium trial.
    ///
    func getPremiumTrialState(userId: String?) async throws -> PremiumTrialState

    /// Gets whether the user has acknowledged the end of their reverse Premium trial.
    ///
    /// - Parameters:
    ///   - userId: The user ID associated with the acknowledged value. Defaults to the active
    ///     account if `nil`.
    /// - Returns: Whether the user has acknowledged the end of their reverse Premium trial.
    ///
    func getPremiumTrialEndAcknowledged(userId: String?) async throws -> Bool

    /// Gets whether the reverse Premium trial last day alert has been shown.
    ///
    /// - Parameters:
    ///   - userId: The user ID associated with the last day alert shown value. Defaults to the active
    ///     account if `nil`.
    /// - Returns: Whether the reverse Premium trial last day alert has been shown.
    ///
    func getPremiumTrialLastDayAlertShown(userId: String?) async throws -> Bool

    /// Gets whether the reverse Premium trial welcome has been shown.
    ///
    /// - Parameters:
    ///   - userId: The user ID associated with the welcome shown value. Defaults to the active
    ///     account if `nil`.
    /// - Returns: Whether the reverse Premium trial welcome has been shown.
    ///
    func getPremiumTrialWelcomeShown(userId: String?) async throws -> Bool

    /// Sets whether the user has acknowledged the end of their reverse Premium trial.
    ///
    /// - Parameters:
    ///   - acknowledged: Whether the user has acknowledged the end of their reverse Premium trial.
    ///   - userId: The user ID associated with the acknowledged value. Defaults to the active
    ///     account if `nil`.
    ///
    func setPremiumTrialEndAcknowledged(_ acknowledged: Bool, userId: String?) async throws

    /// Sets whether the reverse Premium trial last day alert has been shown.
    ///
    /// - Parameters:
    ///   - shown: Whether the reverse Premium trial last day alert has been shown.
    ///   - userId: The user ID associated with the last day alert shown value. Defaults to the active
    ///     account if `nil`.
    ///
    func setPremiumTrialLastDayAlertShown(_ shown: Bool, userId: String?) async throws

    /// Sets whether the reverse Premium trial welcome has been shown.
    ///
    /// - Parameters:
    ///   - shown: Whether the reverse Premium trial welcome has been shown.
    ///   - userId: The user ID associated with the welcome shown value. Defaults to the active
    ///     account if `nil`.
    ///
    func setPremiumTrialWelcomeShown(_ shown: Bool, userId: String?) async throws

    // MARK: Premium Upgrade Banner

    /// Gets whether the Premium upgrade banner has been dismissed.
    ///
    /// - Parameters:
    ///   - userId: The user ID associated with the Premium upgrade banner dismissed value.
    ///     Defaults to the active account if `nil`.
    /// - Returns: Whether the Premium upgrade banner has been dismissed.
    ///
    func getPremiumUpgradeBannerDismissed(userId: String?) async throws -> Bool

    /// Sets whether the Premium upgrade banner has been dismissed.
    ///
    /// - Parameters:
    ///   - dismissed: Whether the Premium upgrade banner has been dismissed.
    ///   - userId: The user ID associated with the Premium upgrade banner dismissed value.
    ///     Defaults to the active account if `nil`.
    ///
    func setPremiumUpgradeBannerDismissed(_ dismissed: Bool, userId: String?) async throws

    // MARK: Premium Upgrade Eligibility

    /// Returns whether the user meets the eligibility criteria for the Premium upgrade.
    ///
    /// - Returns: `true` if the user is eligible for the Premium upgrade.
    ///
    func isPremiumUpgradeEligible() async -> Bool

    // MARK: Premium Upgrade Pending

    /// Returns whether a Premium upgrade is pending.
    ///
    /// - Parameters:
    ///   - userId: The user ID of the account to check. Defaults to the active account if `nil`.
    /// - Returns: `true` if a Premium upgrade is pending.
    ///
    func getPremiumUpgradePending(userId: String?) async throws -> Bool

    /// Sets whether a Premium upgrade is pending.
    ///
    /// - Parameters:
    ///   - pending: Whether a Premium upgrade is pending.
    ///   - userId: The user ID of the account to update. Defaults to the active account if `nil`.
    ///
    func setPremiumUpgradePending(_ pending: Bool, userId: String?) async throws

    // MARK: Previous Personal Premium

    /// Returns the personal Premium value last recorded for the account.
    ///
    /// - Parameters:
    ///   - userId: The user ID of the account to check. Defaults to the active account if `nil`.
    /// - Returns: The personal Premium value last recorded, or `nil` if no value has been recorded
    ///   for the account.
    ///
    func getPreviousPersonalPremium(userId: String?) async throws -> Bool?

    /// Sets the personal Premium value last recorded for the account.
    ///
    /// - Parameters:
    ///   - previousPersonalPremium: The personal Premium value to record, or `nil` to clear the
    ///     recorded value.
    ///   - userId: The user ID of the account to update. Defaults to the active account if `nil`.
    ///
    func setPreviousPersonalPremium(_ previousPersonalPremium: Bool?, userId: String?) async throws

    // MARK: Subscription

    /// Returns whether the account has a Stripe subscription for personal Premium, as last reported
    /// by the server.
    ///
    /// - Parameters:
    ///   - userId: The user ID of the account to check. Defaults to the active account if `nil`.
    /// - Returns: Whether the account has a Stripe subscription, or `nil` if the server hasn't yet
    ///   answered.
    ///
    func getHasPersonalSubscription(userId: String?) async throws -> Bool?

    /// Sets whether the account has a Stripe subscription for personal Premium.
    ///
    /// - Parameters:
    ///   - hasPersonalSubscription: Whether the account has a Stripe subscription.
    ///   - userId: The user ID of the account to update. Defaults to the active account if `nil`.
    ///
    func setHasPersonalSubscription(_ hasPersonalSubscription: Bool, userId: String?) async throws

    // MARK: Subscription Attention Card

    /// Returns whether the "subscription needs attention" action card should be shown for the
    /// active account.
    ///
    /// - Returns: `true` if the card should be shown.
    ///
    func getSubscriptionAttentionCardVisible() async throws -> Bool

    /// Persists whether the "subscription needs attention" action card should be shown for the
    /// active account.
    ///
    /// - Parameters:
    ///   - visible: Whether the card should be shown.
    ///
    func setSubscriptionAttentionCardVisible(_ visible: Bool) async throws

    // MARK: Upgraded to Premium Card

    /// Returns whether the "Upgraded to Premium" action card should be shown.
    ///
    /// - Parameters:
    ///   - userId: The user ID of the account to check. Defaults to the active account if `nil`.
    /// - Returns: `true` if the card should be shown.
    ///
    func getUpgradedToPremiumActionCardVisible(userId: String?) async throws -> Bool

    /// Sets whether the "Upgraded to Premium" action card should be shown.
    ///
    /// - Parameters:
    ///   - visible: Whether the action card should be shown.
    ///   - userId: The user ID of the account to update. Defaults to the active account if `nil`.
    ///
    func setUpgradedToPremiumActionCardVisible(_ visible: Bool, userId: String?) async throws
}

// MARK: - BillingStateService Convenience Methods

extension BillingStateService {
    // MARK: Plan Badge

    /// Gets whether the Plan badge has been dismissed for the active account.
    ///
    /// - Returns: Whether the Plan badge has been dismissed.
    ///
    func getPlanBadgeDismissed() async throws -> Bool {
        try await getPlanBadgeDismissed(userId: nil)
    }

    /// Sets whether the Plan badge has been dismissed for the active account.
    ///
    /// - Parameters:
    ///   - dismissed: Whether the Plan badge has been dismissed.
    ///
    func setPlanBadgeDismissed(_ dismissed: Bool) async throws {
        try await setPlanBadgeDismissed(dismissed, userId: nil)
    }

    // MARK: Premium Upgrade Banner

    /// Gets whether the Premium upgrade banner has been dismissed for the active account.
    ///
    /// - Returns: Whether the Premium upgrade banner has been dismissed.
    ///
    func getPremiumUpgradeBannerDismissed() async throws -> Bool {
        try await getPremiumUpgradeBannerDismissed(userId: nil)
    }

    /// Sets whether the Premium upgrade banner has been dismissed for the active account.
    ///
    /// - Parameters:
    ///   - dismissed: Whether the Premium upgrade banner has been dismissed.
    ///
    func setPremiumUpgradeBannerDismissed(_ dismissed: Bool) async throws {
        try await setPremiumUpgradeBannerDismissed(dismissed, userId: nil)
    }

    // MARK: Premium Upgrade Pending

    /// Returns whether a Premium upgrade is pending for the active account.
    ///
    /// - Returns: `true` if a Premium upgrade is pending.
    ///
    func getPremiumUpgradePending() async throws -> Bool {
        try await getPremiumUpgradePending(userId: nil)
    }

    /// Sets whether a Premium upgrade is pending for the active account.
    ///
    /// - Parameters:
    ///   - pending: Whether a Premium upgrade is pending.
    ///
    func setPremiumUpgradePending(_ pending: Bool) async throws {
        try await setPremiumUpgradePending(pending, userId: nil)
    }

    // MARK: Subscription

    /// Returns whether the active account has a Stripe subscription for personal Premium, as last
    /// reported by the server.
    ///
    /// - Returns: Whether the account has a Stripe subscription, or `nil` if the server hasn't yet
    ///   answered.
    ///
    func getHasPersonalSubscription() async throws -> Bool? {
        try await getHasPersonalSubscription(userId: nil)
    }

    /// Sets whether the active account has a Stripe subscription for personal Premium.
    ///
    /// - Parameters:
    ///   - hasPersonalSubscription: Whether the account has a Stripe subscription.
    ///
    func setHasPersonalSubscription(_ hasPersonalSubscription: Bool) async throws {
        try await setHasPersonalSubscription(hasPersonalSubscription, userId: nil)
    }

    // MARK: Upgraded to Premium Card

    /// Returns whether the "Upgraded to Premium" action card should be shown for the active account.
    ///
    /// - Returns: `true` if the card should be shown.
    ///
    func getUpgradedToPremiumActionCardVisible() async throws -> Bool {
        try await getUpgradedToPremiumActionCardVisible(userId: nil)
    }

    /// Sets whether the "Upgraded to Premium" action card should be shown for the active account.
    ///
    /// - Parameters:
    ///   - visible: Whether the action card should be shown.
    ///
    func setUpgradedToPremiumActionCardVisible(_ visible: Bool) async throws {
        try await setUpgradedToPremiumActionCardVisible(visible, userId: nil)
    }
}
