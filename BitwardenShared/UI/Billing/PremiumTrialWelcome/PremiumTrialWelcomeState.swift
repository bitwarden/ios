import BitwardenKit

// MARK: - PremiumTrialWelcomeState

/// An object that defines the current state of a `PremiumTrialWelcomeView`.
///
struct PremiumTrialWelcomeState: Equatable {
    // MARK: Properties

    /// The length of the user's reverse Premium trial in days.
    var trialLengthInDays = Constants.premiumTrialDefaultLengthInDays
}
