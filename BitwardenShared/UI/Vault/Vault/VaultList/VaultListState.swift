import BitwardenKit
import BitwardenResources
import Foundation

// MARK: - VaultListState

/// An object that defines the current state of a `VaultListView`.
///
struct VaultListState: Equatable {
    // MARK: Properties

    /// Whether the vault filter can be shown.
    var canShowVaultFilter = true

    /// The IDs of the vault list sections that are currently collapsed. Sections whose ID is not in
    /// this set are expanded.
    var collapsedSectionIds: Set<String> = []

    /// The state for the flight recorder toast banner displayed in the item list.
    var flightRecorderToastBanner = FlightRecorderToastBannerState()

    /// Whether the user has Premium subscription.
    var hasPremium: Bool = false

    /// The base url used to fetch icons.
    var iconBaseURL: URL?

    /// The user's import logins setup progress.
    var importLoginsSetupProgress: AccountSetupProgress?

    /// Whether the autofill off action card feature flag is enabled, which also changes the
    /// priority order of the action cards.
    var isAutofillOffActionCardEnabled: Bool = false

    /// Whether the user is eligible for an app review prompt.
    var isEligibleForAppReview: Bool = false

    /// Whether the policy is enforced to disable personal vault ownership.
    var isPersonalOwnershipDisabled: Bool = false

    /// Whether the user's reverse Premium trial is running.
    var isPremiumTrialActive: Bool = false

    /// Whether the Premium trial row shows that the user's reverse Premium trial has ended.
    var isPremiumTrialEndedRowVisible = false

    /// Whether the `vfo1-foundation` feature flag is enabled.
    var isVfo1FoundationFeatureFlagEnabled = false

    /// List of available item type for creation.
    var itemTypesUserCanCreate: [CipherType] = []

    /// The loading state of the My Vault screen.
    var loadingState: LoadingState<[VaultListSection]> = .loading(nil)

    /// The list of organizations the user is a member of.
    var organizations = [Organization]()

    /// The data for the organization user notification banner, or `nil` if the banner should not be shown.
    var organizationUserNotificationBannerData: OrganizationUserNotificationBannerData?

    /// The number of days left in the user's reverse Premium trial, or `nil` if the Premium trial
    /// row isn't shown.
    var premiumTrialDaysLeft: Int?

    /// The user's current account profile state and alternative accounts.
    var profileSwitcherState: ProfileSwitcherState = .empty()

    /// An array of results matching the `searchText`.
    var searchResults = [VaultListItem]()

    /// The text that the user is currently searching for.
    var searchText = ""

    /// The search vault filter used to display a single or all vaults for the user.
    var searchVaultFilterType: VaultFilterType = .allVaults

    /// Whether the Archive Onboarding action card should be shown.
    var shouldShowArchiveOnboardingActionCard: Bool = false

    /// Whether the autofill action card should be shown, because autofill is off and the user
    /// hasn't dismissed or opted out of the card.
    var shouldShowAutofillActionCard: Bool = false

    /// Whether the Premium Upgrade action card should be shown.
    var shouldShowPremiumUpgradeActionCard: Bool = false

    /// Whether the "subscription needs attention" action card should be shown.
    var shouldShowSubscriptionAttentionCard: Bool = false

    /// Whether the Upgraded to Premium action card should be shown.
    var shouldShowUpgradedToPremiumActionCard: Bool = false

    /// Whether to show the special web icons.
    var showWebIcons = true

    /// A toast message to show in the view.
    var toast: Toast?

    /// The url to open in the device's web browser.
    var url: URL?

    /// The vault filter used to display a single or all vaults for the user.
    var vaultFilterType: VaultFilterType = .allVaults

    // MARK: Computed Properties

    /// The import saved logins card to show: the reverse Premium trial's card while a trial is
    /// running.
    private var importItemsActionCard: VaultListActionCard {
        isPremiumTrialActive ? .importItemsPremiumTrial : .importItems
    }

