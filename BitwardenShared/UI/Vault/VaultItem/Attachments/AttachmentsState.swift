import BitwardenKit
@preconcurrency import BitwardenSdk
import Foundation

// MARK: - AttachmentsState

/// An object that defines the current state of a `AttachmentsView`.
///
struct AttachmentsState: Equatable, Sendable {
    /// The cipher.
    var cipher: CipherView?

    /// The data for the selected file.
    var fileData: Data?

    /// The selected file's extension, including the leading period, or an empty string if it has none.
    /// This can't be changed by the user when renaming the file.
    var fileNameExtension = ""

    /// The name the attachment is saved with, including its extension, or `nil` if no file is selected.
    var fileNameWithExtension: String? {
        fileNameWithoutExtension.map { name in
            name.trimmingCharacters(in: .whitespacesAndNewlines) + fileNameExtension
        }
    }

    /// The name of the selected file without its extension, or `nil` if no file is selected. This is the
    /// part of the file name the user can edit.
    var fileNameWithoutExtension: String?

    /// Whether the user has access to Premium features.
    var hasPremium = false

    /// Whether the mobile attachment updates feature flag is enabled, which allows the user to rename
    /// the chosen file before it's uploaded.
    var isMobileAttachmentUpdatesEnabled = false

    /// Whether tapping an attachment opens its preview. Previews aren't available in app extensions,
    /// so the attachment rows aren't tappable there.
    var isPreviewAvailable = true

    /// A toast message to show in the view.
    var toast: Toast?

    /// The URL to open in the device's web browser.
    var url: URL?
}
