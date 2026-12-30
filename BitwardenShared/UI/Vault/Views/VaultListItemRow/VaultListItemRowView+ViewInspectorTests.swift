// swiftlint:disable:this file_name
import BitwardenKit
import BitwardenKitMocks
import BitwardenResources
import XCTest

@testable import BitwardenShared
@testable import BitwardenSharedMocks

// MARK: - VaultListItemRowViewTests

class VaultListItemRowViewTests: BitwardenTestCase {
    // MARK: Properties

    var processor: MockProcessor<VaultListItemRowState, VaultListItemRowAction, VaultListItemRowEffect>!
    var subject: VaultListItemRowView!
    var timeProvider: MockTimeProvider!

    // MARK: Setup & Teardown

    override func setUp() {
        super.setUp()
        let state = VaultListItemRowState(item: .fixture(), hasDivider: false, showWebIcons: true)
        processor = MockProcessor(state: state)
        let store = Store(processor: processor)
        timeProvider = MockTimeProvider(.mockTime(Date(year: 2023, month: 12, day: 31)))
        subject = VaultListItemRowView(store: store, timeProvider: timeProvider)
    }

    override func tearDown() {
        super.tearDown()
        processor = nil
        subject = nil
        timeProvider = nil
    }

    // MARK: Tests

    /// The Archive group is labeled as included in the trial while the user's reverse Premium
    /// trial is running, and other groups aren't.
    @MainActor
    func test_groupRow_includedInYourTrial() throws {
        processor.state = VaultListItemRowState(
            isPremiumTrialActive: true,
            item: VaultListItem(id: "Archive", hasPremium: true, itemType: .group(.archive, 2)),
            hasDivider: false,
            showWebIcons: true,
        )
        XCTAssertNoThrow(try subject.inspect().find(text: Localizations.includedInYourTrial))
        XCTAssertNoThrow(try subject.inspect().find(text: "2"))

        processor.state = VaultListItemRowState(
            isPremiumTrialActive: true,
            item: VaultListItem(id: "Trash", itemType: .group(.trash, 2)),
            hasDivider: false,
            showWebIcons: true,
        )
        XCTAssertThrowsError(try subject.inspect().find(text: Localizations.includedInYourTrial))
    }

    /// The Archive group isn't labeled as included in the trial without a running trial.
    @MainActor
    func test_groupRow_includedInYourTrial_notShown() throws {
        processor.state = VaultListItemRowState(
            item: VaultListItem(id: "Archive", hasPremium: true, itemType: .group(.archive, 2)),
            hasDivider: false,
            showWebIcons: true,
        )
        XCTAssertThrowsError(try subject.inspect().find(text: Localizations.includedInYourTrial))
    }

    /// Test that tapping the row dispatches the `.pressed` effect.
    @MainActor
    func test_pressed_tap() async throws {
        let button = try subject.inspect().find(asyncButtonWithAccessibilityIdentifier: "VaultListItemRowButton")
        try await button.tap()
        XCTAssertEqual(processor.effects.last, .pressed)
    }

    /// Test that tapping the more button dispatches the `.morePressed` action.
    @MainActor
    func test_moreButton_tap() async throws {
        let button = try subject.inspect().find(asyncButtonWithAccessibilityLabel: Localizations.moreOptions)
        try await button.tap()
        XCTAssertEqual(processor.effects.last, .morePressed)
    }

    /// Test that the more options button isn't shown when displayed from an extension.
    @MainActor
    func test_moreButton_notShownFromExtension() throws {
        processor.state = VaultListItemRowState(
            isFromExtension: true,
            item: .fixture(),
            hasDivider: false,
            showWebIcons: true,
        )
        XCTAssertThrowsError(
            try subject.inspect().find(asyncButtonWithAccessibilityLabel: Localizations.moreOptions),
        )
    }

    /// Test that the cipher name is displayed without leading or trailing whitespace.
    @MainActor
    func test_cipherName_trimsWhitespace() throws {
        processor.state = VaultListItemRowState(
            item: .fixture(cipherListView: .fixture(name: "  Name \n")),
            hasDivider: false,
            showWebIcons: true,
        )
        let text = try subject.inspect().find(viewWithAccessibilityIdentifier: "CipherNameLabel")
        try XCTAssertEqual(text.text().string(), "Name")
    }

    /// Test that the group name is displayed without leading or trailing whitespace.
    @MainActor
    func test_groupName_trimsWhitespace() throws {
        processor.state = VaultListItemRowState(
            item: .fixtureGroup(group: .folder(id: "1", name: " Folder ")),
            hasDivider: false,
            showWebIcons: true,
        )
        let text = try subject.inspect().find(viewWithAccessibilityIdentifier: "GroupNameLabel")
        try XCTAssertEqual(text.text().string(), "Folder")
    }

    /// Test that the TOTP item name is displayed without leading or trailing whitespace.
    @MainActor
    func test_totpName_trimsWhitespace() throws {
        processor.state = VaultListItemRowState(
            item: .fixtureTOTP(name: "Name ", totp: .fixture()),
            hasDivider: false,
            showWebIcons: true,
        )
        XCTAssertNoThrow(try subject.inspect().find(text: "Name"))
        XCTAssertThrowsError(try subject.inspect().find(text: "Name "))
    }

    /// Test that tapping the totp copy button dispatches the `.copyTOTPCode` action.
    @MainActor
    func test_totpCopyButton_tap() throws {
        let totp = VaultListTOTP.fixture()
        processor.state = VaultListItemRowState(
            item: .fixtureTOTP(
                totp: totp,
            ),
            hasDivider: false,
            showWebIcons: true,
        )
        let button = try subject.inspect().find(buttonWithAccessibilityLabel: Localizations.copyTotp)
        try button.tap()
        waitFor(!processor.dispatchedActions.isEmpty)
        XCTAssertEqual(processor.dispatchedActions.last, .copyTOTPCode(totp.totpCode.code))
    }
}
