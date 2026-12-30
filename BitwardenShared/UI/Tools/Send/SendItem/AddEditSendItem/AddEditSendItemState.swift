import BitwardenKit
import BitwardenResources
@preconcurrency import BitwardenSdk
import Foundation

// MARK: - AddEditSendItemState

/// An object that defines the current state of a `AddEditSendItemView`.
///
struct AddEditSendItemState: Equatable, Sendable {
    // MARK: Types

    enum Mode: Equatable {
        /// A mode for adding a new send.
        case add

        /// A mode for editing a preexisting send.
        case edit

        /// A mode for adding a new send using the share extension.
        case shareExtension(ProfileSwitcherState)
    }

    // MARK: Properties

    /// The access id for this send.
    var accessId: String?

    /// The access type for this send (who can view it).
    var accessType: SendAccessType = .anyoneWithLink

    /// The number of times this send has been accessed.
    var currentAccessCount: Int?

    /// The custom deletion date.
    var customDeletionDate = Date.midnightOneWeekFromToday() ?? Date()

    /// The deletion date for this item.
    var deletionDate: SendDeletionDateType = .sevenDays

    /// The expiration date for this item.
    var expirationDate: Date?

    /// The data for the selected file.
    var fileData: Data?

    /// The name of the selected file.
    var fileName: String?

    /// A description of the size of the file attached to this send.
    var fileSize: String?

    /// The index of the currently focused recipient email field, or `nil` if none is focused.
    var focusedRecipientEmailIndex: Int?

    /// The id for this send.
    var id: String?

    /// A flag indicating if this item should be deactivated.
    var isDeactivateThisSendOn = false

    /// A flag indicating if the user's email should be hidden from the display of this item.
    var isHideMyEmailOn = false

    /// A flag indicating if this item's text should be hidden by default.
    var isHideTextByDefaultOn = false

    /// A flag indicating if the options section is expanded.
    var isOptionsExpanded = false

    /// A flag indicating if the password is visible.
    var isPasswordVisible = false

    /// Whether the user's reverse Premium trial is running.
    var isPremiumTrialActive = false

    /// Whether the user has a Premium account.
    var hasPremium = false

    /// Whether the Send Controls policy feature flag is enabled.
    var isSendControlsPolicyEnabled = false

    /// The key for this send.
    var key: String?

    /// The maximum number of times this share can be accessed before being deactivated.
    var maximumAccessCount: Int = 0

    /// The text representation of the maximum access count.
    var maximumAccessCountText: String = ""

    /// The mode for this view.
    var mode: Mode = .add

    /// The name of this item.
    var name: String = ""

    /// The private notes for this item.
    var notes: String = ""

    /// The original send view that is being edited.
    var originalSendView: SendView?

    /// A password that can be used to limit access to this item.
    var password: String = ""

    /// The list of recipient emails for the "specific people" access type. Defaults to a single
    /// empty row so the email field is always present when "Specific people" is selected.
    var recipientEmails: [String] = [""]

    /// The Send restrictions enforced by policy for the active user.
    var sendPolicyOptions = SendPolicyOptions()

    /// The contents of this item.
    var text: String = ""

    /// A toast message to show in the view.
    var toast: Toast?

    /// The type of this item.
    var type: SendType = .text

    /// The URL to open in Safari (e.g., upgrade to Premium page).
    var url: URL?

    // MARK: Computed Properties

    /// The deletion date options available in the menu.
    var availableDeletionDateTypes: [SendDeletionDateType] {
        switch mode {
        case .add, .shareExtension:
            [.oneHour, .oneDay, .twoDays, .threeDays, .sevenDays, .fourteenDays, .thirtyDays]
        case .edit:
            [
                .oneHour, .oneDay, .twoDays, .threeDays, .sevenDays, .fourteenDays, .thirtyDays,
                .custom(customDeletionDate),
            ]
        }
    }

    /// Whether the access type is enforced by policy, which hides the "who can view" menu.
    var isAccessTypeEnforcedByPolicy: Bool {
        sendPolicyOptions.enforcedAccessType != nil
    }

    /// Whether the deletion date is enforced by policy, which disables the deletion date menu.
    var isDeletionDateEnforcedByPolicy: Bool {
        sendPolicyOptions.enforcedDeletionDateHours != nil
    }

    /// Whether the password field is disabled. The password of an existing Send that already has
    /// one can't be changed in a single edit; the user must first save the Send without a password
    /// before a new password can be set.
    var isPasswordFieldDisabled: Bool {
        mode == .edit && originalSendView?.hasPassword == true
    }

