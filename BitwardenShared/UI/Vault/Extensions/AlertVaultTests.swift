import BitwardenKit
import BitwardenResources
import BitwardenSdk
import XCTest

@testable import BitwardenShared

class AlertVaultTests: BitwardenTestCase { // swiftlint:disable:this type_body_length
    /// `archiveUnavailable(isInAppUpgradeAvailable:action:)` returns an `Alert` notifying the user that
    /// archiving is unavailable and requires Premium.
    func test_archiveUnavailable() async throws {
        var called = false
        let subject = Alert.archiveUnavailable(isInAppUpgradeAvailable: false) { called = true }

        XCTAssertEqual(subject.title, Localizations.premiumSubscriptionRequired)
        XCTAssertEqual(subject.message, Localizations.archivingItemsIsAPremiumFeatureDescriptionLong)
        XCTAssertEqual(subject.alertActions.count, 2)
        XCTAssertEqual(subject.alertActions[0].title, Localizations.upgradeToPremium)
        XCTAssertEqual(subject.alertActions[0].style, .default)
        XCTAssertEqual(subject.alertActions[1].title, Localizations.cancel)
        XCTAssertEqual(subject.alertActions[1].style, .cancel)

        let preferredAction = try XCTUnwrap(subject.preferredAction)
        XCTAssertTrue(preferredAction === subject.alertActions[0])

        try await subject.tapAction(title: Localizations.upgradeToPremium)
        XCTAssertTrue(called)
    }

    /// `archiveUnavailable(isInAppUpgradeAvailable:action:)` doesn't call the action when cancel is tapped.
    func test_archiveUnavailable_cancel() async throws {
        var called = false
        let subject = Alert.archiveUnavailable(isInAppUpgradeAvailable: false) { called = true }

        try await subject.tapCancel()
        XCTAssertFalse(called)
    }

    /// `archiveUnavailable(isInAppUpgradeAvailable:action:)` titles the upgrade action "Explore Premium"
    /// and calls the action when the in-app upgrade is available.
    func test_archiveUnavailable_inAppUpgradeAvailable() async throws {
        var called = false
        let subject = Alert.archiveUnavailable(isInAppUpgradeAvailable: true) { called = true }

        XCTAssertEqual(subject.alertActions.count, 2)
        XCTAssertEqual(subject.alertActions[0].title, Localizations.explorePremium)
        XCTAssertEqual(subject.alertActions[0].style, .default)
        XCTAssertEqual(subject.alertActions[1].title, Localizations.cancel)

        let preferredAction = try XCTUnwrap(subject.preferredAction)
        XCTAssertTrue(preferredAction === subject.alertActions[0])

        try await subject.tapAction(title: Localizations.explorePremium)
        XCTAssertTrue(called)
    }

    /// `attachmentPreviewUnavailable(isInAppUpgradeAvailable:action:)` returns an `Alert` notifying the
    /// user that previewing or downloading an attachment is unavailable and requires Premium.
    func test_attachmentPreviewUnavailable() async throws {
        var called = false
        let subject = Alert.attachmentPreviewUnavailable(isInAppUpgradeAvailable: false) { called = true }

        XCTAssertEqual(subject.title, Localizations.premiumSubscriptionRequired)
        XCTAssertEqual(
            subject.message,
            Localizations.attachmentsAreAPremiumFeatureDescriptionLong,
        )
        XCTAssertEqual(subject.alertActions.count, 2)
        XCTAssertEqual(subject.alertActions[0].title, Localizations.upgradeToPremium)
        XCTAssertEqual(subject.alertActions[0].style, .default)
        XCTAssertEqual(subject.alertActions[1].title, Localizations.cancel)
        XCTAssertEqual(subject.alertActions[1].style, .cancel)

        let preferredAction = try XCTUnwrap(subject.preferredAction)
        XCTAssertTrue(preferredAction === subject.alertActions[0])

        try await subject.tapAction(title: Localizations.upgradeToPremium)
        XCTAssertTrue(called)
    }

    /// `attachmentPreviewUnavailable(isInAppUpgradeAvailable:action:)` doesn't call the action when
    /// cancel is tapped.
    func test_attachmentPreviewUnavailable_cancel() async throws {
        var called = false
        let subject = Alert.attachmentPreviewUnavailable(isInAppUpgradeAvailable: false) { called = true }

        try await subject.tapCancel()
        XCTAssertFalse(called)
    }

    /// `attachmentPreviewUnavailable(isInAppUpgradeAvailable:action:)` titles the upgrade action
    /// "Explore Premium" and calls the action when the in-app upgrade is available.
    func test_attachmentPreviewUnavailable_inAppUpgradeAvailable() async throws {
        var called = false
        let subject = Alert.attachmentPreviewUnavailable(isInAppUpgradeAvailable: true) { called = true }

        XCTAssertEqual(subject.alertActions.count, 2)
        XCTAssertEqual(subject.alertActions[0].title, Localizations.explorePremium)
        XCTAssertEqual(subject.alertActions[0].style, .default)
        XCTAssertEqual(subject.alertActions[1].title, Localizations.cancel)

        let preferredAction = try XCTUnwrap(subject.preferredAction)
        XCTAssertTrue(preferredAction === subject.alertActions[0])

        try await subject.tapAction(title: Localizations.explorePremium)
        XCTAssertTrue(called)
    }

