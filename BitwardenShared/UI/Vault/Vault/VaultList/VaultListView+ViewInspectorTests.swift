// swiftlint:disable:this file_name
// swiftlint:disable file_length
import BitwardenKit
import BitwardenKitMocks
import BitwardenResources
import BitwardenSdk
import SwiftUI
import ViewInspector
import ViewInspectorTestHelpers
import XCTest

@testable import BitwardenShared
@testable import BitwardenSharedMocks

// MARK: - VaultListViewTests

class VaultListViewTests: BitwardenTestCase { // swiftlint:disable:this type_body_length
    // MARK: Properties

    var processor: MockProcessor<VaultListState, VaultListAction, VaultListEffect>!
    var subject: VaultListView!
    var timeProvider: MockTimeProvider!

    // MARK: Setup & Teardown

    override func setUp() {
        super.setUp()

        let account = ProfileSwitcherItem.fixture(
            email: "anne.account@bitwarden.com",
            userInitials: "AA",
        )
        let state = VaultListState(
            itemTypesUserCanCreate: CipherType.canCreateCases,
            profileSwitcherState: ProfileSwitcherState(
                accounts: [account],
                activeAccountId: account.userId,
                allowLockAndLogout: true,
                isVisible: false,
            ),
        )
        processor = MockProcessor(state: state)
        timeProvider = MockTimeProvider(.mockTime(Date(year: 2023, month: 12, day: 31)))
        subject = VaultListView(
            store: Store(processor: processor),
            timeProvider: timeProvider,
        )
    }

    override func tearDown() {
        super.tearDown()

        processor = nil
        subject = nil
        timeProvider = nil
    }

    // MARK: Tests

    /// Tapping the add the new login button dispatches the `.addItemPressed` action.
    @MainActor
    func test_newLoginButton_tap() throws {
        processor.state.loadingState = .data([])
        let button = try subject.inspect().find(button: Localizations.addLogin)
        try button.tap()
        XCTAssertEqual(processor.dispatchedActions.last, .addItemPressed(.login))
    }

    /// Tapping the floating action button dispatches the `.addItemPressed` action for a new login type.
    @MainActor
    func test_addItemFloatingActionButton_tap() throws {
        let fab = try subject.inspect().find(viewWithAccessibilityIdentifier: "AddItemFloatingActionButton")
        try fab.find(button: Localizations.typeLogin).tap()
        XCTAssertEqual(processor.dispatchedActions.last, .addItemPressed(.login))
    }

    /// Tapping the floating action button dispatches the `.addItemPressed` action for a new identity type.
    @MainActor
    func test_addItemFloatingActionButton_tap_identity() throws {
        let fab = try subject.inspect().find(viewWithAccessibilityIdentifier: "AddItemFloatingActionButton")
        try fab.find(button: Localizations.typeIdentity).tap()
        XCTAssertEqual(processor.dispatchedActions.last, .addItemPressed(.identity))
    }

    /// Tapping the add folder button in the FAB dispatches the `.addFolder` action.
    @MainActor
    func test_addItemFloatingActionButton_tap_addFolder() throws {
        let fab = try subject.inspect().find(viewWithAccessibilityIdentifier: "AddItemFloatingActionButton")
        try fab.find(button: Localizations.folder).tap()
        XCTAssertEqual(processor.dispatchedActions.last, .addFolder)
    }

    /// The floating action button will be hidden if .
    @MainActor
    func test_addItemFloatingActionButton_hidden_policy_enable() throws {
        processor.state.loadingState = .data([])
        processor.state.itemTypesUserCanCreate = [.login, .identity, .secureNote]
        let fab = try subject.inspect().find(viewWithAccessibilityIdentifier: "AddItemFloatingActionButton")
        XCTAssertThrowsError(try fab.find(button: Localizations.typeCard))
    }

    /// Long pressing a profile row dispatches the `.accountLongPressed` action.
    @MainActor
    func test_accountRow_longPress_currentAccount() throws {
        guard #unavailable(iOS 26) else {
            throw XCTSkip("This test is for iOS < 26 and relies on the visibility of the profile switcher.")
        }

        processor.state.profileSwitcherState.isVisible = true
        let accountRow = try subject.inspect().find(button: "anne.account@bitwarden.com")
        let currentAccount = processor.state.profileSwitcherState.activeAccountProfile!
        try accountRow.labelView().callOnLongPressGesture()
        waitFor(!processor.effects.isEmpty)

