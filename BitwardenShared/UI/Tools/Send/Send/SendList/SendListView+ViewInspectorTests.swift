// swiftlint:disable:this file_name
import BitwardenKit
import BitwardenKitMocks
import BitwardenResources
import SwiftUI
import ViewInspector
import XCTest

@testable import BitwardenShared
@testable import BitwardenSharedMocks

// MARK: - SendListViewTests

class SendListViewTests: BitwardenTestCase {
    // MARK: Properties

    var processor: MockProcessor<SendListState, SendListAction, SendListEffect>!
    var subject: SendListView!

    override func setUp() {
        super.setUp()

        processor = MockProcessor(state: SendListState())
        subject = SendListView(store: Store(processor: processor))
    }

    override func tearDown() {
        super.tearDown()

        processor = nil
        subject = nil
    }

    // MARK: Tests

    /// When restricted to a single Send type by policy, tapping the floating action button opens
    /// that type directly, performing the `.addItemPressed` effect without showing the menu.
    @MainActor
    func test_addItemFloatingActionButton_restrictedSendType_tap() async throws {
        processor.state.sendPolicyOptions.enforcedSendType = .text
        let fab = try subject.inspect().find(
            floatingActionButtonWithAccessibilityIdentifier: "AddItemFloatingActionButton",
        )
        try await fab.tap()
        XCTAssertEqual(processor.effects.last, .addItemPressed(.text))
    }

    /// When restricted to a single Send type by policy, tapping the floating action button in a list
    /// focused on another type opens the type allowed by the policy.
    @MainActor
    func test_addItemFloatingActionButton_restrictedSendType_otherTypeList_tap() async throws {
        processor.state.type = .text
        processor.state.sendPolicyOptions.enforcedSendType = .file
        let fab = try subject.inspect().find(
            floatingActionButtonWithAccessibilityIdentifier: "AddItemFloatingActionButton",
        )
        try await fab.tap()
        XCTAssertEqual(processor.effects.last, .addItemPressed(.file))
    }

    /// Tapping the add item floating action button in the file type list performs the `.addItemPressed` effect.
    @MainActor
    func test_addItemFloatingActionButton_sendTypeFile_tap() async throws {
        processor.state.type = .file
        let fab = try subject.inspect().find(
            floatingActionButtonWithAccessibilityIdentifier: "AddItemFloatingActionButton",
        )
        try await fab.tap()
        XCTAssertEqual(processor.effects.last, .addItemPressed(.file))
    }

    /// Tapping the add item floating action button in the text type list performs the `.addItemPressed` effect.
    @MainActor
    func test_addItemFloatingActionButton_sendTypeText_tap() async throws {
        processor.state.type = .text
        let fab = try subject.inspect().find(
            floatingActionButtonWithAccessibilityIdentifier: "AddItemFloatingActionButton",
        )
        try await fab.tap()
        XCTAssertEqual(processor.effects.last, .addItemPressed(.text))
    }

    /// The file type in the add item floating action menu is labeled as included in the trial
    /// while the user's reverse Premium trial is running, and the text type isn't.
    @MainActor
    func test_addItemFloatingActionMenu_includedInYourTrial() throws {
        XCTAssertThrowsError(try subject.inspect().find(text: Localizations.includedInYourTrial))

        processor.state.isPremiumTrialActive = true

        let fileButton = try subject.inspect().find(asyncButton: Localizations.file)
        XCTAssertNoThrow(try fileButton.find(text: Localizations.includedInYourTrial))
        let textButton = try subject.inspect().find(asyncButton: Localizations.text)
        XCTAssertThrowsError(try textButton.find(text: Localizations.includedInYourTrial))
    }

    /// Tapping the add item floating action menu and selecting the file type performs the `.addItemPressed` effect.
    @MainActor
    func test_addItemFloatingActionMenu_file_tap() async throws {
        let fabMenuButton = try subject.inspect().find(asyncButton: Localizations.file)
        try await fabMenuButton.tap()
        XCTAssertEqual(processor.effects.last, .addItemPressed(.file))
    }

    /// When restricted to a single Send type by policy, the add item floating action menu is not
    /// shown (the chooser is bypassed).
    @MainActor
    func test_addItemFloatingActionMenu_restrictedSendType_hidden() throws {
        processor.state.sendPolicyOptions.enforcedSendType = .text
        XCTAssertThrowsError(try subject.inspect().find(asyncButton: Localizations.file))
    }

    /// Tapping the add item floating action menu and selecting the text type performs the `.addItemPressed` effect.
    @MainActor
    func test_addItemFloatingActionMenu_text_tap() async throws {
        let fabMenuButton = try subject.inspect().find(asyncButton: Localizations.text)
        try await fabMenuButton.tap()
        XCTAssertEqual(processor.effects.last, .addItemPressed(.text))
    }

    /// When restricted to a single Send type by policy, tapping the empty state's New Send button
    /// opens that type directly, performing the `.addItemPressed` effect without showing the menu.
    @MainActor
    func test_emptyState_addSendButton_restrictedSendType_tap() async throws {
        processor.state = .empty
        processor.state.sendPolicyOptions.enforcedSendType = .file
        let button = try subject.inspect().find(asyncButton: Localizations.newSend)
        try await button.tap()
        XCTAssertEqual(processor.effects.last, .addItemPressed(.file))
    }

    /// When restricted to a single Send type by policy, tapping the empty state's New Send button in
    /// a list focused on another type opens the type allowed by the policy.
    @MainActor
    func test_emptyState_addSendButton_restrictedSendType_otherTypeList_tap() async throws {
        processor.state = .empty
        processor.state.type = .text
        processor.state.sendPolicyOptions.enforcedSendType = .file
        let button = try subject.inspect().find(asyncButton: Localizations.newSend)
        try await button.tap()
        XCTAssertEqual(processor.effects.last, .addItemPressed(.file))
    }

    /// Tapping the add a send button in the empty state performs the `.addItemPressed` effect.
    @MainActor
    func test_emptyState_addSendButton_sendTypeFile_tap() async throws {
        processor.state = .empty
        processor.state.type = .file
        let button = try subject.inspect().find(asyncButton: Localizations.newSend)
        try await button.tap()
        XCTAssertEqual(processor.effects.last, .addItemPressed(.file))
    }

    /// Tapping the add a send button in the empty state performs the `.addItemPressed` effect.
    @MainActor
    func test_emptyState_addSendButton_sendTypeText_tap() async throws {
        processor.state = .empty
        processor.state.type = .text
        let button = try subject.inspect().find(asyncButton: Localizations.newSend)
        try await button.tap()
        XCTAssertEqual(processor.effects.last, .addItemPressed(.text))
    }

    /// Tapping the info button dispatches the `.infoButtonPressed` action.
    @MainActor
    func test_infoButton_tap() throws {
        let button = try subject.inspect().find(button: Localizations.aboutSend)
        try button.tap()
        XCTAssertEqual(processor.dispatchedActions.last, .infoButtonPressed)
    }
}