    /// `attachmentsUnavailable(isInAppUpgradeAvailable:action:)` returns an `Alert` notifying the user that
    /// attachments are unavailable and require Premium.
    func test_attachmentsUnavailable() async throws {
        var called = false
        let subject = Alert.attachmentsUnavailable(isInAppUpgradeAvailable: false) { called = true }

        XCTAssertEqual(subject.title, Localizations.premiumSubscriptionRequired)
        XCTAssertEqual(subject.message, Localizations.addingAttachmentsIsAPremiumFeatureDescriptionLong)
        XCTAssertEqual(subject.alertActions.count, 2)
        XCTAssertEqual(subject.alertActions[0].title, Localizations.upgradeToPremium)
        XCTAssertEqual(subject.alertActions[0].style, .default)
        XCTAssertEqual(subject.alertActions[1].title, Localizations.cancel)
        XCTAssertEqual(subject.alertActions[1].style, .cancel)

        let preferredAction = try XCTUnwrap(subject.preferredAction)
        XCTAssertTrue(preferredAction === subject.alertActions[0])

        try await subject.tapAction(title: Localizations.upgradeToPremium)
        XCTAssertTrue(called)
    }

    /// `attachmentsUnavailable(isInAppUpgradeAvailable:action:)` doesn't call the action when cancel is tapped.
    func test_attachmentsUnavailable_cancel() async throws {
        var called = false
        let subject = Alert.attachmentsUnavailable(isInAppUpgradeAvailable: false) { called = true }

        try await subject.tapCancel()
        XCTAssertFalse(called)
    }

    /// `attachmentsUnavailable(isInAppUpgradeAvailable:action:)` titles the upgrade action "Explore Premium"
    /// and calls the action when the in-app upgrade is available.
    func test_attachmentsUnavailable_inAppUpgradeAvailable() async throws {
        var called = false
        let subject = Alert.attachmentsUnavailable(isInAppUpgradeAvailable: true) { called = true }

        XCTAssertEqual(subject.alertActions.count, 2)
        XCTAssertEqual(subject.alertActions[0].title, Localizations.explorePremium)
        XCTAssertEqual(subject.alertActions[0].style, .default)
        XCTAssertEqual(subject.alertActions[1].title, Localizations.cancel)

        let preferredAction = try XCTUnwrap(subject.preferredAction)
        XCTAssertTrue(preferredAction === subject.alertActions[0])

        try await subject.tapAction(title: Localizations.explorePremium)
        XCTAssertTrue(called)
    }

    /// `cipherDecryptionFailure()` returns an `Alert` to notify the user that an item in their
    /// vault was unable to be decrypted for when a cipher which failed to decrypt is tapped.
    func test_cipherDecryptionFailure() async throws {
        var copyString: String?
        let subject = Alert.cipherDecryptionFailure(cipherIds: ["123abc"]) { copyString = $0 }

        XCTAssertEqual(subject.title, Localizations.decryptionError)
        XCTAssertEqual(
            subject.message,
            Localizations.bitwardenCouldNotDecryptThisVaultItemDescriptionLong,
        )
        XCTAssertEqual(subject.alertActions.count, 2)
        XCTAssertEqual(subject.alertActions[0].title, Localizations.copyErrorReport)
        XCTAssertEqual(subject.alertActions[0].style, .default)
        XCTAssertEqual(subject.alertActions[1].title, Localizations.close)
        XCTAssertEqual(subject.alertActions[1].style, .cancel)

        try await subject.tapAction(title: Localizations.copyErrorReport)
        XCTAssertEqual(
            copyString,
            """
            \(Localizations.decryptionError)
            \(Localizations.bitwardenCouldNotDecryptThisVaultItemDescriptionLong)

            123abc
            """,
        )
    }

    /// `cipherDecryptionFailure()` returns an `Alert` to notify the user that an item in their
    /// vault was unable to be decrypted.
    func test_cipherDecryptionFailure_isFromCipherTypeFalse() async throws {
        var copyString: String?
        let subject = Alert.cipherDecryptionFailure(
            cipherIds: ["123abc"],
            isFromCipherTap: false,
        ) { stringToCopy in
            copyString = stringToCopy
        }

        XCTAssertEqual(subject.title, Localizations.decryptionError)
        XCTAssertEqual(
            subject.message,
            Localizations.bitwardenCouldNotDecryptXVaultItemsDescriptionLong(1),
        )
        XCTAssertEqual(subject.alertActions.count, 2)
        XCTAssertEqual(subject.alertActions[0].title, Localizations.copyErrorReport)
        XCTAssertEqual(subject.alertActions[0].style, .default)
        XCTAssertEqual(subject.alertActions[1].title, Localizations.close)
        XCTAssertEqual(subject.alertActions[1].style, .cancel)

        try await subject.tapAction(title: Localizations.copyErrorReport)
        XCTAssertEqual(
            copyString,
            """
            \(Localizations.decryptionError)
            \(Localizations.bitwardenCouldNotDecryptXVaultItemsDescriptionLong(1))

            123abc
            """,
        )
    }

