import BitwardenKit
import BitwardenResources
import BitwardenSdk
import Foundation

// MARK: - DefaultCollectionOption

/// A menu option representing either no default collection or a specific collection.
enum DefaultCollectionOption: Equatable, Hashable, Menuable, Sendable {
    /// A specific collection selected as the default.
    case collection(id: String, name: String)

    /// No default collection selected.
    case none

    // MARK: Properties

    /// The collection ID when a specific collection is selected, or `nil` for `.none`.
    var collectionId: String? {
        switch self {
        case let .collection(id, _):
            id
        case .none:
            nil
        }
    }

    var localizedName: String {
        switch self {
        case let .collection(_, name):
            name
        case .none:
            Localizations.none
        }
    }
}

// MARK: - VaultSettingsState

/// An object that defines the current state of the `VaultSettingsView`.
///
struct VaultSettingsState {
    // MARK: Properties

    /// All writable collections across the user's organizations.
    var allWritableCollections: [CollectionView] = []

    /// The state of the badges in the settings tab.
    var badgeState: SettingsBadgeState?

    /// The available options for the default collection menu.
    var defaultCollectionOptions: [DefaultCollectionOption] = [.none]

    /// The available options for the default owner menu.
    var defaultOwnerOptions: [CipherOwner] = []

    /// Whether the user belongs to at least one confirmed, enabled organization.
    var hasOrganizations = false

    /// The currently selected default collection option.
    var selectedDefaultCollection: DefaultCollectionOption = .none

    /// The currently selected default owner option.
    var selectedDefaultOwner: CipherOwner = .personal(displayName: Localizations.myVault)

    /// The import items URL.
    var url: URL?

    // MARK: Computed Properties

    /// Whether the default collection setting should be shown.
    var shouldShowDefaultItemCollectionSettings: Bool {
        shouldShowDefaultItemOwnerSettings && selectedDefaultOwner.organizationId != nil
    }

    /// Whether the default owner settings section should be shown.
    var shouldShowDefaultItemOwnerSettings: Bool {
        hasOrganizations && !defaultOwnerOptions.isEmpty
    }

    /// Whether the import logins action card should be shown.
    var shouldShowImportLoginsActionCard: Bool {
        badgeState?.importLoginsSetupProgress == .setUpLater
    }

    // MARK: Methods

    /// Builds the default collection menu options for the given owner.
    ///
    /// - Parameters:
    ///   - owner: The selected cipher owner.
    ///   - collections: The user's writable collections across all organizations.
    /// - Returns: Menu options starting with `.none`, followed by writable collections for the owner.
    ///
    static func collectionOptions(
        for owner: CipherOwner,
        in collections: [CollectionView],
    ) -> [DefaultCollectionOption] {
        guard let organizationId = owner.organizationId else {
            return [.none]
        }
        let matching = collections.compactMap { collection -> DefaultCollectionOption? in
            guard collection.organizationId == organizationId,
                  let id = collection.id else {
                return nil
            }
            return .collection(id: id, name: collection.name)
        }
        return [.none] + matching
    }

    /// Computes the available owner menu options, restricting choices to policy organizations when
    /// a `.personalOwnership` policy applies and matches at least one organization.
    ///
    /// - Parameters:
    ///   - organizations: Confirmed, enabled organization ownership options.
    ///   - policyOrgIds: Organization IDs applying the `.personalOwnership` policy to the user.
    /// - Returns: The owner options to display in the menu.
    ///
    static func ownerOptions(
        for organizations: [CipherOwner],
        policyOrgIds: [String],
    ) -> [CipherOwner] {
        guard !policyOrgIds.isEmpty else {
            return [.personal(displayName: Localizations.myVault)] + organizations
        }
        let policyOrganizations = organizations.filter { owner in
            guard let orgId = owner.organizationId else { return false }
            return policyOrgIds.contains(orgId)
        }
        return policyOrganizations.isEmpty ? organizations : policyOrganizations
    }
}
