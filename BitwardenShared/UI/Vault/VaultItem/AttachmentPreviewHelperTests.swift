// swiftlint:disable file_length

import BitwardenKit
import BitwardenKitMocks
import BitwardenResources
import BitwardenSdk
import Foundation
import TestHelpers
import Testing
import UIKit

@testable import BitwardenShared
@testable import BitwardenSharedMocks

// MARK: - AttachmentPreviewHelperTests

@MainActor
struct AttachmentPreviewHelperTests { // swiftlint:disable:this type_body_length
    // MARK: Properties

    let appExtensionDelegate: MockAppExtensionDelegate
    let application: MockApplication
    let billingRepository: MockBillingRepository
    let coordinator: MockCoordinator<VaultItemRoute, VaultItemEvent>
    let errorReporter: MockErrorReporter
    let vaultRepository: MockVaultRepository
    let subject: AttachmentPreviewHelper

    // MARK: Initialization

    init() {
        appExtensionDelegate = MockAppExtensionDelegate()
        application = MockApplication()
        billingRepository = MockBillingRepository()
        billingRepository.isInAppUpgradeAvailableReturnValue = false
        coordinator = MockCoordinator<VaultItemRoute, VaultItemEvent>()
        errorReporter = MockErrorReporter()
        vaultRepository = MockVaultRepository()
        subject = DefaultAttachmentPreviewHelper(
            appExtensionDelegate: appExtensionDelegate,
            coordinator: coordinator.asAnyCoordinator(),
            services: ServiceContainer.withMocks(
                application: application,
                billingRepository: billingRepository,
                errorReporter: errorReporter,
                vaultRepository: vaultRepository,
            ),
        )
    }

    // MARK: Tests

    /// `isPreviewAvailable` is `false` in an app extension, where decoding a large image could exceed the
    /// extension's memory limit.
    @Test
    func isPreviewAvailable_appExtension() {
        appExtensionDelegate.isInAppExtension = true

        #expect(!makeSubject().isPreviewAvailable)
    }

    /// `isPreviewAvailable` is `true` in the main app.
    @Test
    func isPreviewAvailable_mainApp() {
        appExtensionDelegate.isInAppExtension = false

        #expect(makeSubject().isPreviewAvailable)
    }

    /// `showPreview(for:cipher:)` navigates to the preview screen with `.fileTooLarge` content for a
    /// large image without downloading it or asking for confirmation. The file is only downloaded if
    /// the user asks for it.
    @Test
    func showPreview_largeImage_fileTooLarge() async throws {
        let attachment = AttachmentView.fixture(fileName: "photo.png", size: "11000000", sizeName: "big")
        let cipher = CipherView.loginFixture()

        await subject.showPreview(for: attachment, cipher: cipher) {}

        #expect(coordinator.alertShown.isEmpty)
        #expect(vaultRepository.downloadAttachmentAttachment == nil)
        guard case let .attachmentPreview(state) = coordinator.routes.last else {
            Issue.record("Expected a navigation to .attachmentPreview")
            return
        }

        #expect(state.attachment == attachment)
        #expect(state.cipher == cipher)
        #expect(state.content == .fileTooLarge)
        #expect(state.temporaryUrl == nil)
    }

    /// `showPreview(for:cipher:)` navigates to the preview screen with `.fileTooLarge` content for a
    /// large image that has no size name, without downloading it.
    @Test
    func showPreview_largeImage_withoutSizeName_fileTooLarge() async throws {
        let attachment = AttachmentView.fixture(fileName: "photo.png", size: "11000000", sizeName: nil)
        let cipher = CipherView.loginFixture()

        await subject.showPreview(for: attachment, cipher: cipher) {}

        #expect(vaultRepository.downloadAttachmentAttachment == nil)
        guard case let .attachmentPreview(state) = coordinator.routes.last else {
            Issue.record("Expected a navigation to .attachmentPreview")
            return
        }
        #expect(state.content == .fileTooLarge)
    }

    /// `showPreview(for:cipher:)` skips the confirmation alert for small attachments.
    @Test
    func showPreview_smallFile() async throws {
        let attachment = AttachmentView.fixture(fileName: "photo.png", size: "10", sizeName: "small")
        let cipher = CipherView.loginFixture()
        vaultRepository.downloadAttachmentResult = try .success(writeTemporaryImage())

        await subject.showPreview(for: attachment, cipher: cipher) {}

        #expect(coordinator.alertShown.isEmpty)
        #expect(vaultRepository.downloadAttachmentAttachment == attachment)
    }