    /// `cipherDecryptionFailure()` returns an `Alert` to notify the user that multiple items in
    /// their vault were unable to be decrypted.
    func test_cipherDecryptionFailure_isFromCipherTypeFalse_multipleIds() async throws {
        var copyString: String?
        let subject = Alert.cipherDecryptionFailure(
            cipherIds: ["123abc", "789xyz"],
            isFromCipherTap: false,
        ) { stringToCopy in
            copyString = stringToCopy
        }

        XCTAssertEqual(subject.title, Localizations.decryptionError)
        XCTAssertEqual(
            subject.message,
            Localizations.bitwardenCouldNotDecryptXVaultItemsDescriptionLong(2),
        )
        XCTAssertEqual(subject.alertActions.count, 2)
        XCTAssertEqual(subject.alertActions[0].title, Localizations.copyErrorReport)
        XCTAssertEqual(subject.alertActions[0].style, .default)
        XCTAssertEqual(subject.alertActions[1].title, Localizations.close)
        XCTAssertEqual(subject.alertActions[1].style, .cancel)

        try await subject.tapAction(title: Localizations.copyErrorReport)
        XCTAssertEqual(
            copyString,
            """
            \(Localizations.decryptionError)
            \(Localizations.bitwardenCouldNotDecryptXVaultItemsDescriptionLong(2))

            123abc
            789xyz
            """,
        )
    }

    /// `confirmArchiveItem(action:)` returns an `Alert` asking the user to confirm archiving a
    /// vault item.
    func test_confirmArchiveItem() async throws {
        var actionCalled = false
        let subject = Alert.confirmArchiveItem { actionCalled = true }

        XCTAssertEqual(subject.title, Localizations.archiveItem)
        XCTAssertEqual(subject.message, Localizations.onceArchivedThisItemWillBeExcludedDescriptionLong)
        XCTAssertEqual(subject.alertActions.count, 2)
        XCTAssertEqual(subject.alertActions[0].title, Localizations.archive)
        XCTAssertEqual(subject.alertActions[0].style, .default)
        XCTAssertEqual(subject.alertActions[1].title, Localizations.cancel)
        XCTAssertEqual(subject.alertActions[1].style, .cancel)

        try await subject.tapAction(title: Localizations.archive)
        XCTAssertTrue(actionCalled)
    }

    /// `confirmArchiveItem(action:)` does not invoke the action when cancel is tapped.
    func test_confirmArchiveItem_cancel() async throws {
        var actionCalled = false
        let subject = Alert.confirmArchiveItem { actionCalled = true }

        try await subject.tapCancel()
        XCTAssertFalse(actionCalled)
    }

    /// `confirmCloneExcludesFido2Credential(action:)` constructs an alert to confirm whether to
    /// clone the item without the FIDO2 credential.
    func test_confirmCloneExcludesFido2Credential() async throws {
        var actionCalled: Bool?
        let subject = Alert.confirmCloneExcludesFido2Credential { actionCalled = true }

        XCTAssertEqual(subject.title, Localizations.passkeyWillNotBeCopied)
        XCTAssertEqual(
            subject.message,
            Localizations.thePasskeyWillNotBeCopiedToTheClonedItemDoYouWantToContinueCloningThisItem,
        )
        XCTAssertEqual(subject.alertActions.count, 2)

        XCTAssertEqual(subject.alertActions[0].title, Localizations.yes)
        XCTAssertEqual(subject.alertActions[0].style, .default)
        try await subject.tapAction(title: Localizations.yes)
        XCTAssertEqual(actionCalled, true)
        actionCalled = nil

        XCTAssertEqual(subject.alertActions[1].title, Localizations.no)
        XCTAssertEqual(subject.alertActions[1].style, .cancel)
        try await subject.tapAction(title: Localizations.no)
        XCTAssertNil(actionCalled)
    }

    /// `confirmDeleteAttachment(action:)` shows an `Alert` that asks the user to confirm deleting
    /// an attachment.
    func test_confirmDeleteAttachment() {
        let subject = Alert.confirmDeleteAttachment {}

        XCTAssertEqual(subject.title, Localizations.doYouReallyWantToDelete)
        XCTAssertNil(subject.message)
        XCTAssertEqual(subject.alertActions.count, 2)
        XCTAssertEqual(subject.alertActions.first?.title, Localizations.yes)
        XCTAssertEqual(subject.alertActions.first?.style, .default)
        XCTAssertEqual(subject.alertActions.last?.title, Localizations.no)
        XCTAssertEqual(subject.alertActions.last?.style, .cancel)
    }

    /// `attachmentOptions(handler:)` constructs an `Alert` that presents the user with options
    /// to select an attachment type.
    func test_fileSelectionOptions() {
        let subject = Alert.fileSelectionOptions { _ in }

        XCTAssertNil(subject.title)
        XCTAssertNil(subject.message)
        XCTAssertEqual(subject.preferredStyle, .actionSheet)
        XCTAssertEqual(subject.alertActions.count, 4)
        XCTAssertEqual(subject.alertActions[0].title, Localizations.photos)
        XCTAssertEqual(subject.alertActions[0].style, .default)
        XCTAssertEqual(subject.alertActions[1].title, Localizations.camera)
        XCTAssertEqual(subject.alertActions[1].style, .default)
        XCTAssertEqual(subject.alertActions[2].title, Localizations.browse)
        XCTAssertEqual(subject.alertActions[2].style, .default)
        XCTAssertEqual(subject.alertActions[3].title, Localizations.cancel)
        XCTAssertEqual(subject.alertActions[3].style, .cancel)
    }

