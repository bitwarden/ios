import BitwardenResources
import Foundation

/// An object that defines the current state of a `SettingsView`.
///
struct SettingsState: Equatable {
    // MARK: Properties

    /// The state of the badges in the settings tab.
    var badgeState: SettingsBadgeState?

    /// Whether the active account has a Premium subscription.
    var hasPremium = false

    /// Whether the autofill off action card feature flag is enabled, which removes the autofill
    /// setup progress from the badges.
    var isAutofillOffActionCardEnabled = false

    /// Whether Premium can be purchased in the app.
    var isInAppUpgradeAvailable = false

    /// Whether the user is being told that their reverse Premium trial has ended.
    var isPremiumTrialEnded = false

    /// The number of days left in the user's reverse Premium trial, or `nil` if no trial is running.
    var premiumTrialDaysLeft: Int?

    /// The presentation mode based on where the settings view is displayed from. This determines
    /// if the UI should show specific elements.
    var presentationMode = SettingsPresentationMode.tab

    /// Whether the "Upgraded to Premium" action card should be shown.
    var shouldShowUpgradedToPremiumActionCard: Bool = false

    /// Whether the badge on the Premium plan row should be shown.
    var showPlanBadge = false

    /// Whether the Premium plan row should be shown.
    var showPlanRow = false

    /// The URL to open externally (e.g. learn more about Premium).
    var url: URL?

    // MARK: Computed Properties

    /// The badge value for the account security row.
    var accountSecurityBadgeValue: String? {
        let isComplete = badgeState?.vaultUnlockSetupProgress?.isComplete ?? true
        return isComplete ? nil : "1"
    }

    /// The badge value for the autofill row.
    var autofillBadgeValue: String? {
        guard !isAutofillOffActionCardEnabled else { return nil }
        let isComplete = badgeState?.autofillSetupProgress?.isComplete ?? true
        return isComplete ? nil : "1"
    }

    /// The badge value for the plan row.
    var planBadgeValue: String? {
        showPlanBadge ? "1" : nil
    }

    /// The subtitle of the plan row.
    var planRowSubtitle: String? {
        guard let premiumTrialDaysLeft else {
            return isPremiumTrialEnded ? Localizations.trialEndedFreePlan : nil
        }
        return isInAppUpgradeAvailable
            ? Localizations.premiumTrialXDaysLeft(premiumTrialDaysLeft)
            : Localizations.xDaysLeft(premiumTrialDaysLeft)
    }

    /// The title of the plan row.
    var planRowTitle: String {
        let isPremiumTrialRow = premiumTrialDaysLeft != nil || isPremiumTrialEnded
        return isPremiumTrialRow && !isInAppUpgradeAvailable ? Localizations.premiumTrial : Localizations.plan
    }

    /// The badge value for the vault row.
    var vaultBadgeValue: String? {
        // Since the action card displays on the vault when the progress is incomplete, only show a
        // badge value if the user wants to set it up later.
        badgeState?.importLoginsSetupProgress == .setUpLater ? "1" : nil
    }
}
