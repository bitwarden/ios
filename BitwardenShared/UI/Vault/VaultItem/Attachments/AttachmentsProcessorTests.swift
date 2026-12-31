import BitwardenKit
import BitwardenKitMocks
import BitwardenResources
import TestHelpers
import XCTest

@testable import BitwardenShared
@testable import BitwardenSharedMocks

// swiftlint:disable file_length

class AttachmentsProcessorTests: BitwardenTestCase { // swiftlint:disable:this type_body_length
    // MARK: Properties

    var billingRepository: MockBillingRepository!
    var attachmentPreviewHelper: MockAttachmentPreviewHelper!
    var configService: MockConfigService!
    var coordinator: MockCoordinator<VaultItemRoute, VaultItemEvent>!
    var errorReporter: MockErrorReporter!
    var premiumUpgradeHelper: MockPremiumUpgradeHelper!
    var subject: AttachmentsProcessor!
    var vaultRepository: MockVaultRepository!

    // MARK: Setup & Teardown

    override func setUp() {
        super.setUp()

        billingRepository = MockBillingRepository()
        attachmentPreviewHelper = MockAttachmentPreviewHelper()
        attachmentPreviewHelper.isPreviewAvailable = true
        configService = MockConfigService()
        coordinator = MockCoordinator()
        errorReporter = MockErrorReporter()
        premiumUpgradeHelper = MockPremiumUpgradeHelper()
        vaultRepository = MockVaultRepository()

        subject = AttachmentsProcessor(
            attachmentPreviewHelper: attachmentPreviewHelper,
            coordinator: coordinator.asAnyCoordinator(),
            services: ServiceContainer.withMocks(
                billingRepository: billingRepository,
                configService: configService,
                errorReporter: errorReporter,
                vaultRepository: vaultRepository,
            ),
            state: AttachmentsState(),
        )
        subject.premiumUpgradeHelper = premiumUpgradeHelper
    }

    override func tearDown() {
        super.tearDown()

        billingRepository = nil
        attachmentPreviewHelper = nil
        configService = nil
        coordinator = nil
        errorReporter = nil
        premiumUpgradeHelper = nil
        subject = nil
        vaultRepository = nil
    }

    // MARK: Tests

    /// `fileSelectionCompleted()` updates the state with the new file values.
    @MainActor
    func test_fileSelectionCompleted() {
        subject.state.isMobileAttachmentUpdatesEnabled = true
        let data = Data("data".utf8)
        subject.fileSelectionCompleted(fileName: "exampleFile.txt", data: data)
        XCTAssertEqual(subject.state.fileNameWithExtension, "exampleFile.txt")
        XCTAssertEqual(subject.state.fileNameExtension, ".txt")
        XCTAssertEqual(subject.state.fileNameWithoutExtension, "exampleFile")
        XCTAssertEqual(subject.state.fileData, data)
    }

    /// `fileSelectionCompleted()` keeps the file name as chosen, including the extension's case, when the
    /// mobile attachment updates feature flag is disabled.
    @MainActor
    func test_fileSelectionCompleted_featureFlagDisabled() {
        let data = Data("data".utf8)
        subject.fileSelectionCompleted(fileName: "REPORT.PDF", data: data)
        XCTAssertEqual(subject.state.fileNameWithExtension, "REPORT.PDF")
        XCTAssertEqual(subject.state.fileNameExtension, "")
        XCTAssertEqual(subject.state.fileData, data)
    }

    /// `fileSelectionCompleted()` stores an empty extension when the file doesn't have one.
    @MainActor
    func test_fileSelectionCompleted_noExtension() {
        subject.state.isMobileAttachmentUpdatesEnabled = true
        subject.fileSelectionCompleted(fileName: "README", data: Data())
        XCTAssertEqual(subject.state.fileNameExtension, "")
        XCTAssertEqual(subject.state.fileNameWithoutExtension, "README")
    }

    /// `fileSelectionCompleted()` lowercases the file's extension and keeps the rest of the name.
    @MainActor
    func test_fileSelectionCompleted_uppercaseExtension() {
        subject.state.isMobileAttachmentUpdatesEnabled = true
        subject.fileSelectionCompleted(fileName: "REPORT.PDF", data: Data())
        XCTAssertEqual(subject.state.fileNameWithExtension, "REPORT.pdf")
        XCTAssertEqual(subject.state.fileNameExtension, ".pdf")
        XCTAssertEqual(subject.state.fileNameWithoutExtension, "REPORT")
    }

    /// `init` sets whether previews are available from the attachment preview helper, so that the
    /// attachment rows aren't tappable in an app extension.
    @MainActor
    func test_init_isPreviewAvailable() {
        XCTAssertTrue(subject.state.isPreviewAvailable)

        attachmentPreviewHelper.isPreviewAvailable = false
        subject = AttachmentsProcessor(
            attachmentPreviewHelper: attachmentPreviewHelper,
            coordinator: coordinator.asAnyCoordinator(),
            services: ServiceContainer.withMocks(),
            state: AttachmentsState(),
        )

        XCTAssertFalse(subject.state.isPreviewAvailable)
    }

