import BitwardenKit
import BitwardenResources
import BitwardenSdk
import Combine
import Foundation
import OSLog

// MARK: - VaultListSectionsBuilder

/// A protocol for a vault list builder which helps build items and sections for the vault lists.
protocol VaultListSectionsBuilder { // sourcery: AutoMockable
    /// Adds passwords and Fido2 items combined for Autofill vault list in multiple sections.
    /// - Parameter searchText: The text query to search ciphers.
    /// - Parameter rpID: The relying party identifier of the Fido2 request.
    /// - Returns: The builder for fluent code.
    func addAutofillCombinedMultipleSection(searchText: String?, rpID: String?) -> VaultListSectionsBuilder

    /// Adds a section with passwords and Fido2 items for Autofill vault list in a combined single section.
    /// - Returns: The builder for fluent code.
    func addAutofillCombinedSingleSection() -> VaultListSectionsBuilder

    /// Adds a section with passwords items for Autofill vault list.
    /// - Returns: The builder for fluent code.
    func addAutofillPasswordsSection() -> VaultListSectionsBuilder

    /// Adds the list of IDs for ciphers which failed to decrypt.
    /// - Returns: The builder for fluent code.
    func addCipherDecryptionFailureIds() -> VaultListSectionsBuilder

    /// Adds a section with available collections or that correspond under the `nestedCollectionId` if passed.
    /// - Parameter nestedCollectionId: Filters the collections that are under the specified ID, if any.
    /// - Returns: The builder for fluent code.
    func addCollectionsSection(nestedCollectionId: String?) async throws -> VaultListSectionsBuilder

    /// Adds a section with favorite items.
    /// - Returns: The builder for fluent code.
    func addFavoritesSection() -> VaultListSectionsBuilder

    /// Adds a section with available folders or that correspond under the `nestedFolderId` if passed.
    /// - Parameter nestedFolderId: Filters the folders that are under the specified ID, if any.
    /// - Returns: The builder for fluent code.
    func addFoldersSection(nestedFolderId: String?) async throws -> VaultListSectionsBuilder

    /// Adds a section items belonging to a group filtered in the prepared data.
    /// - Returns: The builder for fluent code.
    func addGroupSection() -> VaultListSectionsBuilder

    /// Adds a section with search results items.
    /// - Parameter options: The vault list options configured.
    /// - Returns: The builder for fluent code.
    func addSearchResultsSection(options: VaultListOptions) -> VaultListSectionsBuilder

    /// Adds a section with TOTP items.
    /// - Returns: The builder for fluent code.
    func addTOTPSection() -> VaultListSectionsBuilder

    /// Adds a section with hidden items: archived and trash (deleted) items.
    /// - Returns: The builder for fluent code.
    func addHiddenItemsSection() async -> VaultListSectionsBuilder

    /// Adds a section with items types.
    /// - Returns: The builder for fluent code.
    func addTypesSection() -> VaultListSectionsBuilder

    /// Builds and returns the vault list data.
    /// - Returns: The built vault list data.
    func build() -> VaultListData
}

extension VaultListSectionsBuilder {
    /// Adds passwords and Fido2 items combined for Autofill vault list in multiple sections.
    /// - Parameter rpID: The relying party identifier of the Fido2 request.
    /// - Returns: The builder for fluent code.
    func addAutofillCombinedMultipleSection(rpID: String?) -> VaultListSectionsBuilder {
        addAutofillCombinedMultipleSection(searchText: nil, rpID: rpID)
    }

    /// Adds a section with available collections.
    /// - Returns: The builder for fluent code.
    func addCollectionsSection() async throws -> VaultListSectionsBuilder {
        try await addCollectionsSection(nestedCollectionId: nil)
    }

    /// Adds a section with available folders.
    /// - Returns: The builder for fluent code.
    func addFoldersSection() async throws -> VaultListSectionsBuilder {
        try await addFoldersSection(nestedFolderId: nil)
    }
}

// MARK: - DefaultVaultListSectionsBuilder

/// The default vault list sections builder.
class DefaultVaultListSectionsBuilder: VaultListSectionsBuilder { // swiftlint:disable:this type_body_length
    // MARK: Properties

