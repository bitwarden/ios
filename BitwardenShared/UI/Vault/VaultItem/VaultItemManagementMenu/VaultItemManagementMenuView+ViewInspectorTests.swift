// swiftlint:disable:this file_name
import BitwardenKit
import BitwardenKitMocks
import BitwardenResources
import BitwardenSdk
import SwiftUI
import ViewInspector
import XCTest

@testable import BitwardenShared

// MARK: - VaultItemManagementMenuViewTests

class VaultItemManagementMenuViewTests: BitwardenTestCase {
    // MARK: Properties

    var processor: MockProcessor<Void, VaultItemManagementMenuAction, VaultItemManagementMenuEffect>!
    var subject: VaultItemManagementMenuView!

    // MARK: Setup & Teardown

    override func setUp() {
        super.setUp()
        processor = MockProcessor(state: ())
        let store = Store(processor: processor)
        subject = VaultItemManagementMenuView(
            isArchiveEnabled: true,
            isCloneEnabled: true,
            isCollectionsEnabled: true,
            isDeleteEnabled: true,
            isMoveToOrganizationEnabled: true,
            isRestoreEnabled: true,
            isUnarchiveEnabled: false,
            store: store,
        )
    }

    override func tearDown() {
        super.tearDown()
        processor = nil
        subject = nil
    }

    // MARK: Tests

    /// Tapping the archive option dispatches the `.archive` action.
    @MainActor
    func test_archiveOption_tap() async throws {
        let button = try subject.inspect().find(asyncButton: Localizations.archive)
        try await button.tap()
        XCTAssertEqual(processor.effects.last, .archiveItem)
    }

    /// The Premium options aren't labeled as included in the trial without a running trial.
    @MainActor
    func test_includedInYourTrial_notShown() throws {
        XCTAssertThrowsError(try subject.inspect().find(text: Localizations.includedInYourTrial))
    }

    /// The attachments and archive options are labeled as included in the trial while the user's
    /// reverse Premium trial is running.
    @MainActor
    func test_includedInYourTrial_premiumTrial() throws {
        subject.isPremiumTrialActive = true

        let attachments = try subject.inspect().find(button: Localizations.attachments)
        XCTAssertNoThrow(try attachments.find(text: Localizations.includedInYourTrial))
        let archive = try subject.inspect().find(asyncButton: Localizations.archive)
        XCTAssertNoThrow(try archive.find(text: Localizations.includedInYourTrial))
        let labels = try subject.inspect().findAll(ViewType.Text.self) { text in
            try text.string() == Localizations.includedInYourTrial
        }
        XCTAssertEqual(labels.count, 2)
    }

    /// Tapping the attachments option dispatches the `.attachments` action.
    @MainActor
    func test_attachmentsOption_tap() throws {
        let button = try subject.inspect().find(button: Localizations.attachments)
        try button.tap()
        XCTAssertEqual(processor.dispatchedActions.last, .attachments)
    }

    /// Tapping the attachments option dispatches the `.clone` action.
    @MainActor
    func test_cloneOption_tap() throws {
        let button = try subject.inspect().find(button: Localizations.clone)
        try button.tap()
        XCTAssertEqual(processor.dispatchedActions.last, .clone)
    }

    /// Tapping the shared folders option dispatches the `.editCollections` action.
    @MainActor
    func test_collectionsOption_tap() throws {
        let button = try subject.inspect().find(button: Localizations.sharedFolders)
        try button.tap()
        XCTAssertEqual(processor.dispatchedActions.last, .editCollections)
    }

    /// Tapping the delete option performs the `.deleteItem` effect.
    @MainActor
    func test_deleteOption_tap() async throws {
        let button = try subject.inspect().find(asyncButton: Localizations.delete)
        try await button.tap()
        XCTAssertEqual(processor.effects.last, .deleteItem)
    }

    /// Tapping the move to organization option dispatches the `.moveToOrganization` action.
    @MainActor
    func test_moveToOrgOption_tap() throws {
        let button = try subject.inspect().find(button: Localizations.move)
        try button.tap()
        XCTAssertEqual(processor.dispatchedActions.last, .moveToOrganization)
    }

    /// Tapping the restore option dispatches the `.restore` action.
    @MainActor
    func test_restore_tap() throws {
        let button = try subject.inspect().find(button: Localizations.restore)
        try button.tap()
        XCTAssertEqual(processor.dispatchedActions.last, .restore)
    }
}