    /// The active action card to show, determined by priority from highest to lowest. Only one
    /// card is shown at a time. Some cards are additionally gated on vault state: import logins
    /// requires an empty vault, and archive onboarding requires a populated vault. When the autofill
    /// off action card is enabled, the import logins and autofill cards outrank the Premium,
    /// subscription, and archive cards.
    var activeActionCard: VaultListActionCard? {
        if let organizationUserNotificationBannerData {
            return .organizationBanner(organizationUserNotificationBannerData)
        }

        if isAutofillOffActionCardEnabled {
            if shouldShowImportLoginsActionCard, isVaultEmpty {
                return importItemsActionCard
            } else if shouldShowAutofillActionCard {
                return .autofill
            }
        }

        return if shouldShowUpgradedToPremiumActionCard {
            .upgradedToPremium
        } else if shouldShowPremiumUpgradeActionCard {
            .upgradeNeeded
        } else if shouldShowSubscriptionAttentionCard {
            .subscriptionNeedsAttention
        } else if shouldShowArchiveOnboardingActionCard, !isVaultEmpty {
            .introducingArchive
        } else if shouldShowImportLoginsActionCard, isVaultEmpty {
            importItemsActionCard
        } else {
            nil
        }
    }

    /// Whether the vault is in an empty data state (loaded successfully with no sections).
    var isVaultEmpty: Bool {
        guard case let .data(sections) = loadingState else { return false }
        return sections.isEmpty
    }

    /// The subtitle of the Premium trial row.
    var premiumTrialRowSubtitle: String? {
        premiumTrialDaysLeft.map { Localizations.xDaysLeft($0) }
    }

    /// The title of the Premium trial row, or `nil` if the row isn't shown.
    var premiumTrialRowTitle: String? {
        if let premiumTrialDaysLeft {
            return premiumTrialDaysLeft <= Constants.premiumTrialEndingSoonDaysLeft
                ? Localizations.premiumTrialEndsSoon
                : Localizations.premiumTrial
        }
        return isPremiumTrialEndedRowVisible ? Localizations.premiumTrialHasEnded : nil
    }

    /// The navigation title for the view.
    var navigationTitle: String {
        if organizations.isEmpty || !canShowVaultFilter {
            Localizations.myVault
        } else {
            Localizations.vaults
        }
    }

    /// The state for showing the vault filter in search.
    var searchVaultFilterState: SearchVaultFilterRowState {
        SearchVaultFilterRowState(
            canShowVaultFilter: canShowVaultFilter,
            isPersonalOwnershipDisabled: isPersonalOwnershipDisabled,
            organizations: organizations,
            searchVaultFilterType: searchVaultFilterType,
        )
    }

    /// Whether the import logins action card should be shown.
    var shouldShowImportLoginsActionCard: Bool {
        importLoginsSetupProgress == .incomplete
    }

    /// The user's initials.
    var userInitials: String {
        profileSwitcherState.activeAccountInitials
    }

    /// The state for showing the vault filter.
    var vaultFilterState: SearchVaultFilterRowState {
        SearchVaultFilterRowState(
            canShowVaultFilter: canShowVaultFilter,
            isPersonalOwnershipDisabled: isPersonalOwnershipDisabled,
            organizations: organizations,
            searchVaultFilterType: vaultFilterType,
        )
    }
}

// MARK: - VaultListActionCard

/// The action card to show on the vault list. Only one is shown at a time; see
/// `VaultListState.activeActionCard` for the priority order.
enum VaultListActionCard: Equatable {
    /// The organization user notification banner, with the data to display.
    case organizationBanner(OrganizationUserNotificationBannerData)

    /// The post-upgrade confirmation card.
    case upgradedToPremium

    /// The upgrade-to-premium banner for free users.
    case upgradeNeeded

    /// The subscription needs attention card for past-due or update-payment users.
    case subscriptionNeedsAttention

    /// The archive onboarding card.
    case introducingArchive

    /// The import saved logins card.
    case importItems

    /// The import saved logins card shown in its place during a reverse Premium trial.
    case importItemsPremiumTrial

    /// The card prompting the user to turn on autofill.
    case autofill
}
