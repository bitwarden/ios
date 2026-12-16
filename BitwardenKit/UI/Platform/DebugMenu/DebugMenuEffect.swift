// MARK: - DebugMenuEffect

/// Effects that can be processed by a `DebugMenuProcessor`.
///
enum DebugMenuEffect: Equatable {
    /// Clears the stored dismissal of the vault's autofill action card.
    case clearAutofillActionCardDismissal

    /// Clears the "Don't remind me again" opt-out of the vault's autofill action card.
    case clearAutofillActionCardOptOut

    /// Clears the active account's cached Fill Assist rules and their integrity fingerprint,
    /// the same cleanup that runs automatically on logout.
    case clearFillAssistCache

    /// Clears `userDecryptionOptions.masterPasswordUnlock` on the active account's
    /// cached profile to reproduce the pre-server-2025.11 state for PM-31723 testing.
    case clearMasterPasswordUnlock

    /// Clears the SSO server communication cookie value.
    case clearSsoCookies

    /// Marks account setup onboarding as pending for the active account on this device, so it's
    /// evaluated again the next time the user unlocks or logs in.
    case markAccountSetupOnboardingPending

    /// Triggers a refresh of feature flags, clearing local settings and re-fetching from the remote source.
    case refreshFeatureFlags

    /// Moves the active account's reverse Premium trial to the option, or back to the date from
    /// the server if the option is `nil`.
    case setPremiumTrial(DebugPremiumTrialOption?)

    /// Toggles a specific feature flag's state.
    ///
    /// - Parameters:
    ///   - String: The identifier for the feature flag.
    ///   - Bool: The state to which the feature flag should be set (enabled or disabled).
    case toggleFeatureFlag(String, Bool)

    /// The view appeared and is ready to load data.
    case viewAppeared
}