    /// `perform(_:)` with `.appeared` enables the mobile attachment updates when the feature flag is on.
    @MainActor
    func test_perform_appeared_featureFlagEnabled() async {
        configService.featureFlagsBool[.mobileAttachmentUpdates] = true

        await subject.perform(.appeared)

        XCTAssertTrue(subject.state.isMobileAttachmentUpdatesEnabled)
    }

    /// `perform(_:)` with `.appeared` leaves the mobile attachment updates disabled when the feature flag is off.
    @MainActor
    func test_perform_appeared_featureFlagDisabled() async {
        configService.featureFlagsBool[.mobileAttachmentUpdates] = false

        await subject.perform(.appeared)

        XCTAssertFalse(subject.state.isMobileAttachmentUpdatesEnabled)
    }

    /// `perform(_:)` with `.save` saves the attachment and updates the view.
    @MainActor
    func test_perform_save() async throws {
        subject.state.cipher = .fixture()
        subject.fileSelectionCompleted(fileName: "only cool people can see this file.txt", data: Data())
        subject.state.hasPremium = true

        await subject.perform(.save)

        XCTAssertEqual(vaultRepository.saveAttachmentFileName, "only cool people can see this file.txt")
        XCTAssertEqual(subject.state.cipher, .fixture())
        XCTAssertNil(subject.state.fileNameWithoutExtension)
        XCTAssertNil(subject.state.fileData)
        XCTAssertEqual(subject.state.toast, Toast(title: Localizations.attachmentAdded))
    }

    /// `perform(_:)` with `.save` handles any errors.
    @MainActor
    func test_perform_save_error() async throws {
        subject.state.cipher = .fixture()
        subject.fileSelectionCompleted(fileName: "only cool people can see this file.txt", data: Data())
        subject.state.hasPremium = true
        vaultRepository.saveAttachmentResult = .failure(BitwardenTestError.example)

        await subject.perform(.save)

        XCTAssertEqual(coordinator.errorAlertsShown as? [BitwardenTestError], [.example])
        XCTAssertEqual(errorReporter.errors.last as? BitwardenTestError, .example)
    }

    /// `perform(_:)` with `.save` displays an error if the user doesn't have Premium.
    @MainActor
    func test_perform_save_noFile() async throws {
        subject.state.hasPremium = false

        await subject.perform(.save)

        XCTAssertEqual(
            coordinator.alertShown.last,
            .inputValidationAlert(error: .init(message: Localizations.validationFieldRequired(Localizations.file))),
        )
    }

    /// `perform(_:)` with `.save` shows an error if the file name is empty before its extension.
    @MainActor
    func test_perform_save_emptyName() async throws {
        subject.state.isMobileAttachmentUpdatesEnabled = true
        subject.state.cipher = .fixture()
        subject.fileSelectionCompleted(fileName: "report.pdf", data: Data())
        subject.state.hasPremium = true
        subject.receive(.fileNameChanged("  "))

        await subject.perform(.save)

        XCTAssertEqual(
            coordinator.alertShown.last,
            .inputValidationAlert(error: .init(message: Localizations.validationFieldRequired(Localizations.fileName))),
        )
        XCTAssertNil(vaultRepository.saveAttachmentFileName)
    }

    /// `perform(_:)` with `.save` saves the file with the name the user entered and its original extension.
    @MainActor
    func test_perform_save_renamed() async throws {
        subject.state.isMobileAttachmentUpdatesEnabled = true
        subject.state.cipher = .fixture()
        subject.fileSelectionCompleted(fileName: "report.pdf", data: Data())
        subject.state.hasPremium = true
        subject.receive(.fileNameChanged("  quarterly summary "))

        await subject.perform(.save)

        XCTAssertEqual(vaultRepository.saveAttachmentFileName, "quarterly summary.pdf")
    }

    /// `perform(_:)` with `.save` shows the Premium upgrade alert if the user doesn't have Premium.
    @MainActor
    func test_perform_save_noPremium() async throws {
        subject.fileSelectionCompleted(fileName: "only cool people can see this file.txt", data: Data())
        subject.state.hasPremium = false
        billingRepository.isInAppUpgradeAvailableReturnValue = false
        vaultRepository.doesActiveAccountHavePremiumResult = false

        await subject.perform(.save)

        XCTAssertEqual(
            coordinator.alertShown.last,
            .attachmentsUnavailable(isInAppUpgradeAvailable: false, action: {}),
        )
    }