    /// `fileSendPremiumRequired(isInAppUpgradeAvailable:action:)` returns an `Alert` notifying the user that a
    /// Premium subscription is required to send files, with an "Upgrade to Premium" action.
    func test_fileSendPremiumRequired() async throws {
        var called = false
        let subject = Alert.fileSendPremiumRequired(isInAppUpgradeAvailable: false) { called = true }

        XCTAssertEqual(subject.title, Localizations.premiumSubscriptionRequired)
        XCTAssertEqual(subject.message, Localizations.sendFilePremiumRequired)
        XCTAssertEqual(subject.alertActions.count, 2)
        XCTAssertEqual(subject.alertActions[0].title, Localizations.upgradeToPremium)
        XCTAssertEqual(subject.alertActions[0].style, .default)
        XCTAssertEqual(subject.alertActions[1].title, Localizations.cancel)
        XCTAssertEqual(subject.alertActions[1].style, .cancel)

        let preferredAction = try XCTUnwrap(subject.preferredAction)
        XCTAssertTrue(preferredAction === subject.alertActions[0])

        try await subject.tapAction(title: Localizations.upgradeToPremium)
        XCTAssertTrue(called)
    }

    /// `fileSendPremiumRequired(isInAppUpgradeAvailable:action:)` doesn't call action when cancel is tapped.
    func test_fileSendPremiumRequired_cancel() async throws {
        var called = false
        let subject = Alert.fileSendPremiumRequired(isInAppUpgradeAvailable: false) { called = true }

        try await subject.tapCancel()
        XCTAssertFalse(called)
    }

    /// `fileSendPremiumRequired(isInAppUpgradeAvailable:action:)` titles the upgrade action "Explore Premium"
    /// and calls the action when the in-app upgrade is available.
    func test_fileSendPremiumRequired_inAppUpgradeAvailable() async throws {
        var called = false
        let subject = Alert.fileSendPremiumRequired(isInAppUpgradeAvailable: true) { called = true }

        XCTAssertEqual(subject.alertActions.count, 2)
        XCTAssertEqual(subject.alertActions[0].title, Localizations.explorePremium)
        XCTAssertEqual(subject.alertActions[0].style, .default)
        XCTAssertEqual(subject.alertActions[1].title, Localizations.cancel)

        let preferredAction = try XCTUnwrap(subject.preferredAction)
        XCTAssertTrue(preferredAction === subject.alertActions[0])

        try await subject.tapAction(title: Localizations.explorePremium)
        XCTAssertTrue(called)
    }

    /// `importLoginsComputerAvailable(action:)` constructs an `Alert` that confirms that the user
    /// has a computer available to import logins.
    func test_importLoginsComputerAvailable() async throws {
        var actionCalled = false
        let subject = Alert.importLoginsComputerAvailable { actionCalled = true }

        XCTAssertEqual(subject.title, Localizations.doYouHaveAComputerAvailable)
        XCTAssertEqual(subject.message, Localizations.doYouHaveAComputerAvailableDescriptionLong)
        XCTAssertEqual(subject.alertActions[0].title, Localizations.cancel)
        XCTAssertEqual(subject.alertActions[0].style, .cancel)
        XCTAssertEqual(subject.alertActions[1].title, Localizations.continue)
        XCTAssertEqual(subject.alertActions[1].style, .default)

        try await subject.tapCancel()
        XCTAssertFalse(actionCalled)

        try await subject.tapAction(title: Localizations.continue)
        XCTAssertTrue(actionCalled)
    }

    /// `importLoginsEmpty(action:)` constructs an `Alert` that informs the user that no logins
    /// were imported.
    func test_importLoginsEmpty() async throws {
        var actionCalled = false
        let subject = Alert.importLoginsEmpty { actionCalled = true }

        XCTAssertEqual(subject.title, Localizations.importError)
        XCTAssertEqual(subject.message, Localizations.noLoginsWereImported)
        XCTAssertEqual(subject.alertActions[0].title, Localizations.tryAgain)
        XCTAssertEqual(subject.alertActions[0].style, .cancel)
        XCTAssertEqual(subject.alertActions[1].title, Localizations.importLoginsLater)
        XCTAssertEqual(subject.alertActions[1].style, .default)

        try await subject.tapAction(title: Localizations.tryAgain)
        XCTAssertFalse(actionCalled)

        try await subject.tapAction(title: Localizations.importLoginsLater)
        XCTAssertTrue(actionCalled)
    }

    /// `static importLoginsLater(action:)` constructs an `Alert` that confirms that the user
    /// wants to import logins later in settings.
    func test_importLoginsLater() async throws {
        var actionCalled = false
        let subject = Alert.importLoginsLater { actionCalled = true }

        XCTAssertEqual(subject.title, Localizations.importLoginsLaterQuestion)
        XCTAssertEqual(subject.message, Localizations.youCanReturnToCompleteThisStepAnytimeInVaultUnderSettings)
        XCTAssertEqual(subject.alertActions[0].title, Localizations.cancel)
        XCTAssertEqual(subject.alertActions[0].style, .cancel)
        XCTAssertEqual(subject.alertActions[1].title, Localizations.confirm)
        XCTAssertEqual(subject.alertActions[1].style, .default)

        try await subject.tapCancel()
        XCTAssertFalse(actionCalled)

        try await subject.tapAction(title: Localizations.confirm)
        XCTAssertTrue(actionCalled)
    }