    /// Whether sends are disabled via a policy.
    var isSendDisabled: Bool {
        sendPolicyOptions.isSendDisabled
    }

    /// Whether the send hide email option is disabled via a policy.
    var isSendHideEmailDisabled: Bool {
        sendPolicyOptions.isHideEmailDisabled
    }

    /// The navigation title to use for the view.
    var navigationTitle: String {
        switch mode {
        case .add,
             .shareExtension:
            switch type {
            case .file:
                Localizations.newFileSend
            case .text:
                Localizations.newTextSend
            case .unknown:
                ""
            }
        case .edit:
            switch type {
            case .file:
                Localizations.editFileSend
            case .text:
                Localizations.editTextSend
            case .unknown:
                ""
            }
        }
    }

    /// The recipient emails filtered to remove empty entries and normalized
    /// (trimmed whitespace and lowercased) for validation and API submission.
    var normalizedRecipientEmails: [String] {
        recipientEmails
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines).lowercased() }
            .filter { !$0.isEmpty }
    }

    /// The access type the user is required to use by policy, or `nil` if the access type is not
    /// restricted by policy.
    var policyEnforcedAccessType: SendAccessType? {
        sendPolicyOptions.enforcedAccessType
    }

    /// The deletion date the user is required to use by policy, or `nil` if the deletion date is
    /// not restricted by policy.
    var policyEnforcedDeletionDate: SendDeletionDateType? {
        sendPolicyOptions.enforcedDeletionDateHours.map { SendDeletionDateType.from(hours: $0) }
    }

    /// Whether the hide-email field should be shown.
    ///
    /// When the Send Controls policy disables hiding the sender's email, the field is hidden
    /// entirely; under the legacy Send Options policy it remains visible but disabled.
    var shouldShowHideEmailField: Bool {
        !(isSendHideEmailDisabled && isSendControlsPolicyEnabled)
    }

    /// Whether the banner noting that Send policies are in effect should be shown.
    ///
    /// Only shown when the hide-email restriction comes from the legacy Send Options policy. The
    /// Send Controls policy hides the affected field entirely rather than showing a banner.
    var shouldShowHideEmailPolicyBanner: Bool {
        isSendHideEmailDisabled && !isSendControlsPolicyEnabled
    }

    /// The footer text to display below the "who can view" menu.
    var whoCanViewFooter: String? {
        switch accessType {
        case .anyoneWithLink:
            Localizations.anyoneWithThisLinkCanViewThisSend
        case .specificPeople:
            Localizations.afterSharingThisSendLinkDescriptionLong
        case .anyoneWithPassword:
            Localizations.individualsWillNeedToEnterThisPasswordDescriptionLong
        }
    }
}

extension AddEditSendItemState {
    /// Creates a new `AddEditSendItemState`.
    ///
    /// - Parameter sendView: The `SendView` to use to instantiate this state.
    ///
    init(sendView: SendView) {
        // Determine access type: if the send has a password, use "Anyone with password",
        // otherwise map from the authType. This ensures backwards compatibility with
        // sends created before the access type feature was introduced.
        let accessType: SendAccessType = if sendView.hasPassword {
            .anyoneWithPassword
        } else {
            SendAccessType(authType: sendView.authType)
        }

        self.init(
            accessId: sendView.accessId,
            accessType: accessType,
            currentAccessCount: Int(sendView.accessCount),
            customDeletionDate: sendView.deletionDate,
            deletionDate: .custom(sendView.deletionDate),
            expirationDate: sendView.expirationDate,
            fileData: nil,
            fileName: sendView.file?.fileName,
            fileSize: sendView.file?.sizeName,
            id: sendView.id,
            isDeactivateThisSendOn: sendView.disabled,
            isHideMyEmailOn: sendView.hideEmail,
            isHideTextByDefaultOn: sendView.text?.hidden ?? false,
            isOptionsExpanded: false,
            isPasswordVisible: false,
            key: sendView.key,
            maximumAccessCount: sendView.maxAccessCount.map(Int.init) ?? 0,
            mode: .edit,
            name: sendView.name,
            notes: sendView.notes ?? "",
            originalSendView: sendView,
            password: "",
            recipientEmails: sendView.emails.isEmpty ? [""] : sendView.emails,
            text: sendView.text?.text ?? "",
            type: SendType(sendType: sendView.type),
        )
    }