    /// `perform(_:)` with `.save` shows the Premium upgrade alert titled "Explore Premium" if the user
    /// doesn't have Premium and the in-app upgrade is available.
    @MainActor
    func test_perform_save_noPremium_inAppUpgradeAvailable() async throws {
        subject.fileSelectionCompleted(fileName: "only cool people can see this file.txt", data: Data())
        billingRepository.isInAppUpgradeAvailableReturnValue = true
        vaultRepository.doesActiveAccountHavePremiumResult = false

        await subject.perform(.save)

        XCTAssertFalse(subject.state.hasPremium)
        XCTAssertEqual(
            coordinator.alertShown.last,
            .attachmentsUnavailable(isInAppUpgradeAvailable: true, action: {}),
        )
    }

    /// `perform(_:)` with `.save` navigates to Premium upgrade when tapping the upgrade button on the
    /// alert shown to a user who doesn't have Premium.
    @MainActor
    func test_perform_save_noPremium_tapUpgrade() async throws {
        subject.fileSelectionCompleted(fileName: "only cool people can see this file.txt", data: Data())
        billingRepository.isInAppUpgradeAvailableReturnValue = false
        vaultRepository.doesActiveAccountHavePremiumResult = false

        await subject.perform(.save)

        let alert = try XCTUnwrap(coordinator.alertShown.last)
        try await alert.tapAction(title: Localizations.upgradeToPremium)
        XCTAssertTrue(premiumUpgradeHelper.navigateToPremiumUpgradeCalled)
    }

    /// `perform(_:)` with `.save` shows an alert if the file is too large.
    @MainActor
    func test_perform_save_tooLarge() async throws {
        subject.fileSelectionCompleted(
            fileName: "only cool people can see this file.txt",
            data: Data(count: 104_857_601),
        )
        subject.state.hasPremium = true

        await subject.perform(.save)

        XCTAssertEqual(
            coordinator.alertShown.last,
            .defaultAlert(title: Localizations.anErrorHasOccurred, message: Localizations.maxFileSize),
        )
    }

    /// `.receive(_:)` with `.attachmentTapped(_)` delegates to the attachment preview helper
    /// with the attachment and cipher.
    @MainActor
    func test_receive_attachmentTapped() {
        subject.state.cipher = .fixture()

        subject.receive(.attachmentTapped(.fixture()))

        waitFor(attachmentPreviewHelper.showPreviewReceivedArguments != nil)
        XCTAssertEqual(attachmentPreviewHelper.showPreviewReceivedArguments?.attachment, .fixture())
        XCTAssertEqual(attachmentPreviewHelper.showPreviewReceivedArguments?.cipher, subject.state.cipher)
    }

    /// `.receive(_:)` with `.attachmentTapped(_)` passes a closure to the attachment preview helper
    /// that navigates to the Premium upgrade flow.
    @MainActor
    func test_receive_attachmentTapped_navigateToPremiumUpgrade() throws {
        subject.state.cipher = .fixture()

        subject.receive(.attachmentTapped(.fixture()))

        waitFor(attachmentPreviewHelper.showPreviewCalled)
        let handleNavigateToPremiumUpgrade = try XCTUnwrap(
            attachmentPreviewHelper.showPreviewReceivedArguments?.handleNavigateToPremiumUpgrade,
        )

        Task { await handleNavigateToPremiumUpgrade() }

        waitFor(premiumUpgradeHelper.navigateToPremiumUpgradeCalled)
    }

    /// `.receive(_:)` with `.attachmentTapped(_)` doesn't show the preview when previews aren't
    /// available, such as in an app extension.
    @MainActor
    func test_receive_attachmentTapped_previewUnavailable() {
        attachmentPreviewHelper.isPreviewAvailable = false
        subject.state.cipher = .fixture()

        subject.receive(.attachmentTapped(.fixture()))

        XCTAssertFalse(attachmentPreviewHelper.showPreviewCalled)
        XCTAssertTrue(coordinator.routes.isEmpty)
    }

    /// `receive(_:)` with `.chooseFilePressed` navigates to the document browser.
    @MainActor
    func test_receive_chooseFilePressed() async throws {
        subject.receive(.chooseFilePressed)

        let alert = try XCTUnwrap(coordinator.alertShown.last)

        try await alert.tapAction(title: Localizations.browse)
        XCTAssertEqual(coordinator.routes.last, .fileSelection(.file))
        XCTAssertIdentical(coordinator.contexts.last as? FileSelectionDelegate, subject)

        try await alert.tapAction(title: Localizations.camera)
        XCTAssertEqual(coordinator.routes.last, .fileSelection(.camera))
        XCTAssertIdentical(coordinator.contexts.last as? FileSelectionDelegate, subject)

        try await alert.tapAction(title: Localizations.photos)
        XCTAssertEqual(coordinator.routes.last, .fileSelection(.photo))
        XCTAssertIdentical(coordinator.contexts.last as? FileSelectionDelegate, subject)
    }