    /// `moreOptions(context:action:)` includes
    /// archive option when `canArchive` is `true`.
    @MainActor
    func test_moreOptions_archive() async throws {
        var capturedAction: MoreOptionsAction?
        let action: (MoreOptionsAction) -> Void = { action in
            capturedAction = action
        }
        let cipher = CipherView.loginFixture(id: "123", name: "Test Login")
        let alert = Alert.moreOptions(
            context: MoreOptionsAlertContext(
                actionKinds: [.view, .edit, .archive],
                cipherView: cipher,
                id: cipher.id!,
            ),
            action: action,
        )

        XCTAssertEqual(alert.title, cipher.name)
        XCTAssertEqual(alert.preferredStyle, .actionSheet)
        XCTAssertTrue(alert.alertActions.contains(where: { $0.title == Localizations.archive }))

        try await alert.tapAction(title: Localizations.archive)
        XCTAssertEqual(capturedAction, .archive(cipherView: cipher))
    }

    /// `moreOptions(context:action:)` for a bank account includes copy actions for the
    /// account number and routing number.
    @MainActor
    func test_moreOptions_bankAccount() async throws { // swiftlint:disable:this function_body_length
        var capturedAction: MoreOptionsAction?
        let action: (MoreOptionsAction) -> Void = { action in
            capturedAction = action
        }
        let cipher = CipherView.fixture(
            bankAccount: .fixture(accountNumber: "1234567890", routingNumber: "021000021"),
            edit: false,
            id: "123",
            name: "Test Cipher",
            type: .bankAccount,
        )
        let alert = Alert.moreOptions(
            context: MoreOptionsAlertContext(
                actionKinds: [.view, .edit, .copyAccountNumber, .copyRoutingNumber],
                cipherView: cipher,
                id: cipher.id!,
            ),
            action: action,
        )
        XCTAssertEqual(alert.title, cipher.name)
        XCTAssertEqual(alert.preferredStyle, .actionSheet)
        XCTAssertEqual(alert.alertActions.count, 5)

        try await alert.tapAction(byIndex: 0, withTitle: Localizations.view)
        XCTAssertEqual(capturedAction, .view(id: "123"))
        capturedAction = nil

        try await alert.tapAction(byIndex: 1, withTitle: Localizations.edit)
        XCTAssertEqual(capturedAction, .edit(cipherView: cipher))
        capturedAction = nil

        try await alert.tapAction(byIndex: 2, withTitle: Localizations.copyAccountNumber)
        XCTAssertEqual(
            capturedAction,
            .copy(
                toast: Localizations.accountNumber,
                value: "1234567890",
                requiresMasterPasswordReprompt: true,
                logEvent: nil,
                cipherId: nil,
            ),
        )
        capturedAction = nil

        try await alert.tapAction(byIndex: 3, withTitle: Localizations.copyRoutingNumber)
        XCTAssertEqual(
            capturedAction,
            .copy(
                toast: Localizations.routingNumber,
                value: "021000021",
                requiresMasterPasswordReprompt: true,
                logEvent: nil,
                cipherId: nil,
            ),
        )
        capturedAction = nil

        try await alert.tapAction(byIndex: 4, withTitle: Localizations.cancel)
        XCTAssertNil(capturedAction)
    }

    /// `moreOptions(context:action:)` returns
    /// the appropriate options for `.driversLicense` type
    @MainActor
    func test_moreOptions_driversLicense() async throws {
        var capturedAction: MoreOptionsAction?
        let action: (MoreOptionsAction) -> Void = { action in
            capturedAction = action
        }
        let cipher = CipherView.fixture(
            driversLicense: .fixture(),
            edit: false,
            id: "123",
            name: "Test Cipher",
            type: .driversLicense,
            viewPassword: true,
        )
        let alert = Alert.moreOptions(
            context: MoreOptionsAlertContext(
                actionKinds: [.view, .edit, .copyLicenseNumber],
                cipherView: cipher,
                id: cipher.id!,
            ),
            action: action,
        )
        XCTAssertEqual(alert.title, cipher.name)
        XCTAssertEqual(alert.preferredStyle, .actionSheet)
        XCTAssertEqual(alert.alertActions.count, 4)

        try await alert.tapAction(byIndex: 0, withTitle: Localizations.view)
        XCTAssertEqual(capturedAction, .view(id: "123"))
        capturedAction = nil

        try await alert.tapAction(byIndex: 1, withTitle: Localizations.edit)
        XCTAssertEqual(
            capturedAction,
            .edit(cipherView: cipher),
        )
        capturedAction = nil

        try await alert.tapAction(byIndex: 2, withTitle: Localizations.copyLicenseNumber)
        XCTAssertEqual(
            capturedAction,
            .copy(
                toast: Localizations.licenseNumber,
                value: "D1234567",
                requiresMasterPasswordReprompt: true,
                logEvent: nil,
                cipherId: "123",
            ),
        )
        capturedAction = nil

        try await alert.tapAction(byIndex: 3, withTitle: Localizations.cancel)
        XCTAssertNil(capturedAction)
    }

    /// `moreOptions(context:action:)` does not
    /// include archive option when `canArchive` is `false`.
    @MainActor
    func test_moreOptions_noArchive() async throws {
        let cipher = CipherView.loginFixture(id: "123", name: "Test Login")
        let alert = Alert.moreOptions(
            context: MoreOptionsAlertContext(
                actionKinds: [.view, .edit],
                cipherView: cipher,
                id: cipher.id!,
            ),
            action: { _ in },
        )

        XCTAssertFalse(alert.alertActions.contains(where: { $0.title == Localizations.archive }))
    }

