// MARK: - PremiumTrialPlanEffect

/// Effects handled by the `PremiumTrialPlanProcessor`.
///
enum PremiumTrialPlanEffect: Equatable {
    /// The view appeared on screen.
    case appeared

    /// The keep Premium button was tapped.
    case keepPremiumTapped
}
