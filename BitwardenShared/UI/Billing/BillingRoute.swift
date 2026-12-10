// MARK: - BillingRoute

/// A route to a screen in the billing flow.
///
enum BillingRoute: Equatable {
    /// A route to dismiss the view.
    case dismiss

    /// A route to the Premium plan screen.
    case premiumPlan(PremiumSubscription?)

    /// A route to the reverse Premium trial details screen.
    case premiumTrialPlan

    /// A route to the reverse Premium trial welcome screen as the sole content of the stack.
    ///
    /// - Parameter trialLengthInDays: The length of the trial in days.
    ///
    case premiumTrialWelcome(trialLengthInDays: Int)

    /// A route to the Premium upgrade screen.
    case premiumUpgrade

    /// A route to the Premium upgrade screen that starts the checkout as soon as it appears.
    case premiumUpgradeCheckout

    /// A route to the Premium upgrade complete screen.
    case premiumUpgradeComplete

    /// A route to the Premium upgrade complete screen as the sole content of the stack.
    case premiumUpgradeCompleteStandalone
}