    /// `moreOptions(context:action:)` does not
    /// include unarchive option when `canUnarchive` is `false`.
    @MainActor
    func test_moreOptions_noUnarchive() async throws {
        let cipher = CipherView.loginFixture(id: "123", name: "Test Login")
        let alert = Alert.moreOptions(
            context: MoreOptionsAlertContext(
                actionKinds: [.view, .edit],
                cipherView: cipher,
                id: cipher.id!,
            ),
            action: { _ in },
        )

        XCTAssertFalse(alert.alertActions.contains(where: { $0.title == Localizations.unarchive }))
    }

    /// `moreOptions(context:action:)` returns
    /// the appropriate options for `.passport` type
    @MainActor
    func test_moreOptions_passport() async throws {
        var capturedAction: MoreOptionsAction?
        let action: (MoreOptionsAction) -> Void = { action in
            capturedAction = action
        }
        let cipher = CipherView.fixture(
            edit: false,
            id: "123",
            name: "Test Cipher",
            passport: .fixture(),
            type: .passport,
            viewPassword: true,
        )
        let alert = Alert.moreOptions(
            context: MoreOptionsAlertContext(
                actionKinds: [.view, .edit, .copyPassportNumber],
                cipherView: cipher,
                id: cipher.id!,
            ),
            action: action,
        )
        XCTAssertEqual(alert.title, cipher.name)
        XCTAssertEqual(alert.preferredStyle, .actionSheet)
        XCTAssertEqual(alert.alertActions.count, 4)

        try await alert.tapAction(byIndex: 0, withTitle: Localizations.view)
        XCTAssertEqual(capturedAction, .view(id: "123"))
        capturedAction = nil

        try await alert.tapAction(byIndex: 1, withTitle: Localizations.edit)
        XCTAssertEqual(
            capturedAction,
            .edit(cipherView: cipher),
        )
        capturedAction = nil

        try await alert.tapAction(byIndex: 2, withTitle: Localizations.copyPassportNumber)
        XCTAssertEqual(
            capturedAction,
            .copy(
                toast: Localizations.passportNumber,
                value: "P1234567",
                requiresMasterPasswordReprompt: true,
                logEvent: nil,
                cipherId: "123",
            ),
        )
        capturedAction = nil

        try await alert.tapAction(byIndex: 3, withTitle: Localizations.cancel)
        XCTAssertNil(capturedAction)
    }

    /// `moreOptions(context:action:)` returns
    /// the appropriate options for `.sshKey` type
    @MainActor
    func test_moreOptions_sshKey() async throws { // swiftlint:disable:this function_body_length
        var capturedAction: MoreOptionsAction?
        let action: (MoreOptionsAction) -> Void = { action in
            capturedAction = action
        }
        let cipher = CipherView.fixture(
            edit: false,
            id: "123",
            name: "Test Cipher",
            sshKey: .fixture(),
            type: .sshKey,
            viewPassword: true,
        )
        let alert = Alert.moreOptions(
            context: MoreOptionsAlertContext(
                actionKinds: [.view, .edit, .copyPublicKey, .copyPrivateKey, .copyFingerprint],
                cipherView: cipher,
                id: cipher.id!,
            ),
            action: action,
        )
        XCTAssertEqual(alert.title, cipher.name)
        XCTAssertEqual(alert.preferredStyle, .actionSheet)
        XCTAssertEqual(alert.alertActions.count, 6)

        try await alert.tapAction(byIndex: 0, withTitle: Localizations.view)
        XCTAssertEqual(capturedAction, .view(id: "123"))
        capturedAction = nil

        try await alert.tapAction(byIndex: 1, withTitle: Localizations.edit)
        XCTAssertEqual(
            capturedAction,
            .edit(cipherView: cipher),
        )
        capturedAction = nil

        try await alert.tapAction(byIndex: 2, withTitle: Localizations.copyPublicKey)
        XCTAssertEqual(
            capturedAction,
            .copy(
                toast: Localizations.publicKey,
                value: "publicKey",
                requiresMasterPasswordReprompt: true,
                logEvent: nil,
                cipherId: "123",
            ),
        )
        capturedAction = nil

        try await alert.tapAction(byIndex: 3, withTitle: Localizations.copyPrivateKey)
        XCTAssertEqual(
            capturedAction,
            .copy(
                toast: Localizations.privateKey,
                value: "privateKey",
                requiresMasterPasswordReprompt: true,
                logEvent: nil,
                cipherId: "123",
            ),
        )
        capturedAction = nil

        try await alert.tapAction(byIndex: 4, withTitle: Localizations.copyFingerprint)
        XCTAssertEqual(
            capturedAction,
            .copy(
                toast: Localizations.fingerprint,
                value: "fingerprint",
                requiresMasterPasswordReprompt: true,
                logEvent: nil,
                cipherId: "123",
            ),
        )
        capturedAction = nil

        try await alert.tapAction(byIndex: 5, withTitle: Localizations.cancel)
        XCTAssertNil(capturedAction)
    }

