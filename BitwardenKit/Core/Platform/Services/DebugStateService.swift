import Foundation

// MARK: - DebugStateService

/// A service providing account state manipulation to support testing scenarios.
///
public protocol DebugStateService: AnyObject { // sourcery: AutoMockable
    /// Adds or replaces a Fill Assist rule for the active account's cached rules, for testing
    /// against custom pages without waiting for a real forms-map sync.
    ///
    /// - Parameters:
    ///   - domain: The bare hostname the rule applies to (e.g. `"example.com"`).
    ///   - usernameFieldId: The `id` attribute value of the username field (e.g. `"username"`).
    ///   - passwordFieldId: The `id` attribute value of the password field (e.g. `"password"`).
    ///
    func addFillAssistDebugRule(
        domain: String,
        usernameFieldId: String,
        passwordFieldId: String,
    ) async throws

    /// Clears the stored dismissal of the vault's autofill action card, so the card can be shown
    /// again before its 24 hours are up.
    func clearAutofillActionCardDismissal() async

    /// Clears the "Don't remind me again" opt-out of the vault's autofill action card, so the card
    /// can be shown again.
    func clearAutofillActionCardOptOut() async

    /// Clears the active account's cached Fill Assist rules and their integrity fingerprint,
    /// the same cleanup that runs automatically on logout.
    func clearFillAssistCache() async throws

    /// Clears `userDecryptionOptions.masterPasswordUnlock` on the active account's cached profile.
    func clearMasterPasswordUnlockForActiveAccount() async throws

    /// Marks account setup onboarding as pending for the active account on this device, so it's
    /// evaluated again the next time the user unlocks or logs in.
    func markAccountSetupOnboardingPendingForActiveAccount() async throws

    /// Sets the date the active account's reverse Premium trial ends, which is used in place of
    /// the date from the server until it's cleared.
    ///
    /// - Parameter date: The date the trial ends, or `nil` to go back to the date from the server.
    ///
    func setDebugPremiumTrialEndDateForActiveAccount(_ date: Date?) async throws
}
