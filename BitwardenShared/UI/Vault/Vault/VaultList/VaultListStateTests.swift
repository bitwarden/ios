import BitwardenResources
import Testing

@testable import BitwardenShared
@testable import BitwardenSharedMocks

struct VaultListStateTests {
    // MARK: Static Properties

    /// All action cards, in priority order from highest to lowest.
    static let actionCardsByPriority: [VaultListActionCard] = [
        .organizationBanner(.fixture()),
        .upgradedToPremium,
        .upgradeNeeded,
        .subscriptionNeedsAttention,
        .introducingArchive,
        .importItems,
    ]

    /// Every combination of action cards that could be eligible at the same time, from none to all
    /// of them, used for exhaustive priority testing.
    static let allCardCombinations: [[VaultListActionCard]] = actionCardsByPriority
        .reduce([[]]) { combinations, card in combinations + combinations.map { $0 + [card] } }

    // MARK: Properties

    let subject: VaultListState

    // MARK: Initialization

    init() {
        subject = VaultListState()
    }

    // MARK: Tests

    /// `activeActionCard` returns the highest-priority active card across all flag combinations,
    /// or `nil` when no flags are set. Tests use an empty vault; cards ineligible in an empty vault
    /// (`introducingArchive`) are excluded from the expected result.
    @Test(arguments: allCardCombinations)
    func activeActionCard(activeCards: [VaultListActionCard]) {
        var state = VaultListState()
        state.loadingState = .data([])
        for card in activeCards {
            switch card {
            case .autofill:
                state.shouldShowAutofillActionCard = true
            case .importItems:
                state.importLoginsSetupProgress = .incomplete
            case .importItemsPremiumTrial:
                state.importLoginsSetupProgress = .incomplete
                state.isPremiumTrialActive = true
            case .introducingArchive:
                state.shouldShowArchiveOnboardingActionCard = true
            case let .organizationBanner(data):
                state.organizationUserNotificationBannerData = data
            case .subscriptionNeedsAttention:
                state.shouldShowSubscriptionAttentionCard = true
            case .upgradeNeeded:
                state.shouldShowPremiumUpgradeActionCard = true
            case .upgradedToPremium:
                state.shouldShowUpgradedToPremiumActionCard = true
            }
        }
        let expected = Self.actionCardsByPriority.first { card in
            // Get first passed in card, sorted by priority, that is not `.introducingArchive`.
            activeCards.contains(card) && card != .introducingArchive
        }
        #expect(state.activeActionCard == expected)
    }

    /// `activeActionCard` returns `nil` for the archive onboarding card when the vault is empty,
    /// since the card is only relevant when the user has items to archive.
    @Test
    func activeActionCard_introducingArchive_hiddenInEmptyVault() {
        var state = VaultListState()
        state.shouldShowArchiveOnboardingActionCard = true
        state.loadingState = .data([])
        #expect(state.activeActionCard == nil)
    }

    /// `activeActionCard` returns the archive onboarding card when the vault is populated, since
    /// the user has items to archive.
    @Test
    func activeActionCard_introducingArchive_shownInPopulatedVault() {
        var state = VaultListState()
        state.shouldShowArchiveOnboardingActionCard = true
        state.loadingState = .data([VaultListSection(id: "1", items: [VaultListItem.fixture()], name: "")])
        #expect(state.activeActionCard == .introducingArchive)
    }

    /// `activeActionCard` returns `nil` for the import logins card when the vault is populated,
    /// preserving the original behavior where the card only appeared on an empty vault.
    @Test
    func activeActionCard_importItems_hiddenInPopulatedVault() {
        var state = VaultListState()
        state.importLoginsSetupProgress = .incomplete
        state.loadingState = .data([VaultListSection(id: "1", items: [VaultListItem.fixture()], name: "")])
        #expect(state.activeActionCard == nil)
    }

    /// `activeActionCard` returns the reverse Premium trial's import logins card in place of the
    /// import logins card while a trial is running, whether or not the autofill off action card
    /// is enabled.
    @Test(arguments: [true, false])
    func activeActionCard_importItemsPremiumTrial(isAutofillOffActionCardEnabled: Bool) {
        var state = VaultListState()
        state.importLoginsSetupProgress = .incomplete
        state.isAutofillOffActionCardEnabled = isAutofillOffActionCardEnabled
        state.loadingState = .data([])
        #expect(state.activeActionCard == .importItems)

        state.isPremiumTrialActive = true
        #expect(state.activeActionCard == .importItemsPremiumTrial)
    }