    /// `showPreview(for:cipher:)` navigates to the preview screen with `.image(data)` content when
    /// the attachment is an image that decodes successfully.
    @Test
    func showPreview_image_success() async throws {
        let attachment = AttachmentView.fixture(fileName: "photo.png", size: "10", sizeName: "small")
        let cipher = CipherView.loginFixture()
        let temporaryUrl = try writeTemporaryImage()
        vaultRepository.downloadAttachmentResult = .success(temporaryUrl)

        await subject.showPreview(for: attachment, cipher: cipher) {}

        guard case let .attachmentPreview(state) = coordinator.routes.last else {
            Issue.record("Expected a navigation to .attachmentPreview")
            return
        }
        guard case let .image(data) = state.content else {
            Issue.record("Expected .image content")
            return
        }
        #expect(!data.isEmpty)
        #expect(state.attachment == attachment)
        #expect(state.temporaryUrl == temporaryUrl)
        #expect(!FileManager.default.fileExists(atPath: temporaryUrl.path))
        #expect(!coordinator.isLoadingOverlayShowing)
        #expect(coordinator.loadingOverlaysShown.last?.title == Localizations.openingPreview)
    }

    /// `showPreview(for:cipher:)` navigates to the preview screen with `.fileError` content when
    /// the downloaded image data can't be decoded.
    @Test
    func showPreview_image_corruptData() async throws {
        let attachment = AttachmentView.fixture(fileName: "photo.png", size: "10", sizeName: "small")
        let cipher = CipherView.loginFixture()
        let temporaryUrl = try writeTemporaryFile(data: Data("not an image".utf8))
        vaultRepository.downloadAttachmentResult = .success(temporaryUrl)

        await subject.showPreview(for: attachment, cipher: cipher) {}

        guard case let .attachmentPreview(state) = coordinator.routes.last else {
            Issue.record("Expected a navigation to .attachmentPreview")
            return
        }
        #expect(state.content == .fileError)
        #expect(FileManager.default.fileExists(atPath: temporaryUrl.path))
    }

    /// `showPreview(for:cipher:)` navigates to the preview screen with `.animatedImage(data)`
    /// content when the attachment is a GIF with multiple frames.
    @Test
    func showPreview_gif_animated() async throws {
        let attachment = AttachmentView.fixture(fileName: "cat.gif", size: "10", sizeName: "small")
        let cipher = CipherView.loginFixture()
        let temporaryUrl = try writeTemporaryGif(frameCount: 3)
        vaultRepository.downloadAttachmentResult = .success(temporaryUrl)

        await subject.showPreview(for: attachment, cipher: cipher) {}

        guard case let .attachmentPreview(state) = coordinator.routes.last else {
            Issue.record("Expected a navigation to .attachmentPreview")
            return
        }
        guard case let .animatedImage(data) = state.content else {
            Issue.record("Expected .animatedImage content")
            return
        }
        #expect(!data.isEmpty)
        #expect(!FileManager.default.fileExists(atPath: temporaryUrl.path))
    }

    /// `showPreview(for:cipher:)` navigates to the preview screen with `.image(data)` content when
    /// the attachment is a GIF with a single frame.
    @Test
    func showPreview_gif_singleFrame() async throws {
        let attachment = AttachmentView.fixture(fileName: "cat.gif", size: "10", sizeName: "small")
        let cipher = CipherView.loginFixture()
        vaultRepository.downloadAttachmentResult = try .success(writeTemporaryGif(frameCount: 1))

        await subject.showPreview(for: attachment, cipher: cipher) {}

        guard case let .attachmentPreview(state) = coordinator.routes.last else {
            Issue.record("Expected a navigation to .attachmentPreview")
            return
        }
        guard case .image = state.content else {
            Issue.record("Expected .image content")
            return
        }
    }

    /// `showPreview(for:cipher:)` navigates to the preview screen with `.image(data)` content for
    /// multi-frame data when the attachment doesn't have a GIF extension.
    @Test
    func showPreview_animatedData_nonGifExtension() async throws {
        let attachment = AttachmentView.fixture(fileName: "cat.png", size: "10", sizeName: "small")
        let cipher = CipherView.loginFixture()
        vaultRepository.downloadAttachmentResult = try .success(writeTemporaryGif(frameCount: 3))

        await subject.showPreview(for: attachment, cipher: cipher) {}

        guard case let .attachmentPreview(state) = coordinator.routes.last else {
            Issue.record("Expected a navigation to .attachmentPreview")
            return
        }
        guard case .image = state.content else {
            Issue.record("Expected .image content")
            return
        }
    }

