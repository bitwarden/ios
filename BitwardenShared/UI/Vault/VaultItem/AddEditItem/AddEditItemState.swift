import BitwardenKit
import BitwardenResources
import BitwardenSdk
import Foundation

/// A `Sendable` type to describe the state of a Cipher for `AddEditItemView`.
///
protocol AddEditItemState: Sendable {
    // MARK: Properties

    /// The info text to display when item is archived.
    var archiveInfoText: String { get }

    /// The bank account item state.
    var bankAccountItemState: BankAccountItemState { get set }

    /// The card item state.
    var cardItemState: CardItemState { get set }

    /// Whether or not this item can be assigned to collections.
    var canAssignToCollection: Bool { get }

    /// Whether the user is able to archive the item.
    var canBeArchived: Bool { get }

    /// Whether the user is able to delete the item.
    var canBeDeleted: Bool { get }

    /// Whether the user is able to unarchive the item.
    var canBeUnarchived: Bool { get }

    /// Whether or not this item can be moved to an organization.
    var canMoveToOrganization: Bool { get }

    /// The Cipher underpinning the state
    var cipher: CipherView { get }

    /// The list of collection IDs that the cipher is included in.
    var collectionIds: [String] { get set }

    /// The full list of collections for the user, across all organizations.
    var allUserCollections: [CollectionView] { get set }

    /// The list of collections that can be selected from for the current owner.
    var collectionsForOwner: [CollectionView] { get }

    /// The Add or Existing Configuration.
    var configuration: CipherItemState.Configuration { get }

    /// The custom fields state.
    var customFieldsState: AddEditCustomFieldsState { get set }

    /// The driver's license item state.
    var driversLicenseItemState: DriversLicenseItemState { get set }

    /// The folder this item should be added to.
    var folder: DefaultableType<FolderView> { get set }

    /// The identifier of the folder for this item.
    var folderId: String? { get set }

    /// The list of all folders that the item could be added to.
    var folders: [DefaultableType<FolderView>] { get set }

    /// The title of the folder-assignment field.
    var folderTitle: String { get }

    /// The state for guided tour view.
    var guidedTourViewState: GuidedTourViewState { get set }

    /// Whether the user belongs to any organization.
    var hasOrganizations: Bool { get }

    /// The state for a identity type item.
    var identityState: IdentityItemState { get set }

    /// Whether the additional options section is expanded.
    var isAdditionalOptionsExpanded: Bool { get set }

    /// A flag indicating if this item is favorited.
    var isFavoriteOn: Bool { get set }

    /// If account is eligible for Learn New Login Action Card.
    var isLearnNewLoginActionCardEligible: Bool { get set }

    /// A flag indicating if master password re-prompt is required.
    var isMasterPasswordRePromptOn: Bool { get set }

    /// Whether the policy is enforced to disable personal vault ownership.
    var isPersonalOwnershipDisabled: Bool { get set }

    /// Whether the user's reverse Premium trial is running.
    var isPremiumTrialActive: Bool { get set }

    /// Whether the cipher is read-only.
    var isReadOnly: Bool { get }

    /// Whether the `vfo1-foundation` feature flag is enabled.
    var isVfo1FoundationFeatureFlagEnabled: Bool { get set }

    /// The state for a login type item.
    var loginState: LoginItemState { get set }

    /// The name of this item.
    var name: String { get set }

    /// The view's navigation title.
    var navigationTitle: String { get }

    /// The notes for this item.
    var notes: String { get set }

    /// The organization ID of the cipher, if the cipher is owned by an organization.
    var organizationId: String? { get }

    /// The organization IDs that have `.personalOwnership` policy applied.
    var organizationsWithPersonalOwnershipPolicy: [String] { get set }

    /// The owner of this item.
    var owner: CipherOwner? { get set }

    /// The title to display for the ownership field.
    var ownerFieldTitle: String { get }

    /// The list of ownership options to allow the user to select from.
    var ownershipOptions: [CipherOwner] { get set }

    /// The passport item state.
    var passportItemState: PassportItemState { get set }

    /// If master password reprompt toggle should be shown.
    var showMasterPasswordReprompt: Bool { get set }

    /// Whether the item should be displayed as archived.
    var shouldDisplayAsArchived: Bool { get }

    /// A computed property that indicates if we should show the learn new login action card.
    var shouldShowLearnNewLoginActionCard: Bool { get }

    /// The SSH key item state.
    var sshKeyState: SSHKeyItemState { get set }

    /// A toast message to show in the view.
    var toast: Toast? { get set }

    /// What cipher type this item is.
    var type: CipherType { get set }

    /// When this item was last updated.
    var updatedDate: Date { get set }

    /// The url to open in the device's web browser.
    var url: URL? { get set }

    /// Toggles whether the cipher is included in the specified collection.
    ///
    /// - Parameters:
    ///   - newValue: Whether the cipher is included in the collection.
    ///   - collectionId: The identifier of the collection.
    ///
    mutating func toggleCollection(newValue: Bool, collectionId: String)

    /// Selects the `.defaultUserCollection` if needed, mainly checking the organization policies apply.
    mutating func selectDefaultCollectionIfNeeded()

    /// Updates the `CipherView` fields of `CipherItemState` with an updated `CipherView`,
    /// optionally preserving a TOTP state that should take precedence over the cipher view.
    /// All other login fields (password, username, URIs, etc.) are updated normally from the
    /// cipher view.
    ///
    /// - Parameters:
    ///   - cipherView: The updated `CipherView`.
    ///   - preservingTOTPState: When non-nil, this TOTP state takes precedence over whatever
    ///     value is derived from the cipher view. Pass `nil` to let the cipher view's TOTP value
    ///     apply normally.
    ///
    mutating func update(
        from cipherView: CipherView,
        preservingTOTPState: LoginTOTPState?,
    )
}

extension AddEditItemState {
    /// Updates the `CipherView` fields of `CipherItemState` with an updated `CipherView`.
    /// This will preserve any additional UI properties on the state.
    ///
    /// - Parameter cipherView: The updated `CipherView`.
    ///
    mutating func update(from cipherView: CipherView) {
        update(from: cipherView, preservingTOTPState: nil)
    }
}

/// extension for `GuidedTourStepState` to provide states for learn new login guided tour.
extension GuidedTourStepState {
    /// The first step of the learn new login guided tour.
    static let loginStep1 = GuidedTourStepState(
        arrowHorizontalPosition: .center,
        spotlightShape: .circle,
        title: Localizations.useThisButtonToGenerateANewUniquePassword,
    )

    /// The second step of the learn new login guided tour.
    static let loginStep2 = GuidedTourStepState(
        arrowHorizontalPosition: .center,
        spotlightShape: .rectangle(cornerRadius: 8),
        title: Localizations.youWillOnlyNeedToSetUpAnAuthenticatorKeyDescriptionLong,
    )

    /// The third step of the learn new login guided tour.
    static let loginStep3 = GuidedTourStepState(
        arrowHorizontalPosition: .center,
        spotlightShape: .rectangle(cornerRadius: 8),
        title: Localizations.youMustAddAWebAddressToUseAutofillToAccessThisAccount,
    )
}