    /// Creates a new `AddEditSendItemState` for creating a policy-compliant copy of a restricted
    /// `sendView`. Used when the user taps "Make a copy" from the View Send screen's restriction
    /// banner; unlike `init(sendView:)`, this omits the id, access id, and key so that saving
    /// creates a brand-new Send rather than updating the original, and defaults to `.add` mode.
    /// Policy-enforced fields (access type, deletion date) are applied afterward by the existing
    /// `loadData()` policy-override logic, the same as for any other new Send.
    ///
    /// - Parameter sendView: The restricted `SendView` to copy details from.
    ///
    init(copyingFrom sendView: SendView) {
        let accessType: SendAccessType = if sendView.hasPassword {
            .anyoneWithPassword
        } else {
            SendAccessType(authType: sendView.authType)
        }

        self.init(
            accessType: accessType,
            isHideMyEmailOn: sendView.hideEmail,
            isHideTextByDefaultOn: sendView.text?.hidden ?? false,
            maximumAccessCount: sendView.maxAccessCount.map(Int.init) ?? 0,
            mode: .add,
            name: sendView.name,
            notes: sendView.notes ?? "",
            recipientEmails: sendView.emails.isEmpty ? [""] : sendView.emails,
            text: sendView.text?.text ?? "",
            type: SendType(sendType: sendView.type),
        )
    }

    /// Returns a `SendView` based on the properties of the `AddEditSendItemState`.
    ///
    /// - Throws: `DataMappingError.invalidData` if `type` is `.unknown`. This shouldn't happen in
    ///   practice, since the UI's type picker never offers `.unknown`.
    ///
    func newSendView() throws -> SendView {
        guard let sdkType = BitwardenSdk.SendType(type: type) else {
            throw DataMappingError.invalidData
        }

        let deletionDate = deletionDate.calculateDate() ?? Date()

        // Determine if the send should have a password:
        // - If access type is not "Anyone with password", no password
        // - If a new password is entered, the send has a password
        // - If editing and no new password entered, preserve the original password state
        let hasPassword: Bool = if accessType != .anyoneWithPassword {
            false
        } else if !password.isEmpty {
            true
        } else {
            originalSendView?.hasPassword ?? false
        }

        return SendView(
            id: id,
            accessId: accessId,
            name: name,
            notes: notes.nilIfEmpty,
            key: key,
            newPassword: accessType == .anyoneWithPassword ? password.nilIfEmpty : nil,
            hasPassword: hasPassword,
            type: sdkType,
            file: type == .file ? newFileView() : nil,
            text: type == .text ? newTextView() : nil,
            // The app only creates v1 sends, which carry no send item payload.
            data: nil,
            maxAccessCount: maximumAccessCount == 0 ? nil : UInt32(maximumAccessCount),
            accessCount: 0, // Defaulting to `0`, since the API ignores the values we set here.
            disabled: isDeactivateThisSendOn,
            hideEmail: isHideMyEmailOn,
            revisionDate: Date(),
            deletionDate: deletionDate,
            // If the send has an expiration date, reset it to the deletion date to prevent a server
            // error which disallows editing a send after it has expired.
            expirationDate: expirationDate != nil ? deletionDate : nil,
            emails: accessType == .specificPeople ? normalizedRecipientEmails : [],
            authType: accessType.authType,
        )
    }

    /// Determines whether the trash icon should be shown for the recipient email at the given index.
    /// Hides the trash icon when there's only one empty email field.
    ///
    /// - Parameter index: The index of the recipient email field.
    /// - Returns: `true` if the trash icon should be shown, `false` otherwise.
    ///
    func shouldShowTrashIcon(for index: Int) -> Bool {
        // Hide trash only when it's the first and only email field and it's empty
        let isFirstAndOnlyEmptyEmail = index == 0
            && recipientEmails.count == 1
            && (recipientEmails[safeIndex: index]?.isEmpty ?? true)
        return !isFirstAndOnlyEmptyEmail
    }

    /// Returns a `SendTextView` based on the properties of the `AddEditSendItemState`.
    ///
    private func newTextView() -> SendTextView {
        SendTextView(
            text: text,
            hidden: isHideTextByDefaultOn,
        )
    }

    /// Returns a `SendFileView` based on the properties of the `AddEditSendItemState`.
    ///
    private func newFileView() -> SendFileView {
        SendFileView(
            id: nil,
            fileName: fileName ?? "",
            size: nil,
            sizeName: nil,
        )
    }
}