    /// `showPreview(for:cipher:)` navigates to the preview screen with `.image(data)` content for
    /// the supported WebP and HEIC/HEIF formats, and deletes the temporary file.
    @Test(arguments: [
        ("photo.webp", Data.testWebP),
        ("photo.heic", Data.testHeic),
        ("photo.heif", Data.testHeic),
        ("photo.HEIC", Data.testHeic),
    ])
    func showPreview_image_webpAndHeic(fileName: String, data: Data) async throws {
        let attachment = AttachmentView.fixture(fileName: fileName, size: "10", sizeName: "small")
        let cipher = CipherView.loginFixture()
        let temporaryUrl = try writeTemporaryFile(data: data)
        vaultRepository.downloadAttachmentResult = .success(temporaryUrl)

        await subject.showPreview(for: attachment, cipher: cipher) {}

        guard case let .attachmentPreview(state) = coordinator.routes.last else {
            Issue.record("Expected a navigation to .attachmentPreview")
            return
        }
        #expect(state.content == .image(data))
        #expect(!FileManager.default.fileExists(atPath: temporaryUrl.path))
    }

    /// `showPreview(for:cipher:)` navigates to the preview screen with `.unsupportedFileType`
    /// content for a non-image attachment without downloading it, so that the file is only
    /// downloaded if the user asks for it.
    @Test
    func showPreview_nonImage() async throws {
        let attachment = AttachmentView.fixture(fileName: "statement.pdf", size: "10", sizeName: "small")
        let cipher = CipherView.loginFixture()

        await subject.showPreview(for: attachment, cipher: cipher) {}

        guard case let .attachmentPreview(state) = coordinator.routes.last else {
            Issue.record("Expected a navigation to .attachmentPreview")
            return
        }
        #expect(state.attachment == attachment)
        #expect(state.cipher == cipher)
        #expect(state.content == .unsupportedFileType(fileExtension: "pdf"))
        #expect(state.temporaryUrl == nil)
        #expect(vaultRepository.downloadAttachmentAttachment == nil)
        #expect(coordinator.loadingOverlaysShown.isEmpty)
    }

