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

class AttachmentPreviewViewTests: BitwardenTestCase {
    // MARK: Properties

    var processor: MockProcessor<AttachmentPreviewState, AttachmentPreviewAction, AttachmentPreviewEffect>!
    var subject: AttachmentPreviewView!

    // MARK: Setup & Teardown

    override func setUp() {
        super.setUp()

        processor = MockProcessor(state: AttachmentPreviewState(
            attachment: .fixture(fileName: "photo.png"),
            cipher: .fixture(),
            content: .fileError,
            fileName: "photo.png",
            temporaryUrl: nil,
        ))
        let store = Store(processor: processor)

        subject = AttachmentPreviewView(store: store)
    }

    override func tearDown() {
        super.tearDown()

        processor = nil
        subject = nil
    }

    // MARK: Tests

    /// Tapping the close button dispatches the `.dismissPressed` action.
    @MainActor
    func test_closeButton_tap() throws {
        let button = try subject.inspect().findCloseToolbarButton()
        try button.tap()
        XCTAssertEqual(processor.dispatchedActions, [.dismissPressed])
    }

    /// Tapping the download button in the toolbar performs the `.downloadPressed` effect.
    @MainActor
    func test_downloadToolbarButton_tap() async throws {
        let button = try subject.inspect().find(asyncButtonWithAccessibilityIdentifier: "DownloadItemButton")
        try await button.tap()
        XCTAssertEqual(processor.effects, [.downloadPressed])
    }

    /// Tapping the download button shown when a file can't be previewed performs the
    /// `.downloadPressed` effect.
    @MainActor
    func test_emptyStateDownloadButton_tap() throws {
        let button = try subject.inspect().find(button: Localizations.download)
        try button.tap()
        waitFor(!processor.effects.isEmpty)
        XCTAssertEqual(processor.effects, [.downloadPressed])
    }

    /// The image is labeled with the attachment's file name for assistive technologies.
    @MainActor
    func test_image_accessibilityLabel() throws {
        processor.state.content = .image(UIImage(systemName: "photo")?.pngData() ?? Data())
        let image = try subject.inspect().find(viewWithAccessibilityIdentifier: "AttachmentPreviewImage")
        XCTAssertEqual(try image.accessibilityLabel().string(), "photo.png")
    }
}