        XCTAssertEqual(processor.effects.last, .profileSwitcher(.accountLongPressed(currentAccount)))
    }

    /// Tapping a profile row dispatches the `.accountPressed` action.
    @MainActor
    func test_accountRow_tap_currentAccount() throws {
        guard #unavailable(iOS 26) else {
            throw XCTSkip("This test is for iOS < 26 and relies on the visibility of the profile switcher.")
        }

        processor.state.profileSwitcherState.isVisible = true
        let accountRow = try subject.inspect().find(button: "anne.account@bitwarden.com")
        let currentAccount = processor.state.profileSwitcherState.activeAccountProfile!
        try accountRow.labelView().callOnTapGesture()
        waitFor(!processor.effects.isEmpty)

        XCTAssertEqual(processor.effects.last, .profileSwitcher(.accountPressed(currentAccount)))
    }

    /// Tapping the add account row dispatches the `.addAccountPressed ` action.
    @MainActor
    func test_accountRow_tap_addAccount() throws {
        guard #unavailable(iOS 26) else {
            throw XCTSkip("This test is for iOS < 26 and relies on the visibility of the profile switcher.")
        }

        processor.state.profileSwitcherState.isVisible = true
        let addAccountRow = try subject.inspect().find(button: "Add account")
        try addAccountRow.tap()
        waitFor(!processor.effects.isEmpty)

        XCTAssertEqual(processor.effects.last, .profileSwitcher(.addAccountPressed))
    }

    /// The action card is hidden if the import logins setup progress is set up later or complete.
    @MainActor
    func test_importLoginsActionCard_hidden() {
        processor.state.loadingState = .data([])

        // Hidden by default when set up progress is `nil`.
        XCTAssertThrowsError(try subject.inspect().find(actionCard: Localizations.importSavedLogins))

        processor.state.importLoginsSetupProgress = .setUpLater
        XCTAssertThrowsError(try subject.inspect().find(actionCard: Localizations.importSavedLogins))

        processor.state.importLoginsSetupProgress = .complete
        XCTAssertThrowsError(try subject.inspect().find(actionCard: Localizations.importSavedLogins))
    }

    /// The action card is visible if the import logins setup progress is incomplete.
    @MainActor
    func test_importLoginsActionCard_visible() async throws {
        processor.state.importLoginsSetupProgress = .incomplete
        processor.state.loadingState = .data([])
        let actionCard = try subject.inspect().find(actionCard: Localizations.importSavedLogins)
        XCTAssertNoThrow(try actionCard.find(text: Localizations.importSavedLoginsDescriptionLong))
    }

    /// The import logins action card mentions Premium features while the user's reverse Premium
    /// trial is running.
    @MainActor
    func test_importLoginsActionCard_premiumTrial() async throws {
        processor.state.importLoginsSetupProgress = .incomplete
        processor.state.isPremiumTrialActive = true
        processor.state.loadingState = .data([])
        let actionCard = try subject.inspect().find(actionCard: Localizations.importSavedLogins)
        XCTAssertNoThrow(
            try actionCard.find(text: Localizations.addLoginsIDsCardsAndOtherItemsToGetStartedDescriptionLong),
        )
        XCTAssertThrowsError(try actionCard.find(text: Localizations.importSavedLoginsDescriptionLong))
    }

    /// The Premium trial row shows the days left in the user's reverse Premium trial and tapping
    /// it dispatches the `.premiumTrialRowTapped` action.
    @MainActor
    func test_premiumTrialRow() throws {
        processor.state.loadingState = .data([
            VaultListSection(id: "1", items: [.fixture()], name: "Section"),
        ])
        XCTAssertThrowsError(try subject.inspect().find(viewWithAccessibilityIdentifier: "PremiumTrialRow"))

        processor.state.premiumTrialDaysLeft = 30
        let row = try subject.inspect().find(viewWithAccessibilityIdentifier: "PremiumTrialRow")
        XCTAssertNoThrow(try row.find(text: Localizations.premiumTrial))
        XCTAssertNoThrow(try row.find(text: "30 days left"))
        try row.button().tap()
        XCTAssertEqual(processor.dispatchedActions.last, .premiumTrialRowTapped)
    }

    /// Tapping the dismiss button in the import logins action card sends the
    /// `.dismissImportLoginsActionCard` effect.
    @MainActor
    func test_importLoginsActionCard_visible_tapDismiss() async throws {
        processor.state.importLoginsSetupProgress = .incomplete
        processor.state.loadingState = .data([])
        let actionCard = try subject.inspect().find(actionCard: Localizations.importSavedLogins)

        let button = try actionCard.find(asyncButton: Localizations.dismiss)
        try await button.tap()
        XCTAssertEqual(processor.effects, [.dismissImportLoginsActionCard])
    }

    /// Tapping the get started button in the set up unlock action card sends the
    /// `.showSetUpUnlock` action.
    @MainActor
    func test_importLoginsActionCard_visible_tapGetStarted() async throws {
        processor.state.importLoginsSetupProgress = .incomplete
        processor.state.loadingState = .data([])
        let actionCard = try subject.inspect().find(actionCard: Localizations.importSavedLogins)

        let button = try actionCard.find(asyncButton: Localizations.getStarted)
        try await button.tap()
        XCTAssertEqual(processor.dispatchedActions, [.showImportLogins])
    }

    /// The autofill action card is hidden when it shouldn't be shown or the feature flag is disabled.
    @MainActor
    func test_autofillActionCard_hidden() {
        processor.state.loadingState = .data([])
        XCTAssertThrowsError(try subject.inspect().find(actionCard: Localizations.setUpAutofill))

        processor.state.shouldShowAutofillActionCard = true
        XCTAssertThrowsError(try subject.inspect().find(actionCard: Localizations.setUpAutofill))
    }

    /// Tapping the dismiss button in the autofill action card sends the `.dismissAutofillActionCard` effect.
    @MainActor
    func test_autofillActionCard_tapDismiss() async throws {
        processor.state.isAutofillOffActionCardEnabled = true
        processor.state.loadingState = .data([])
        processor.state.shouldShowAutofillActionCard = true
        let actionCard = try subject.inspect().find(actionCard: Localizations.setUpAutofill)

        let button = try actionCard.find(asyncButton: Localizations.dismiss)
        try await button.tap()
        XCTAssertEqual(processor.effects, [.dismissAutofillActionCard])
    }

    /// Tapping the "Don't remind me again" button in the autofill action card sends the
    /// `.optOutOfAutofillActionCard` effect.
    @MainActor
    func test_autofillActionCard_tapDontRemindMeAgain() async throws {
        processor.state.isAutofillOffActionCardEnabled = true
        processor.state.loadingState = .data([])
        processor.state.shouldShowAutofillActionCard = true
        let actionCard = try subject.inspect().find(actionCard: Localizations.setUpAutofill)

        let button = try actionCard.find(asyncButton: Localizations.dontRemindMeAgain)
        try await button.tap()
        XCTAssertEqual(processor.effects, [.optOutOfAutofillActionCard])
    }

    /// Tapping the turn on autofill button in the autofill action card sends the `.turnOnAutofill` effect.
    @MainActor
    func test_autofillActionCard_tapTurnOnAutofill() async throws {
        processor.state.isAutofillOffActionCardEnabled = true
        processor.state.loadingState = .data([])
        processor.state.shouldShowAutofillActionCard = true
        let actionCard = try subject.inspect().find(actionCard: Localizations.setUpAutofill)

        let button = try actionCard.find(asyncButton: Localizations.turnOnAutoFill)
        try await button.tap()
        XCTAssertEqual(processor.effects, [.turnOnAutofill])
    }

    /// The subscription attention action card is hidden when `shouldShowSubscriptionAttentionCard` is false.
    @MainActor
    func test_subscriptionAttentionActionCard_hidden() {
        processor.state.loadingState = .data([VaultListSection(id: "1", items: [.fixture()], name: "")])
        processor.state.shouldShowSubscriptionAttentionCard = false
        XCTAssertThrowsError(
            try subject.inspect().find(actionCard: Localizations.subscriptionNeedsAttention),
        )
    }

    /// The subscription attention action card is visible in the empty vault state.
    @MainActor
    func test_subscriptionAttentionActionCard_visible_emptyVault() {
        processor.state.loadingState = .data([])
        processor.state.shouldShowSubscriptionAttentionCard = true
        XCTAssertNoThrow(
            try subject.inspect().find(actionCard: Localizations.subscriptionNeedsAttention),
        )
    }

    /// The subscription attention action card is visible in the populated vault state.
    @MainActor
    func test_subscriptionAttentionActionCard_visible_populatedVault() {
        processor.state.loadingState = .data([VaultListSection(id: "1", items: [.fixture()], name: "")])
        processor.state.shouldShowSubscriptionAttentionCard = true
        XCTAssertNoThrow(
            try subject.inspect().find(actionCard: Localizations.subscriptionNeedsAttention),
        )
    }

    /// Tapping the "View plan" button on the subscription attention action card dispatches `.viewPlan`.
    @MainActor
    func test_subscriptionAttentionActionCard_tapViewPlan() async throws {
        processor.state.loadingState = .data([VaultListSection(id: "1", items: [.fixture()], name: "")])
        processor.state.shouldShowSubscriptionAttentionCard = true
        let actionCard = try subject.inspect().find(actionCard: Localizations.subscriptionNeedsAttention)
        let button = try actionCard.find(asyncButton: Localizations.viewPlan)
        try await button.tap()
        XCTAssertEqual(processor.dispatchedActions, [.viewPlan])
    }

    /// The import logins action card is hidden when the subscription attention card is showing.
    @MainActor
    func test_importLoginsActionCard_hidden_whenSubscriptionAttentionShowing() {
        processor.state.importLoginsSetupProgress = .incomplete
        processor.state.loadingState = .data([])
        processor.state.shouldShowSubscriptionAttentionCard = true
        XCTAssertThrowsError(
            try subject.inspect().find(actionCard: Localizations.importSavedLogins),
        )
    }

    /// The archive onboarding action card is hidden when the subscription attention card is showing.
    @MainActor
    func test_archiveOnboardingActionCard_hidden_whenSubscriptionAttentionShowing() {
        processor.state.loadingState = .data([VaultListSection(id: "1", items: [.fixture()], name: "")])
        processor.state.shouldShowArchiveOnboardingActionCard = true
        processor.state.shouldShowSubscriptionAttentionCard = true
        XCTAssertThrowsError(
            try subject.inspect().find(actionCard: Localizations.introducingArchive),
        )
    }

    /// The organization banner action card is hidden when `organizationUserNotificationBannerData` is `nil`.
    @MainActor
    func test_orgBannerActionCard_hidden() {
        processor.state.loadingState = .data([])
        XCTAssertThrowsError(try subject.inspect().find(actionCard: "Upcoming Maintenance"))
    }

    /// The organization banner action card is visible when `organizationUserNotificationBannerData` is set.
    @MainActor
    func test_orgBannerActionCard_visible() {
        processor.state.loadingState = .data([])
        processor.state.organizationUserNotificationBannerData = .fixture()
        XCTAssertNoThrow(try subject.inspect().find(actionCard: "Upcoming Maintenance"))
    }

    /// The organization banner action card takes precedence over other action cards, which are
    /// shown once the banner is dismissed.
    @MainActor
    func test_orgBannerActionCard_takesPrecedenceOverOtherActionCards() throws {
        processor.state.loadingState = .data([])
        processor.state.importLoginsSetupProgress = .incomplete
        processor.state.organizationUserNotificationBannerData = .fixture()
        XCTAssertNoThrow(try subject.inspect().find(actionCard: "Upcoming Maintenance"))
        XCTAssertThrowsError(try subject.inspect().find(actionCard: Localizations.importSavedLogins))

        processor.state.organizationUserNotificationBannerData = nil
        XCTAssertThrowsError(try subject.inspect().find(actionCard: "Upcoming Maintenance"))
        XCTAssertNoThrow(try subject.inspect().find(actionCard: Localizations.importSavedLogins))
    }

    /// When the organization banner has a primary button (and a header), the close (X) button is not shown.
    @MainActor
    func test_orgBannerActionCard_primaryButtonHidesCloseButton() throws {
        processor.state.loadingState = .data([])
        processor.state.organizationUserNotificationBannerData = .fixture(
            buttonText: "I understand",
            headerText: "Upcoming Maintenance",
        )
        let actionCard = try subject.inspect().find(actionCard: "Upcoming Maintenance")
        XCTAssertNoThrow(try actionCard.find(asyncButton: "I understand"))
        XCTAssertThrowsError(try actionCard.find(asyncButton: Localizations.dismiss))
    }

    /// Tapping the dismiss button on the organization banner dispatches the
    /// `.dismissOrganizationBanner(fromActionButton: false)` effect.
    @MainActor
    func test_orgBannerActionCard_tapDismiss() async throws {
        processor.state.loadingState = .data([])
        processor.state.organizationUserNotificationBannerData = .fixture(buttonText: nil)
        let actionCard = try subject.inspect().find(actionCard: "Upcoming Maintenance")
        let button = try actionCard.find(asyncButton: Localizations.dismiss)
        try await button.tap()
        XCTAssertEqual(processor.effects, [.dismissOrganizationBanner(fromActionButton: false)])
    }

    /// Tapping the action button on the organization banner dispatches the
    /// `.dismissOrganizationBanner(fromActionButton: true)` effect.
    @MainActor
    func test_orgBannerActionCard_tapActionButton() async throws {
        processor.state.loadingState = .data([])
        processor.state.organizationUserNotificationBannerData = .fixture()
        let actionCard = try subject.inspect().find(actionCard: "Upcoming Maintenance")
        let button = try actionCard.find(asyncButton: "I understand")
        try await button.tap()
        XCTAssertEqual(processor.effects, [.dismissOrganizationBanner(fromActionButton: true)])
    }

    /// Tapping the profile button dispatches the `.requestedProfileSwitcher` effect.
    @MainActor
    func test_profileButton_tap_withProfilesViewNotVisible() async throws {
        processor.state.profileSwitcherState.isVisible = false
        let buttonUnselected = try subject.inspect().find(asyncButton: "AA")
        try await buttonUnselected.tap()
        XCTAssertEqual(
            processor.effects.last,
            .profileSwitcher(.requestedProfileSwitcher(visible: true)),
        )
    }

    /// Tapping the profile button dispatches the `.requestedProfileSwitcher` effect.
    @MainActor
    func test_profileButton_tap_withProfilesViewVisible() async throws {
        processor.state.profileSwitcherState.isVisible = true
        let buttonUnselected = try subject.inspect().find(asyncButton: "AA")
        try await buttonUnselected.tap()

        XCTAssertEqual(
            processor.effects.last,
            .profileSwitcher(.requestedProfileSwitcher(visible: false)),
        )
    }

    /// Tapping the search result dispatches the `.itemPressed` effect.
    @MainActor
    func test_searchResult_tap() async throws {
        let result = VaultListItem.fixture()
        processor.state.searchResults = [result]
        let button = try subject.inspect().find(asyncButton: "Bitwarden")
        try await button.tap()
        XCTAssertEqual(processor.effects.last, .itemPressed(result))
    }

    /// Tapping the go to settings button in the flight recorder toast banner dispatches the
    /// `.navigateToFlightRecorderSettings` action.
    @MainActor
    func test_toastBannerGoToSettings_tap() async throws {
        processor.state.flightRecorderToastBanner.activeLog = FlightRecorderData.LogMetadata(
            duration: .eightHours,
            startDate: Date(year: 2025, month: 4, day: 3),
        )
        let button = try subject.inspect().find(button: Localizations.goToSettings)
        try button.tap()
        XCTAssertEqual(processor.dispatchedActions, [.navigateToFlightRecorderSettings])
    }

    /// Tapping the try again button dispatches the `.tryAgainTapped` action.
    @MainActor
    func test_tryAgainButton_tap() async throws {
        processor.state.loadingState = .error(
            errorMessage: Localizations.weCouldntSyncYourVaultWithTheServerDescriptionLong,
        )
        let button = try subject.inspect().find(asyncButton: Localizations.tryAgain)
        try await button.tap()
        XCTAssertEqual(processor.effects, [.tryAgainTapped])
    }

    /// Tapping the vault item dispatches the `.itemPressed` effect.
    @MainActor
    func test_vaultItem_tap() async throws {
        let item = VaultListItem(id: "1", itemType: .group(.login, 123))
        processor.state.loadingState = .data([VaultListSection(id: "1", items: [item], name: "Group")])
        let button = try subject.inspect().find(asyncButtonWithAccessibilityIdentifier: "VaultListItemRowButton")
        try await button.tap()
        XCTAssertEqual(processor.effects.last, .itemPressed(item))
    }

    /// Tapping the vault item copy totp button dispatches the `.copyTOTPCode` action.
    @MainActor
    func test_vaultItem_copyTOTPButton_tap() throws {
        let item = VaultListItem.fixtureTOTP(totp: .fixture())
        processor.state.loadingState = .data([VaultListSection(id: "1", items: [item], name: "Group")])
        let button = try subject.inspect().find(buttonWithAccessibilityLabel: Localizations.copyTotp)
        try button.tap()
        waitFor(!processor.dispatchedActions.isEmpty)
        XCTAssertEqual(processor.dispatchedActions.last, .copyTOTPCode("123456"))
    }

    /// Tapping the vault item more button dispatches the `.morePressed` action.
    @MainActor
    func test_vaultItem_moreButton_tap() async throws {
        let item = VaultListItem.fixture()
        processor.state.loadingState = .data([VaultListSection(id: "1", items: [item], name: "Group")])
        let button = try subject.inspect().find(asyncButtonWithAccessibilityLabel: Localizations.moreOptions)
        try await button.tap()
        XCTAssertEqual(processor.effects.last, .morePressed(item))
    }
}
