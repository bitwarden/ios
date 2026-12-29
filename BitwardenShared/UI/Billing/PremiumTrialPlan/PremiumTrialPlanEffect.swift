// MARK: - PremiumTrialPlanEffect

/// Effects handled by the `PremiumTrialPlanProcessor`.
///
enum PremiumTrialPlanEffect: Equatable {
    /// The view appeared on screen.
    case appeared

    /// The button to stay on the Free plan was tapped.
    case continueWithFreePlanTapped

    /// The keep Premium button was tapped.
    case keepPremiumTapped
}