    /// `activeActionCard` doesn't return the autofill card when the autofill off action card
    /// feature flag is disabled.
    @Test
    func activeActionCard_autofill_hiddenWhenFlagDisabled() {
        var state = VaultListState()
        state.shouldShowAutofillActionCard = true
        #expect(state.activeActionCard == nil)
    }

    /// `activeActionCard` returns the import logins card ahead of the autofill card in an empty
    /// vault, and the organization banner ahead of both.
    @Test
    func activeActionCard_autofill_belowImportItemsAndOrganizationBanner() {
        var state = VaultListState()
        state.isAutofillOffActionCardEnabled = true
        state.shouldShowAutofillActionCard = true
        state.importLoginsSetupProgress = .incomplete
        state.loadingState = .data([])
        #expect(state.activeActionCard == .importItems)

        state.organizationUserNotificationBannerData = .fixture()
        #expect(state.activeActionCard == .organizationBanner(.fixture()))
    }

    /// `activeActionCard` returns the autofill card ahead of the Premium, subscription, and archive
    /// cards when the autofill off action card is enabled.
    @Test
    func activeActionCard_autofill_abovePremiumSubscriptionAndArchive() {
        var state = VaultListState()
        state.isAutofillOffActionCardEnabled = true
        state.shouldShowAutofillActionCard = true
        state.shouldShowArchiveOnboardingActionCard = true
        state.shouldShowPremiumUpgradeActionCard = true
        state.shouldShowSubscriptionAttentionCard = true
        state.shouldShowUpgradedToPremiumActionCard = true
        state.loadingState = .data([VaultListSection(id: "1", items: [VaultListItem.fixture()], name: "")])
        #expect(state.activeActionCard == .autofill)
    }

    /// `navigationTitle` returns "My Vault" when no organizations are present, and "Vaults"
    /// when the user belongs to at least one organization.
    @Test
    func navigationTitle() {
        #expect(subject.navigationTitle == Localizations.myVault)

        var state = subject
        state.organizations = [
            Organization.fixture(id: "1", name: "Org 1"),
        ]
        #expect(state.navigationTitle == Localizations.vaults)
    }

    /// `userInitials` returns the active account's initials from the profile switcher state.
    @Test
    func userInitials() {
        #expect(subject.userInitials == "..")
    }

    /// `premiumTrialRowTitle` and `premiumTrialRowSubtitle` are `nil` when there's no trial to show.
    @Test
    func premiumTrialRow_notShown() {
        let subject = VaultListState()

        #expect(subject.premiumTrialRowTitle == nil)
        #expect(subject.premiumTrialRowSubtitle == nil)
    }

    /// `premiumTrialRowTitle` says the trial ends soon at five days left or fewer.
    @Test(arguments: [
        (30, "Premium trial"),
        (6, "Premium trial"),
        (5, "Premium trial ends soon"),
        (1, "Premium trial ends soon"),
    ])
    func premiumTrialRowTitle_daysLeft(daysLeft: Int, title: String) {
        var subject = VaultListState()
        subject.premiumTrialDaysLeft = daysLeft

        #expect(subject.premiumTrialRowTitle == title)
    }

    /// `premiumTrialRowSubtitle` shows the days left in the trial.
    @Test
    func premiumTrialRowSubtitle_daysLeft() {
        var subject = VaultListState()
        subject.premiumTrialDaysLeft = 5
        #expect(subject.premiumTrialRowSubtitle == "5 days left")

        subject.premiumTrialDaysLeft = 1
        #expect(subject.premiumTrialRowSubtitle == "1 day left")
    }

    /// `premiumTrialRowTitle` says the trial has ended, without a subtitle, once it has.
    @Test
    func premiumTrialRow_ended() {
        var subject = VaultListState()
        subject.isPremiumTrialEndedRowVisible = true

        #expect(subject.premiumTrialRowTitle == "Premium trial has ended")
        #expect(subject.premiumTrialRowSubtitle == nil)
    }
}
