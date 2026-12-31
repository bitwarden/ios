// swiftlint:disable:this file_name
import BitwardenKit
import BitwardenKitMocks
import BitwardenResources
import BitwardenSdk
import SwiftUI
import ViewInspector
import ViewInspectorTestHelpers
import XCTest

@testable import BitwardenShared

class AttachmentsViewTests: BitwardenTestCase {
    // MARK: Properties

    var processor: MockProcessor<AttachmentsState, AttachmentsAction, AttachmentsEffect>!
    var subject: AttachmentsView!

    var cipherWithAttachments: CipherView {
        .fixture(
            attachments: [
                .fixture(fileName: "selfieWithACat.png", id: "1", sizeName: "10 MB"),
                .fixture(fileName: "selfieWithADog.png", id: "2", sizeName: "11.2 MB"),
                .fixture(fileName: "selfieWithAPotato.png", id: "3", sizeName: "201.2 MB"),
            ],
        )
    }

    // MARK: Setup & Teardown

    override func setUp() {
        super.setUp()

        processor = MockProcessor(state: AttachmentsState())
        let store = Store(processor: processor)

        subject = AttachmentsView(store: store)
    }

    override func tearDown() {
        super.tearDown()

        processor = nil
        subject = nil
    }

    // MARK: Tests

    /// Tapping an attachment row dispatches the `.attachmentTapped` action when previews are available.
    @MainActor
    func test_attachmentRow_tap() throws {
        processor.state.cipher = cipherWithAttachments
        let details = try subject.inspect()
            .find(text: "selfieWithACat.png")
            .find(ViewType.HStack.self, relation: .parent)
        try details.callOnTapGesture()
        XCTAssertEqual(processor.dispatchedActions.last, .attachmentTapped(cipherWithAttachments.attachments![0]))
    }

    /// An attachment row isn't tappable when previews aren't available, such as in an app extension.
    @MainActor
    func test_attachmentRow_tap_previewUnavailable() throws {
        processor.state.cipher = cipherWithAttachments
        processor.state.isPreviewAvailable = false
        let details = try subject.inspect()
            .find(text: "selfieWithACat.png")
            .find(ViewType.HStack.self, relation: .parent)
        XCTAssertThrowsError(try details.callOnTapGesture())
        XCTAssertTrue(processor.dispatchedActions.isEmpty)
    }

    /// Tapping the cancel button dispatches the `.dismissPressed` action.
    @MainActor
    func test_cancelButton_tap() throws {
        let button = try subject.inspect().findCancelToolbarButton()
        try button.tap()
        XCTAssertEqual(processor.dispatchedActions.last, .dismissPressed)
    }

    /// Tapping the choose file button dispatches the `.chooseFilePressed` action.
    @MainActor
    func test_chooseFileButton_tap() throws {
        let button = try subject.inspect().find(button: Localizations.chooseFile)
        try button.tap()
        XCTAssertEqual(processor.dispatchedActions.last, .chooseFilePressed)
    }

    /// Tapping the delete button dispatches the `.delete` action.
    @MainActor
    func test_deleteButton_tap() throws {
        processor.state.cipher = .fixture(attachments: [.fixture()])
        let button = try subject.inspect().find(buttonWithAccessibilityLabel: Localizations.delete)
        try button.tap()
        XCTAssertEqual(processor.dispatchedActions.last, .deletePressed(.fixture()))
    }

    /// The extension of the chosen file is displayed after the editable name.
    @MainActor
    func test_fileNameExtension_displayed() throws {
        processor.state.fileNameExtension = ".jpg"
        processor.state.fileNameWithoutExtension = "photo"
        processor.state.isMobileAttachmentUpdatesEnabled = true
        XCTAssertNoThrow(try subject.inspect().find(text: ".jpg"))
    }

    /// The file name text field isn't displayed when the mobile attachment updates feature is disabled.
    @MainActor
    func test_fileNameTextField_hiddenWhenFeatureDisabled() throws {
        processor.state.fileNameExtension = ".jpg"
        processor.state.fileNameWithoutExtension = "photo"
        processor.state.isMobileAttachmentUpdatesEnabled = false
        XCTAssertThrowsError(try subject.inspect().find(viewWithAccessibilityIdentifier: "AttachmentFileNameEntry"))
    }

    /// The file name text field isn't displayed until a file has been chosen.
    @MainActor
    func test_fileNameTextField_hiddenWithoutChosenFile() throws {
        XCTAssertThrowsError(try subject.inspect().find(viewWithAccessibilityIdentifier: "AttachmentFileNameEntry"))
    }

    /// Updating the file name text field sends the `.fileNameChanged` action with only the edited name.
    @MainActor
    func test_fileNameTextField_updated() throws {
        processor.state.fileNameExtension = ".jpg"
        processor.state.fileNameWithoutExtension = "photo"
        processor.state.isMobileAttachmentUpdatesEnabled = true
        let textField = try subject.inspect()
            .find(viewWithAccessibilityIdentifier: "AttachmentFileNameEntry")
            .find(ViewType.TextField.self)
        XCTAssertEqual(try textField.input(), "photo")
        try textField.setInput("vacation")
        XCTAssertEqual(processor.dispatchedActions.last, .fileNameChanged("vacation"))
    }

    /// Tapping the save button performs the `.savePressed` effect.
    @MainActor
    func test_saveButton_tap() async throws {
        let button = try subject.inspect().findSaveToolbarButton()
        try await button.tap()
        XCTAssertEqual(processor.effects.last, .save)
    }
}
