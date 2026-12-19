import BitwardenKit
import BitwardenSdk
import XCTest

@testable import BitwardenShared

class AttachmentViewImagePreviewTests: BitwardenTestCase {
    // MARK: Tests

    /// `isPreviewableImage` is `true` for small image attachments, regardless of the extension's case.
    func test_isPreviewableImage_image() {
        for fileName in ["photo.jpg", "photo.JPEG", "shot.png", "anim.gif", "pic.webp", "pic.heic"] {
            XCTAssertTrue(AttachmentView.fixture(fileName: fileName, size: "4600000").isPreviewableImage, fileName)
        }
    }

    /// `isPreviewableImage` is `false` for attachments that aren't previewable images.
    func test_isPreviewableImage_notImage() {
        for fileName in ["notes.pdf", "vector.svg", "png", "photo.", ""] {
            XCTAssertFalse(AttachmentView.fixture(fileName: fileName, size: "1234").isPreviewableImage, fileName)
        }
        XCTAssertFalse(AttachmentView.fixture(fileName: nil, size: "1234").isPreviewableImage)
    }

    /// `isPreviewableImage` is `false` for images that are too large or have an unknown size.
    func test_isPreviewableImage_size() {
        let largeSize = "\(Constants.largeFileSize)"
        XCTAssertFalse(AttachmentView.fixture(fileName: "photo.jpg", size: largeSize).isPreviewableImage)
        XCTAssertFalse(AttachmentView.fixture(fileName: "photo.jpg", size: nil).isPreviewableImage)
        XCTAssertFalse(AttachmentView.fixture(fileName: "photo.jpg", size: "abc").isPreviewableImage)
    }
}