    /// The service used by the application to handle encryption and decryption tasks.
    let clientService: ClientService
    /// The helper functions for collections.
    let collectionHelper: CollectionHelper
    /// The service used by the application to determine feature flag state.
    let configService: ConfigService
    /// The service used by the application to report non-fatal errors.
    let errorReporter: ErrorReporter
    /// The service used to determine whether an account has access to Premium features.
    let premiumStatusService: PremiumStatusService
    /// Vault list data prepared to  be used by the builder.
    var preparedData: VaultListPreparedData
    /// The vault list data to build.
    private var vaultListData = VaultListData()

    // MARK: Init

    /// Initializes a `DefaultVaultListSectionsBuilder`.
    /// - Parameters:
    ///   - clientService: The service used by the application to handle encryption and decryption tasks.
    ///   - collectionHelper: The helper functions for collections.
    ///   - configService: The service used by the application to determine feature flag state.
    ///   - errorReporter: The service used by the application to report non-fatal errors.
    ///   - premiumStatusService: The service used to determine whether an account has access to Premium features.
    ///   - preparedData: `VaultListPreparedData` to be used as input to build the sections where the caller
    ///   decides which to include depending on the builder methods called.
    init(
        clientService: ClientService,
        collectionHelper: CollectionHelper,
        configService: ConfigService,
        errorReporter: ErrorReporter,
        premiumStatusService: PremiumStatusService,
        withData preparedData: VaultListPreparedData,
    ) {
        self.clientService = clientService
        self.collectionHelper = collectionHelper
        self.configService = configService
        self.errorReporter = errorReporter
        self.premiumStatusService = premiumStatusService
        self.preparedData = preparedData
    }

    // MARK: Methods

    func addAutofillCombinedMultipleSection(searchText: String?, rpID: String?) -> VaultListSectionsBuilder {
        if !preparedData.fido2Items.isEmpty, let rpID {
            vaultListData.sections.append(VaultListSection(
                id: Localizations.passkeysForX(searchText ?? rpID),
                items: preparedData.fido2Items.sorted(using: VaultListItem.defaultSortDescriptor),
                name: Localizations.passkeysForX(searchText ?? rpID),
            ))
        }

        if !preparedData.groupItems.isEmpty {
            let passwordsSectionName = if let rpID {
                Localizations.passwordsForX(rpID)
            } else if let searchText {
                Localizations.passwordsForX(searchText)
            } else {
                Localizations.passwords
            }

            vaultListData.sections.append(VaultListSection(
                id: passwordsSectionName,
                items: preparedData.groupItems.sorted(using: VaultListItem.defaultSortDescriptor),
                name: passwordsSectionName,
            ))
        }

        return self
    }

    func addAutofillCombinedSingleSection() -> VaultListSectionsBuilder {
        guard !preparedData.groupItems.isEmpty || !preparedData.fido2Items.isEmpty else {
            return self
        }

        let items = preparedData.groupItems + preparedData.fido2Items
        vaultListData.sections.append(VaultListSection(
            id: Localizations.chooseALoginToSaveThisPasskeyTo,
            items: items.sorted(using: VaultListItem.defaultSortDescriptor),
            name: Localizations.chooseALoginToSaveThisPasskeyTo,
        ))
        return self
    }

    func addAutofillPasswordsSection() -> VaultListSectionsBuilder {
        let matchingItems = preparedData.exactMatchItems.sorted(using: VaultListItem.defaultSortDescriptor)
            + preparedData.fuzzyMatchItems.sorted(using: VaultListItem.defaultSortDescriptor)
        let otherItems = preparedData.otherMatchItems.sorted(using: VaultListItem.defaultSortDescriptor)

        guard !matchingItems.isEmpty || !otherItems.isEmpty else {
            return self
        }

        // When nothing matches the current URI, keep a single header-less section listing every
        // login so the picker is never empty.
        guard !matchingItems.isEmpty else {
            vaultListData.sections.append(VaultListSection(
                id: "AutofillPasswords",
                items: otherItems,
                name: "",
            ))
            return self
        }

        vaultListData.sections.append(VaultListSection(
            id: "AutofillPasswords",
            items: matchingItems,
            name: Localizations.recommended,
        ))

        // Logins that don't match the current URI (for example, ones imported without an Autofill
        // URI) are still listed below the recommendations so they remain selectable.
        if !otherItems.isEmpty {
            vaultListData.sections.append(VaultListSection(
                id: "AutofillAllItems",
                items: otherItems,
                name: Localizations.allItems,
            ))
        }

        return self
    }