    /// `showPreview(for:cipher:handleNavigateToPremiumUpgrade:)` shows the Premium-required alert for a
    /// non-image attachment when the active account lacks Premium, rather than the unsupported state.
    @Test
    func showPreview_nonImage_noPremium() async throws {
        vaultRepository.doesActiveAccountHavePremiumResult = false
        let attachment = AttachmentView.fixture(fileName: "statement.pdf", size: "10", sizeName: "small")
        let cipher = CipherView.loginFixture()

        await subject.showPreview(for: attachment, cipher: cipher) {}

        #expect(
            coordinator.alertShown.last == .attachmentPreviewUnavailable(isInAppUpgradeAvailable: false, action: {}),
        )
        #expect(coordinator.routes.isEmpty)
        #expect(vaultRepository.downloadAttachmentAttachment == nil)
    }

    /// `showPreview(for:cipher:handleNavigateToPremiumUpgrade:)` downloads and previews the attachment of
    /// an organization-owned item even if the active account lacks Premium.
    @Test
    func showPreview_organizationItem_noPremium() async throws {
        vaultRepository.doesActiveAccountHavePremiumResult = false
        let attachment = AttachmentView.fixture(fileName: "photo.webp", size: "10", sizeName: "small")
        let cipher = CipherView.loginFixture(organizationId: "org-1")
        vaultRepository.downloadAttachmentResult = try .success(writeTemporaryFile(data: .testWebP))

        await subject.showPreview(for: attachment, cipher: cipher) {}

        guard case let .attachmentPreview(state) = coordinator.routes.last else {
            Issue.record("Expected a navigation to .attachmentPreview")
            return
        }
        #expect(state.content == .image(.testWebP))
        #expect(coordinator.alertShown.isEmpty)
        #expect(vaultRepository.downloadAttachmentAttachment == attachment)
    }

    /// `showPreview(for:cipher:)` doesn't ask for confirmation before showing a large non-image
    /// attachment, since it isn't downloaded when it's previewed.
    @Test
    func showPreview_nonImage_largeFile() async throws {
        let attachment = AttachmentView.fixture(fileName: "archive.zip", size: "11000000", sizeName: "big")
        let cipher = CipherView.loginFixture()

        await subject.showPreview(for: attachment, cipher: cipher) {}

        #expect(coordinator.alertShown.isEmpty)
        #expect(vaultRepository.downloadAttachmentAttachment == nil)
        guard case let .attachmentPreview(state) = coordinator.routes.last else {
            Issue.record("Expected a navigation to .attachmentPreview")
            return
        }
        #expect(state.content == .unsupportedFileType(fileExtension: "zip"))
    }

    /// `showPreview(for:cipher:)` navigates to the preview screen with `.unsupportedFileType`
    /// content, carrying the file's extension, for common non-image file types of any size
    /// without downloading them. A file name without an extension has an empty file extension.
    @Test(arguments: [
        ("statement.pdf", "10", "pdf"),
        ("clip.mp4", "10", "mp4"),
        ("clip.mp4", "52428800", "mp4"),
        ("clip.MP4", "10", "MP4"),
        ("song.mp3", "10", "mp3"),
        ("notes.txt", "10", "txt"),
        ("README", "10", ""),
    ])
    func showPreview_nonImage_fileExtensions(fileName: String, size: String, fileExtension: String) async throws {
        let attachment = AttachmentView.fixture(fileName: fileName, size: size, sizeName: "size")
        let cipher = CipherView.loginFixture()

        await subject.showPreview(for: attachment, cipher: cipher) {}

        #expect(coordinator.alertShown.isEmpty)
        #expect(vaultRepository.downloadAttachmentAttachment == nil)
        guard case let .attachmentPreview(state) = coordinator.routes.last else {
            Issue.record("Expected a navigation to .attachmentPreview")
            return
        }
        #expect(state.content == .unsupportedFileType(fileExtension: fileExtension))
        #expect(state.temporaryUrl == nil)
    }

    /// `showPreview(for:cipher:)` shows the existing blocking alert and doesn't navigate when the
    /// download returns no url.
    @Test
    func showPreview_download_nilUrl() async throws {
        let attachment = AttachmentView.fixture(fileName: "photo.png", size: "10", sizeName: "small")
        let cipher = CipherView.loginFixture()
        vaultRepository.downloadAttachmentResult = .success(nil)

        await subject.showPreview(for: attachment, cipher: cipher) {}

        #expect(coordinator.alertShown.last == .defaultAlert(title: Localizations.unableToDownloadFile))
        #expect(coordinator.routes.isEmpty)
    }

    /// `showPreview(for:cipher:)` shows the existing blocking alert and doesn't navigate when the
    /// download throws.
    @Test
    func showPreview_download_error() async throws {
        let attachment = AttachmentView.fixture(fileName: "photo.png", size: "10", sizeName: "small")
        let cipher = CipherView.loginFixture()
        vaultRepository.downloadAttachmentResult = .failure(BitwardenTestError.example)

        await subject.showPreview(for: attachment, cipher: cipher) {}

        #expect(coordinator.alertShown.last == .defaultAlert(title: Localizations.unableToDownloadFile))
        #expect(coordinator.routes.isEmpty)
        #expect(errorReporter.errors as? [BitwardenTestError] == [.example])
    }

    /// `showPreview(for:cipher:)` deletes the file and doesn't navigate if the app is in the background when
    /// the download finishes.
    @Test
    func showPreview_download_appInBackground() async throws {
        let attachment = AttachmentView.fixture(fileName: "photo.png", size: "10", sizeName: "small")
        let temporaryUrl = try writeTemporaryImage()
        defer { try? FileManager.default.removeItem(at: temporaryUrl) }
        application.applicationState = .background
        vaultRepository.downloadAttachmentResult = .success(temporaryUrl)

        await subject.showPreview(for: attachment, cipher: .loginFixture()) {}

        #expect(vaultRepository.removeTemporaryDownloadUrls == [temporaryUrl])
        #expect(coordinator.routes.isEmpty)
        #expect(coordinator.alertShown.isEmpty)
        #expect(!coordinator.isLoadingOverlayShowing)
    }

    /// `showPreview(for:cipher:)` doesn't show or log an error if the download is cancelled because the
    /// active account changed.
    @Test
    func showPreview_download_cancelled() async {
        let attachment = AttachmentView.fixture(fileName: "photo.png", size: "10", sizeName: "small")
        vaultRepository.downloadAttachmentResult = .failure(CancellationError())

        await subject.showPreview(for: attachment, cipher: .loginFixture()) {}

        #expect(coordinator.routes.isEmpty)
        #expect(coordinator.alertShown.isEmpty)
        #expect(!coordinator.isLoadingOverlayShowing)
        #expect(errorReporter.errors.isEmpty)
    }

    // MARK: Private Methods

    /// Creates a new helper with the current app extension delegate, since whether previews are
    /// available is determined when the helper is created.
    private func makeSubject() -> AttachmentPreviewHelper {
        DefaultAttachmentPreviewHelper(
            appExtensionDelegate: appExtensionDelegate,
            coordinator: coordinator.asAnyCoordinator(),
            services: ServiceContainer.withMocks(
                application: application,
                billingRepository: billingRepository,
                errorReporter: errorReporter,
                vaultRepository: vaultRepository,
            ),
        )
    }

    /// Writes the given data to a temporary file and returns its url.
    private func writeTemporaryFile(data: Data) throws -> URL {
        let url = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try data.write(to: url)
        return url
    }

    /// Writes a GIF with the given number of frames to a temporary file and returns its url.
    private func writeTemporaryGif(frameCount: Int) throws -> URL {
        let data = try #require(Data.testGif(frameCount: frameCount))
        return try writeTemporaryFile(data: data)
    }

    /// Writes valid image data to a temporary file and returns its url.
    private func writeTemporaryImage() throws -> URL {
        let data = try #require(UIImage(systemName: "photo")?.pngData())
        return try writeTemporaryFile(data: data)
    }
}
