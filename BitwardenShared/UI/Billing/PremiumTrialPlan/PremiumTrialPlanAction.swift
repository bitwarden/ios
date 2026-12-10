// MARK: - PremiumTrialPlanAction

/// Actions handled by the `PremiumTrialPlanProcessor`.
///
enum PremiumTrialPlanAction: Equatable {
    /// The keep Premium button was tapped.
    case keepPremiumTapped

    /// The see what's included button was tapped.
    case seeWhatsIncludedTapped

    /// The upgrade to Premium button was tapped.
    case upgradeToPremiumTapped
}