    func addCipherDecryptionFailureIds() -> VaultListSectionsBuilder {
        vaultListData.cipherDecryptionFailureIds = preparedData.cipherDecryptionFailureIds
        return self
    }

    func addCollectionsSection(nestedCollectionId: String? = nil) async throws -> VaultListSectionsBuilder {
        guard !preparedData.collections.isEmpty else {
            return self
        }

        let isVfo1FoundationEnabled: Bool = await configService.getFeatureFlag(.vfo1Foundation)

        let collections = try await clientService.vault().collections()
            .decryptList(collections: preparedData.collections)

        let collectionTree = try await collectionHelper.order(collections)
            .asNestedNodes()

        let nestedCollections = if let nestedCollectionId {
            collectionTree.getTreeNodeObject(with: nestedCollectionId)?.children
        } else {
            collectionTree.rootNodes
        }

        guard let nestedCollections else { return self }

        let collectionItems: [VaultListItem] = nestedCollections.compactMap { collectionNode in
            let collection = collectionNode.node
            guard let collectionId = collection.id else {
                self.errorReporter.log(
                    error: BitwardenError.dataError("Received a collection from the API with a missing ID."),
                )
                return nil
            }
            return VaultListItem(
                id: collectionId,
                isVfo1FoundationFeatureFlagEnabled: isVfo1FoundationEnabled,
                itemType: .group(
                    .collection(id: collectionId, name: collectionNode.name, organizationId: collection.organizationId),
                    cipherCount(for: collectionNode, cipherIds: preparedData.collectionCipherIds),
                ),
            )
        }

        if !collectionItems.isEmpty {
            vaultListData.sections.append(
                VaultListSection(
                    id: "Collections",
                    items: collectionItems,
                    name: isVfo1FoundationEnabled ? Localizations.sharedFolders : Localizations.collections,
                ),
            )
        }
        return self
    }

    func addFavoritesSection() -> VaultListSectionsBuilder {
        if !preparedData.favorites.isEmpty {
            vaultListData.sections.append(VaultListSection(
                id: "Favorites",
                items: preparedData.favorites.sorted(using: VaultListItem.defaultSortDescriptor),
                name: Localizations.favorites,
            ))
        }
        return self
    }

    func addFoldersSection(nestedFolderId: String? = nil) async throws -> VaultListSectionsBuilder {
        let isVfo1FoundationEnabled: Bool = await configService.getFeatureFlag(.vfo1Foundation)

        let folderTree = try await clientService.vault().folders()
            .decryptList(folders: preparedData.folders)
            .sorted { $0.name.localizedStandardCompare($1.name) == .orderedAscending }
            .asNestedNodes()

        let folders: [TreeNode<FolderView>]? = if let nestedFolderId {
            folderTree.getTreeNodeObject(with: nestedFolderId)?.children
        } else {
            folderTree.rootNodes
        }

        guard let folders else { return self }

        var foldersVaultListItems = folderVaultListItems(from: folders)

        // Add no folder to folders item if needed.
        let showNoFolderCipherGroup = preparedData.collections.isEmpty
            && preparedData.noFolderItems.count < Constants.noFolderListSize
        if !showNoFolderCipherGroup, !preparedData.noFolderItems.isEmpty {
            foldersVaultListItems.append(
                VaultListItem(
                    id: "NoFolderFolderItem",
                    itemType: .group(.noFolder, preparedData.noFolderItems.count),
                ),
            )
        }

        if !foldersVaultListItems.isEmpty {
            vaultListData.sections.append(
                VaultListSection(
                    id: "Folders",
                    items: foldersVaultListItems,
                    name: isVfo1FoundationEnabled ? Localizations.myFolders : Localizations.folders,
                ),
            )
        }

        if showNoFolderCipherGroup, !preparedData.noFolderItems.isEmpty {
            vaultListData.sections.append(VaultListSection(
                id: "NoFolder",
                items: preparedData.noFolderItems.sorted(using: VaultListItem.defaultSortDescriptor),
                name: Localizations.folderNone,
            ))
        }

        return self
    }