    /// `receive(_:)` with `.clearURL` clears the URL from the state.
    @MainActor
    func test_receive_clearURL() {
        subject.state.url = .example
        subject.receive(.clearURL)
        XCTAssertNil(subject.state.url)
    }

    /// `.receive(_:)` with `.deletePressed(_)` presents the confirm alert and deletes the attachment.
    @MainActor
    func test_receive_deletePressed() async throws {
        subject.state.cipher = .fixture()

        subject.receive(.deletePressed(.fixture()))

        // Confirm on the alert.
        let confirmAction = try XCTUnwrap(coordinator.alertShown.last?.alertActions.first)
        await confirmAction.handler?(confirmAction, [])

        // Verify the results.
        XCTAssertEqual(coordinator.loadingOverlaysShown.last?.title, Localizations.deleting)
        XCTAssertFalse(coordinator.isLoadingOverlayShowing)
        XCTAssertEqual(vaultRepository.deleteAttachmentId, "1")
        XCTAssertEqual(subject.state.toast, Toast(title: Localizations.attachmentDeleted))
    }

    /// `.receive(_:)` with `.deletePressed(_)` handles any errors.
    @MainActor
    func test_receive_deletePressed_error() async throws {
        subject.state.cipher = .fixture()
        vaultRepository.deleteAttachmentResult = .failure(BitwardenTestError.example)

        subject.receive(.deletePressed(.fixture()))

        // Confirm on the alert.
        let confirmAction = try XCTUnwrap(coordinator.alertShown.last?.alertActions.first)
        await confirmAction.handler?(confirmAction, [])

        // Verify the results.
        XCTAssertEqual(coordinator.errorAlertsShown as? [BitwardenTestError], [.example])
        XCTAssertEqual(errorReporter.errors.last as? BitwardenTestError, .example)
    }

    /// `.receive(_:)` with `.deletePressed(_)` throws an error if either element is missing its id.
    @MainActor
    func test_receive_deletePressed_noIdError() async throws {
        subject.state.cipher = .fixture(id: nil)

        subject.receive(.deletePressed(.fixture(id: nil)))

        // Confirm on the alert.
        let confirmAction = try XCTUnwrap(coordinator.alertShown.last?.alertActions.first)
        await confirmAction.handler?(confirmAction, [])

        // Verify the results.
        XCTAssertEqual(coordinator.errorAlertsShown as? [CipherAPIServiceError], [.updateMissingId])
        XCTAssertEqual(errorReporter.errors.last as? CipherAPIServiceError, .updateMissingId)
    }

    /// `receive(_:)` with `.dismissPressed` dismisses the view.
    @MainActor
    func test_receive_dismissPressed() {
        subject.receive(.dismissPressed)

        XCTAssertEqual(coordinator.routes.last, .dismiss())
    }

    /// `receive(_:)` with `.fileNameChanged` updates the file name and keeps the file's extension.
    @MainActor
    func test_receive_fileNameChanged() {
        subject.state.isMobileAttachmentUpdatesEnabled = true
        subject.fileSelectionCompleted(fileName: "report.pdf", data: Data())

        subject.receive(.fileNameChanged("summary"))
        XCTAssertEqual(subject.state.fileNameWithExtension, "summary.pdf")
        XCTAssertEqual(subject.state.fileNameWithoutExtension, "summary")

        subject.receive(.fileNameChanged(""))
        XCTAssertEqual(subject.state.fileNameWithExtension, ".pdf")
        XCTAssertEqual(subject.state.fileNameWithoutExtension, "")
    }

    /// `receive(_:)` with `.fileNameChanged` does nothing if the mobile attachment updates feature flag is disabled.
    @MainActor
    func test_receive_fileNameChanged_featureFlagDisabled() {
        subject.fileSelectionCompleted(fileName: "report.pdf", data: Data())

        subject.receive(.fileNameChanged("summary"))

        XCTAssertEqual(subject.state.fileNameWithExtension, "report.pdf")
    }

    /// `receive(_:)` with `.fileNameChanged` does nothing if no file has been chosen.
    @MainActor
    func test_receive_fileNameChanged_noFile() {
        subject.state.isMobileAttachmentUpdatesEnabled = true
        subject.receive(.fileNameChanged("summary"))
        XCTAssertNil(subject.state.fileNameWithoutExtension)
    }

    /// `receive(_:)` with `.toastShown` updates the state's toast value.
    @MainActor
    func test_receive_toastShown() {
        let toast = Toast(title: "toast!")
        subject.receive(.toastShown(toast))
        XCTAssertEqual(subject.state.toast, toast)

        subject.receive(.toastShown(nil))
        XCTAssertNil(subject.state.toast)
    }
}
