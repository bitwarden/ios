import BitwardenKit
import BitwardenSdk
import Foundation

// MARK: - AttachmentView + ImagePreview

extension AttachmentView {
    /// The file extensions of attachments that can be previewed as an image. SVG is left out on purpose
    /// so attachments that can carry active content are never rendered inline.
    private static let previewableImageExtensions: Set<String> = [
        "png", "jpg", "jpeg", "gif", "webp", "bmp", "heic", "heif",
    ]

    /// Whether the attachment is an image that is small enough to be previewed inline.
    ///
    /// Attachments at or above `Constants.largeFileSize` aren't previewed to avoid downloading them
    /// without the user confirming the download.
    var isPreviewableImage: Bool {
        guard let fileName,
              Self.previewableImageExtensions.contains((fileName as NSString).pathExtension.lowercased()) else {
            return false
        }
        // Attachments with an unknown size are previewed only if they are known to be small.
        guard let size = Int(size ?? "") else { return false }
        return size < Constants.largeFileSize
    }
}