    /// Builds the `VaultListItem`s for the folders section from a tree of folders, logging an
    /// error and skipping any folder with a missing ID.
    private func folderVaultListItems(from folders: [TreeNode<FolderView>]) -> [VaultListItem] {
        folders.compactMap { folderNode in
            guard let folderId = folderNode.node.id else {
                errorReporter.log(
                    error: BitwardenError.dataError("Received a folder from the API with a missing ID."),
                )
                return nil
            }
            return VaultListItem(
                id: folderId,
                itemType: .group(.folder(
                    id: folderId,
                    name: folderNode.name,
                ), cipherCount(for: folderNode, cipherIds: preparedData.folderCipherIds)),
            )
        }
    }

    func addGroupSection() -> VaultListSectionsBuilder {
        if !preparedData.groupItems.isEmpty {
            vaultListData.sections.append(
                VaultListSection(
                    id: "Items",
                    items: preparedData
                        .groupItems
                        .sorted(using: VaultListItem.defaultSortDescriptor),
                    name: Localizations.items,
                ),
            )
        }
        return self
    }

    func addHiddenItemsSection() async -> VaultListSectionsBuilder {
        var items: [VaultListItem] = []

        let hasPremium = await premiumStatusService.doesActiveAccountHavePremium()
        items.append(
            VaultListItem(
                id: "Archive",
                hasPremium: hasPremium,
                itemType: .group(.archive, preparedData.ciphersArchivedCount),
            ),
        )

        items.append(VaultListItem(id: "Trash", itemType: .group(.trash, preparedData.ciphersDeletedCount)))

        vaultListData.sections.append(
            VaultListSection(
                id: "HiddenItems",
                items: items,
                name: Localizations.hiddenItems,
            ),
        )
        return self
    }

    func addSearchResultsSection(options: VaultListOptions) -> VaultListSectionsBuilder {
        guard !preparedData.exactMatchItems.isEmpty || !preparedData.fuzzyMatchItems.isEmpty else {
            return self
        }

        let matchingItems = preparedData.exactMatchItems + preparedData.fuzzyMatchItems

        var sectionID = "SearchResults"
        var sectionName = ""

        if options.contains(.isInPickerMode) {
            sectionID = Localizations.matchingItems
            sectionName = Localizations.matchingItems
        }

        vaultListData.sections.append(
            VaultListSection(
                id: sectionID,
                items: matchingItems.sorted(using: VaultListItem.defaultSortDescriptor),
                name: sectionName,
            ),
        )
        return self
    }

    func addTOTPSection() -> VaultListSectionsBuilder {
        if preparedData.totpItemsCount > 0 {
            vaultListData.sections.append(VaultListSection(
                id: "TOTP",
                items: [
                    VaultListItem(
                        id: "Types.VerificationCodes",
                        itemType: .group(.totp, preparedData.totpItemsCount),
                    ),
                ],
                name: Localizations.totp,
            ))
        }
        return self
    }

    func addTypesSection() -> VaultListSectionsBuilder {
        var types = [
            VaultListItem(
                id: "Types.Logins",
                itemType: .group(.login, preparedData.countPerCipherType[.login, default: 0]),
            ),
        ]

        let cardCount = preparedData.countPerCipherType[.card, default: 0]
        if preparedData.restrictedOrganizationIds.isEmpty || cardCount != 0 {
            types.append(
                VaultListItem(
                    id: "Types.Cards",
                    itemType: .group(.card, cardCount),
                ),
            )
        }

        let bankAccountCount = preparedData.countPerCipherType[.bankAccount, default: 0]
        if preparedData.isNewItemTypesEnabled, bankAccountCount != 0 {
            types.append(newItemTypeRow(id: "Types.BankAccounts", group: .bankAccount, type: .bankAccount))
        }

        types.append(
            VaultListItem(
                id: "Types.Identities",
                itemType: .group(.identity, preparedData.countPerCipherType[.identity, default: 0]),
            ),
        )

        if preparedData.isNewItemTypesEnabled {
            types.append(newItemTypeRow(id: "Types.DriversLicense", group: .driversLicense, type: .driversLicense))
            types.append(newItemTypeRow(id: "Types.Passport", group: .passport, type: .passport))
        }

        types.append(
            contentsOf: [
                VaultListItem(
                    id: "Types.SecureNotes",
                    itemType: .group(.secureNote, preparedData.countPerCipherType[.secureNote, default: 0]),
                ),
                VaultListItem(
                    id: "Types.SSHKeys",
                    itemType: .group(.sshKey, preparedData.countPerCipherType[.sshKey, default: 0]),
                ),
            ],
        )

        vaultListData.sections.append(VaultListSection(id: "Types", items: types, name: Localizations.types))
        return self
    }

