@preconcurrency import BitwardenSdk
import Foundation

// MARK: - AttachmentPreviewContent

/// The content to display in an `AttachmentPreviewView`, based on the downloaded attachment.
enum AttachmentPreviewContent: Equatable, Hashable, Sendable {
    /// The attachment is an animated GIF that decoded successfully, with its raw data.
    case animatedImage(Data)

    /// The attachment could not be decoded into a displayable image.
    case fileError

    /// The attachment is an image that is too large to preview. It is only downloaded if the user asks for it.
    case fileTooLarge

    /// The attachment is an image that decoded successfully, with its raw data.
    case image(Data)

    /// The attachment's file type isn't supported for in-app preview.
    case unsupportedFileType(fileExtension: String)
}

// MARK: - AttachmentPreviewState

/// An object that defines the current state of an `AttachmentPreviewView`.
///
struct AttachmentPreviewState: Equatable, Hashable, Sendable {
    // MARK: Properties

    /// The attachment being previewed.
    let attachment: AttachmentView

    /// The cipher that owns the attachment, used to download the attachment when the user chooses
    /// to download a file that can't be previewed.
    let cipher: CipherView

    /// The content to display for the attachment.
    var content: AttachmentPreviewContent

    /// The attachment's file name.
    let fileName: String

    /// The url where the decrypted attachment is temporarily stored, or `nil` if a file that can't
    /// be previewed hasn't been downloaded yet. For image content, the file is deleted once the
    /// image is loaded into memory and is only written back to this url when the user downloads
    /// the attachment.
    var temporaryUrl: URL?
}