    /// `moreOptions(context:action:)` includes
    /// unarchive option when `canUnarchive` is `true`.
    @MainActor
    func test_moreOptions_unarchive() async throws {
        var capturedAction: MoreOptionsAction?
        let action: (MoreOptionsAction) -> Void = { action in
            capturedAction = action
        }
        let cipher = CipherView.loginFixture(archivedDate: .now, id: "123", name: "Test Login")
        let alert = Alert.moreOptions(
            context: MoreOptionsAlertContext(
                actionKinds: [.view, .edit, .unarchive],
                cipherView: cipher,
                id: cipher.id!,
            ),
            action: action,
        )

        XCTAssertEqual(alert.title, cipher.name)
        XCTAssertEqual(alert.preferredStyle, .actionSheet)
        XCTAssertTrue(alert.alertActions.contains(where: { $0.title == Localizations.unarchive }))

        try await alert.tapAction(title: Localizations.unarchive)
        XCTAssertEqual(capturedAction, .unarchive(cipherView: cipher))
    }

    /// `passwordAutofillInformation()` constructs an `Alert` that informs the user about password
    /// autofill.
    func test_passwordAutofillInformation() {
        let subject = Alert.passwordAutofillInformation()

        XCTAssertEqual(subject.title, Localizations.passwordAutofill)
        XCTAssertEqual(subject.message, Localizations.bitwardenAutofillAlert2)
        XCTAssertEqual(subject.alertActions.first?.title, Localizations.ok)
        XCTAssertEqual(subject.alertActions.first?.style, .cancel)
    }

    /// `pushNotificationsInformation(action:)` constructs an `Alert` that informs the
    ///  user about receiving push notifications.
    func test_pushNotificationsInformation() {
        let subject = Alert.pushNotificationsInformation {}

        XCTAssertEqual(subject.title, Localizations.enableAutomaticSyncing)
        XCTAssertEqual(subject.message, Localizations.pushNotificationAlert)
        XCTAssertEqual(subject.alertActions.first?.title, Localizations.okGotIt)
        XCTAssertEqual(subject.alertActions.first?.style, .default)
    }

    /// `sendTypeRestrictedByPolicy(_:action:)` returns an `Alert` notifying the user that an
    /// enterprise policy restricts them to a single Send type.
    func test_sendTypeRestrictedByPolicy() async throws {
        var called = false
        let subject = Alert.sendTypeRestrictedByPolicy(.text) { called = true }

        XCTAssertNil(subject.title)
        XCTAssertEqual(subject.message, Localizations.dueToAnEnterprisePolicyYouCanOnlyCreateTextSends)
        XCTAssertEqual(subject.alertActions.count, 1)
        XCTAssertEqual(subject.alertActions[0].title, Localizations.ok)
        XCTAssertEqual(subject.alertActions[0].style, .default)

        try await subject.tapAction(title: Localizations.ok)
        XCTAssertTrue(called)
    }

    /// `sendTypeRestrictedByPolicy(_:action:)` returns the File Sends message when File is the allowed type.
    func test_sendTypeRestrictedByPolicy_file() {
        let subject = Alert.sendTypeRestrictedByPolicy(.file) {}

        XCTAssertEqual(subject.message, Localizations.dueToAnEnterprisePolicyYouCanOnlyCreateFileSends)
    }

    /// `sendTypeRestrictedByPolicy(_:action:)` returns the generic policy message when the allowed type is unknown.
    func test_sendTypeRestrictedByPolicy_unknown() {
        let subject = Alert.sendTypeRestrictedByPolicy(.unknown) {}

        XCTAssertEqual(subject.message, Localizations.sendOptionsPolicyInEffect)
    }

    /// `specificPeopleUnavailable(isInAppUpgradeAvailable:action:)` returns an `Alert` notifying the user that the
    /// "Specific People" Send feature requires Premium.
    func test_specificPeopleUnavailable() async throws {
        var called = false
        let subject = Alert.specificPeopleUnavailable(isInAppUpgradeAvailable: false) { called = true }

        XCTAssertEqual(subject.title, Localizations.premiumSubscriptionRequired)
        XCTAssertEqual(subject.message, Localizations.sharingWithSpecificPeopleIsPremiumFeatureDescriptionLong)
        XCTAssertEqual(subject.alertActions.count, 2)
        XCTAssertEqual(subject.alertActions[0].title, Localizations.upgradeToPremium)
        XCTAssertEqual(subject.alertActions[0].style, .default)
        XCTAssertEqual(subject.alertActions[1].title, Localizations.cancel)
        XCTAssertEqual(subject.alertActions[1].style, .cancel)

        let preferredAction = try XCTUnwrap(subject.preferredAction)
        XCTAssertTrue(preferredAction === subject.alertActions[0])

        try await subject.tapAction(title: Localizations.upgradeToPremium)
        XCTAssertTrue(called)
    }

    /// `specificPeopleUnavailable(isInAppUpgradeAvailable:action:)` doesn't call action when cancel is tapped.
    func test_specificPeopleUnavailable_cancel() async throws {
        var called = false
        let subject = Alert.specificPeopleUnavailable(isInAppUpgradeAvailable: false) { called = true }

        try await subject.tapCancel()
        XCTAssertFalse(called)
    }

    /// `specificPeopleUnavailable(isInAppUpgradeAvailable:action:)` titles the upgrade action "Explore Premium"
    /// and calls the action when the in-app upgrade is available.
    func test_specificPeopleUnavailable_inAppUpgradeAvailable() async throws {
        var called = false
        let subject = Alert.specificPeopleUnavailable(isInAppUpgradeAvailable: true) { called = true }

        XCTAssertEqual(subject.alertActions.count, 2)
        XCTAssertEqual(subject.alertActions[0].title, Localizations.explorePremium)
        XCTAssertEqual(subject.alertActions[0].style, .default)
        XCTAssertEqual(subject.alertActions[1].title, Localizations.cancel)

        let preferredAction = try XCTUnwrap(subject.preferredAction)
        XCTAssertTrue(preferredAction === subject.alertActions[0])

        try await subject.tapAction(title: Localizations.explorePremium)
        XCTAssertTrue(called)
    }