    /// Builds a Types-section row for a `.newItemTypes`-gated cipher type using its current count.
    private func newItemTypeRow(id: String, group: VaultListGroup, type: CipherType) -> VaultListItem {
        VaultListItem(id: id, itemType: .group(group, preparedData.countPerCipherType[type, default: 0]))
    }

    func build() -> VaultListData {
        defer { preparedData = VaultListPreparedData() }
        return vaultListData
    }

    // MARK: Private

    /// Returns the number of unique ciphers in a tree node and all of its descendant nodes at any
    /// depth. A cipher that belongs to multiple nodes within the subtree is only counted once.
    ///
    /// - Parameters:
    ///   - node: The tree node (e.g. collection or folder) to count the ciphers of.
    ///   - cipherIds: A dictionary mapping node IDs to the IDs of the ciphers directly in each node.
    /// - Returns: The number of unique ciphers in the node and its descendants.
    ///
    private func cipherCount<T>(for node: TreeNode<T>, cipherIds: [Uuid: Set<Uuid>]) -> Int {
        func collectCipherIds(in node: TreeNode<T>, into result: inout Set<Uuid>) {
            if let nodeId = node.node.id, let nodeCipherIds = cipherIds[nodeId] {
                result.formUnion(nodeCipherIds)
            }
            for child in node.children {
                collectCipherIds(in: child, into: &result)
            }
        }

        var uniqueCipherIds = Set<Uuid>()
        collectCipherIds(in: node, into: &uniqueCipherIds)
        return uniqueCipherIds.count
    }
}

// MARK: - VaultListPreparedData

/// Metadata helper object to hold temporary prepared (grouped, filtered, counted) data
/// the builder can then use to build the list sections.
struct VaultListPreparedData {
    /// The count of archived ciphers in the vault.
    var ciphersArchivedCount: Int = 0

    /// The list of cipher IDs that failed to decrypt.
    var cipherDecryptionFailureIds: [Uuid] = []

    /// The count of deleted (trashed) ciphers in the vault.
    var ciphersDeletedCount: Int = 0

    /// The list of collections available to the user.
    var collections: [Collection] = []

    /// A dictionary mapping collection IDs to the IDs of the ciphers directly in each collection.
    var collectionCipherIds: [Uuid: Set<Uuid>] = [:]

    /// A dictionary mapping cipher types to their counts in the vault.
    var countPerCipherType: [CipherType: Int] = [
        .bankAccount: 0,
        .card: 0,
        .driversLicense: 0,
        .identity: 0,
        .login: 0,
        .passport: 0,
        .secureNote: 0,
        .sshKey: 0,
    ]

    /// Vault list items that exactly match the search criteria.
    var exactMatchItems: [VaultListItem] = []

    /// Vault list items marked as favorites by the user.
    var favorites: [VaultListItem] = []

    /// Vault list items containing FIDO2 credentials.
    var fido2Items: [VaultListItem] = []

    /// The list of folders available to the user.
    var folders: [Folder] = []

    /// A dictionary mapping folder IDs to the IDs of the ciphers directly in each folder.
    var folderCipherIds: [Uuid: Set<Uuid>] = [:]

    /// Vault list items that partially match the search criteria.
    var fuzzyMatchItems: [VaultListItem] = []

    /// Vault list items belonging to the currently filtered group.
    var groupItems: [VaultListItem] = []

    /// Whether the `.newItemTypes` feature flag is enabled, gating the new cipher types.
    var isNewItemTypesEnabled = false

    /// Vault list items that are not assigned to any folder.
    var noFolderItems: [VaultListItem] = []

    /// Vault list items that don't match the current autofill URI.
    ///
    /// These are still shown in the password autofill picker (below the matching items) so that
    /// logins without a matching Autofill URI—for example ones imported without a URI—remain
    /// selectable.
    var otherMatchItems: [VaultListItem] = []

    /// Organization IDs with the `.restrictItemTypes` policy enabled.
    var restrictedOrganizationIds: [String] = []

    /// The count of items with TOTP codes in the vault.
    var totpItemsCount: Int = 0
} // swiftlint:disable:this file_length
