import BitwardenKit
import Foundation

extension FileManager {
    /// Returns a new URL for saving a downloaded attachment for a user. Each download is saved in its own
    /// directory, named with a new UUID, so that attachments with the same file name don't replace each
    /// other, and the attachment's file name can only refer to a file in a directory created for it.
    ///
    /// - Parameters:
    ///   - fileName: The file name to save the attachment with. It must be a single path component.
    ///   - userId: The user ID of the user that downloaded the attachment.
    /// - Returns: A new URL for saving the downloaded attachment.
    ///
    func attachmentDownloadUrl(fileName: String, userId: String) -> URL {
        attachmentsUrl(for: userId)
            .appendingPathComponent(UUID().uuidString, isDirectory: true)
            .appendingPathComponent(fileName, isDirectory: false)
    }

    /// Returns a URL for saving attachments for a user.
    ///
    /// - Parameter userId: The user ID of the user that downloaded the attachments.
    /// - Returns: A URL for saving attachments for a user.
    ///
    func attachmentsUrl(for userId: String) -> URL {
        attachmentsRootUrl().appendingPathComponent(userId, isDirectory: true)
    }

    /// Returns a URL for an exported vault directory.
    ///
    /// - Returns: A URL for storing a vault export file.
    ///
    func exportedVaultURL() throws -> URL {
        try url(
            for: .applicationSupportDirectory,
            in: .userDomainMask,
            appropriateFor: nil,
            create: true,
        )
        .appendingPathComponent("Exports", isDirectory: true)
    }

    /// Deletes the attachments downloaded by all users, including any left behind by older versions of
    /// the app that stored them in the application support directory.
    ///
    /// - Throws: An error if any of the attachments could not be deleted. The remaining attachments are
    ///   still deleted.
    ///
    func removeAllAttachments() throws {
        try removeAllAttachments(
            rootUrl: attachmentsRootUrl(),
            applicationSupportUrl: url(
                for: .applicationSupportDirectory,
                in: .userDomainMask,
                appropriateFor: nil,
                create: false,
            ),
        )
    }

    /// Deletes the attachments downloaded by all users from the given locations.
    ///
    /// - Parameters:
    ///   - rootUrl: The directory that holds the attachments for all users.
    ///   - applicationSupportUrl: The application support directory, which may hold legacy attachments.
    /// - Throws: An error if any of the attachments could not be deleted. The remaining attachments are
    ///   still deleted.
    ///
    func removeAllAttachments(rootUrl: URL, applicationSupportUrl: URL) throws {
        var firstError: Error?
        do {
            try removeItems(at: [rootUrl])
        } catch {
            firstError = error
        }

        do {
            try removeLegacyAttachments(applicationSupportUrl: applicationSupportUrl)
        } catch {
            firstError = firstError ?? error
        }

        if let firstError {
            throw firstError
        }
    }

    /// Deletes the attachments downloaded by a user, if there are any.
    ///
    /// - Parameter userId: The user ID of the user whose attachments should be deleted.
    /// - Throws: An error if the attachments could not be deleted.
    ///
    func removeAttachments(for userId: String) throws {
        try removeItems(at: [attachmentsUrl(for: userId)])
    }

    /// Deletes a downloaded file, if it exists. A downloaded attachment is deleted along with the directory
    /// it was saved in, even if the attachment itself was already deleted. Any other file is deleted on
    /// its own.
    ///
    /// - Parameter url: The url of the downloaded file.
    /// - Throws: An error if the file could not be deleted.
    ///
    func removeDownloadedFile(at url: URL) throws {
        try removeItems(at: [attachmentDownloadDirectoryUrl(containing: url) ?? url])
    }

    /// Deletes the attachments that older versions of the app stored in the application support
    /// directory, in `<userId>/Attachments` for each user.
    ///
    /// - Parameter applicationSupportUrl: The application support directory.
    /// - Throws: An error if any of the attachments could not be deleted. The remaining attachments are
    ///   still deleted.
    ///
    func removeLegacyAttachments(applicationSupportUrl: URL) throws {
        guard fileExists(atPath: applicationSupportUrl.path) else { return }
        let userDirectories = try contentsOfDirectory(
            at: applicationSupportUrl,
            includingPropertiesForKeys: nil,
            options: [.skipsHiddenFiles],
        )
        try removeItems(at: userDirectories.map { userDirectory in
            userDirectory.appendingPathComponent(Constants.attachmentsDirectoryName, isDirectory: true)
        })
    }

    /// Returns the directory that a downloaded attachment was saved in, if the url is an attachment saved
    /// at a url from `attachmentDownloadUrl(fileName:userId:)`.
    ///
    /// - Parameter url: The url of a downloaded file.
    /// - Returns: The directory that the attachment was saved in, or `nil` if the url isn't a downloaded
    ///   attachment.
    ///
    private func attachmentDownloadDirectoryUrl(containing url: URL) -> URL? {
        // A downloaded attachment is saved at `<attachments root>/<user ID>/<UUID>/<file name>`.
        let directoryUrl = url.deletingLastPathComponent()
        let rootUrl = directoryUrl.deletingLastPathComponent().deletingLastPathComponent()
        guard UUID(uuidString: directoryUrl.lastPathComponent) != nil,
              rootUrl.standardizedFileURL.path == attachmentsRootUrl().standardizedFileURL.path
        else { return nil }
        return directoryUrl
    }

    /// Returns the URL of the directory that holds the attachments downloaded by all users. Attachments
    /// are decrypted into the temporary directory so that the system can clear them.
    ///
    /// - Returns: The URL of the directory that holds the attachments for all users.
    ///
    private func attachmentsRootUrl() -> URL {
        temporaryDirectory.appendingPathComponent(Constants.attachmentsDirectoryName, isDirectory: true)
    }

    /// Deletes the items at the given urls that exist. Every item is attempted, even if an earlier one
    /// fails, so that one item that can't be deleted doesn't leave the others behind. The first error is
    /// thrown once all of the items have been attempted.
    ///
    /// - Parameter urls: The urls of the items to delete.
    /// - Throws: The first error that occurred while deleting an item.
    ///
    private func removeItems(at urls: [URL]) throws {
        var firstError: Error?
        for url in urls where fileExists(atPath: url.path) {
            do {
                try removeItem(at: url)
            } catch {
                firstError = firstError ?? error
            }
        }

        if let firstError {
            throw firstError
        }
    }
}