    /// `syncUnsuccessful(message:tryAgainHandler:)` returns an `Alert` notifying the user that the
    /// vault sync failed, with an option to try again.
    func test_syncUnsuccessful() async throws {
        var called = false
        let subject = Alert.syncUnsuccessful(message: "sync error message") { called = true }

        XCTAssertEqual(subject.title, Localizations.syncUnsuccessful)
        XCTAssertEqual(subject.message, "sync error message")
        XCTAssertEqual(subject.alertActions.count, 2)
        XCTAssertEqual(subject.alertActions[0].title, Localizations.notNow)
        XCTAssertEqual(subject.alertActions[0].style, .cancel)
        XCTAssertEqual(subject.alertActions[1].title, Localizations.tryAgain)
        XCTAssertEqual(subject.alertActions[1].style, .default)
        XCTAssertNil(subject.preferredAction)

        try await subject.tapAction(title: Localizations.tryAgain)
        XCTAssertTrue(called)
    }

    /// `syncUnsuccessful(message:tryAgainHandler:)` doesn't call the try again handler when
    /// "Not now" is tapped.
    func test_syncUnsuccessful_notNow() async throws {
        var called = false
        let subject = Alert.syncUnsuccessful(message: "sync error message") { called = true }

        try await subject.tapAction(title: Localizations.notNow)
        XCTAssertFalse(called)
    }

    /// `totpPremiumRequired(isInAppUpgradeAvailable:action:)` returns an `Alert` notifying the user that a Premium
    /// subscription is required to view TOTP codes.
    func test_totpPremiumRequired() async throws {
        var called = false
        let subject = Alert.totpPremiumRequired(isInAppUpgradeAvailable: false) { called = true }

        XCTAssertEqual(subject.title, Localizations.premiumSubscriptionRequired)
        XCTAssertEqual(subject.message, Localizations.premiumRequiredTOTPDescriptionLong)
        XCTAssertEqual(subject.alertActions.count, 2)
        XCTAssertEqual(subject.alertActions[0].title, Localizations.upgradeToPremium)
        XCTAssertEqual(subject.alertActions[0].style, .default)
        XCTAssertEqual(subject.alertActions[1].title, Localizations.cancel)
        XCTAssertEqual(subject.alertActions[1].style, .cancel)

        let preferredAction = try XCTUnwrap(subject.preferredAction)
        XCTAssertTrue(preferredAction === subject.alertActions[0])

        try await subject.tapAction(title: Localizations.upgradeToPremium)
        XCTAssertTrue(called)
    }

    /// `totpPremiumRequired(isInAppUpgradeAvailable:action:)` doesn't call action when cancel is tapped.
    func test_totpPremiumRequired_cancel() async throws {
        var called = false
        let subject = Alert.totpPremiumRequired(isInAppUpgradeAvailable: false) { called = true }

        try await subject.tapCancel()
        XCTAssertFalse(called)
    }

    /// `totpPremiumRequired(isInAppUpgradeAvailable:action:)` titles the upgrade action "Explore Premium"
    /// and calls the action when the in-app upgrade is available.
    func test_totpPremiumRequired_inAppUpgradeAvailable() async throws {
        var called = false
        let subject = Alert.totpPremiumRequired(isInAppUpgradeAvailable: true) { called = true }

        XCTAssertEqual(subject.alertActions.count, 2)
        XCTAssertEqual(subject.alertActions[0].title, Localizations.explorePremium)
        XCTAssertEqual(subject.alertActions[0].style, .default)
        XCTAssertEqual(subject.alertActions[1].title, Localizations.cancel)

        let preferredAction = try XCTUnwrap(subject.preferredAction)
        XCTAssertTrue(preferredAction === subject.alertActions[0])

        try await subject.tapAction(title: Localizations.explorePremium)
        XCTAssertTrue(called)
    }

    /// `updateEncryptionSettings(_:)` constructs an `Alert` notifying the user to update their
    /// encryption settings.
    @MainActor
    func test_updateEncryptionSettings() async throws {
        var enteredPassword: String?
        let subject = Alert.updateEncryptionSettings { enteredPassword = $0 }

        XCTAssertEqual(subject.title, Localizations.updateYourEncryptionSettings)
        XCTAssertEqual(subject.message, Localizations.theNewRecommendedEncryptionSettingsDescriptionLong)
        XCTAssertEqual(subject.alertActions.count, 2)
        XCTAssertEqual(subject.alertActions[0].title, Localizations.cancel)
        XCTAssertEqual(subject.alertActions[0].style, .cancel)
        XCTAssertEqual(subject.alertActions[1].title, Localizations.submit)
        XCTAssertEqual(subject.alertActions[1].style, .default)

        try await subject.tapCancel()
        XCTAssertNil(enteredPassword)

        try subject.setText("password123!", forTextFieldWithId: "password")
        try await subject.tapAction(title: Localizations.submit)
        XCTAssertEqual(enteredPassword, "password123!")
    }
} // swiftlint:disable:this file_length
