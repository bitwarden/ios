// swiftlint:disable:this file_name

import BitwardenKit
import BitwardenKitMocks
import InlineSnapshotTesting
import XCTest

@testable import BitwardenShared
@testable import BitwardenSharedMocks

// MARK: - VaultListSectionsBuilderFolderTests

class VaultListSectionsBuilderFolderTests: BitwardenTestCase { // swiftlint:disable:this type_body_length
    // MARK: Properties

    var clientService: MockClientService!
    var configService: MockConfigService!
    var errorReporter: MockErrorReporter!
    var subject: DefaultVaultListSectionsBuilder!

    // MARK: Setup & Teardown

    override func setUp() {
        super.setUp()

        clientService = MockClientService()
        configService = MockConfigService()
        errorReporter = MockErrorReporter()
    }

    override func tearDown() {
        super.tearDown()

        clientService = nil
        configService = nil
        errorReporter = nil
        subject = nil
    }

    // MARK: Tests

    /// `addFoldersSection(nestedFolderId:)` adds the folders section to the list of sections
    /// with the count of ciphers per folder.
    func test_addFoldersSection_noNestedFolderId() async throws {
        setUpSubject(
            withData: VaultListPreparedData(
                folders: [
                    .fixture(id: "1", name: "folder1"),
                    .fixture(id: "2", name: "afolder2"),
                    .fixture(id: "3", name: "folder3"),
                ],
                folderCipherIds: [
                    "1": .cipherIds(20, prefix: "folder1"),
                    "2": .cipherIds(5, prefix: "folder2"),
                ],
            ),
        )

        let vaultListData = try await subject.addFoldersSection().build()

        assertInlineSnapshot(of: vaultListData.sections.dump(), as: .lines) {
            """
            Section[Folders]: Folders
              - Group[2]: afolder2 (5)
              - Group[1]: folder1 (20)
              - Group[3]: folder3 (0)
            """
        }
    }

    /// `addFoldersSection(nestedFolderId:)` names the section "My folders" when the
    /// `vfo1-foundation` feature flag is enabled.
    @MainActor
    func test_addFoldersSection_vfo1FoundationEnabled() async throws {
        configService.featureFlagsBool[.vfo1Foundation] = true
        setUpSubject(
            withData: VaultListPreparedData(
                folders: [
                    .fixture(id: "1", name: "folder1"),
                ],
            ),
        )

        let vaultListData = try await subject.addFoldersSection().build()

        assertInlineSnapshot(of: vaultListData.sections.dump(), as: .lines) {
            """
            Section[Folders]: My folders
              - Group[1]: folder1 (0)
            """
        }
    }

    /// `addFoldersSection(nestedFolderId:)` adds the folders section to the list of sections
    /// with the count of ciphers per folder. However, given that one of them has `nil` ID, it's ignored and
    /// a error is logged.
    func test_addFoldersSection_noNestedFolderIdWithAFolderIdNil() async throws {
        setUpSubject(
            withData: VaultListPreparedData(
                folders: [
                    .fixture(id: nil, name: "folder1"),
                    .fixture(id: "2", name: "afolder2"),
                    .fixture(id: "3", name: "folder3"),
                ],
                folderCipherIds: [
                    "1": .cipherIds(20, prefix: "folder1"),
                    "2": .cipherIds(5, prefix: "folder2"),
                ],
            ),
        )

        let vaultListData = try await subject.addFoldersSection().build()

        assertInlineSnapshot(of: vaultListData.sections.dump(), as: .lines) {
            """
            Section[Folders]: Folders
              - Group[2]: afolder2 (5)
              - Group[3]: folder3 (0)
            """
        }
        XCTAssertEqual(
            errorReporter.errors.first as? NSError,
            BitwardenError.dataError("Received a folder from the API with a missing ID."),
        )
    }

    /// `addFoldersSection(nestedFolderId:)` adds the folders section to the list of sections
    /// with the count of ciphers per folder under the nested folder ID, including the unique ciphers
    /// of each folder's descendant folders.
    func test_addFoldersSection_withNestedFolderId() async throws {
        setUpSubject(
            withData: VaultListPreparedData(
                folders: [
                    .fixture(id: "1", name: "folder1"),
                    .fixture(id: "2", name: "fol2"),
                    .fixture(id: "3", name: "fol2/sub1"),
                    .fixture(id: "4", name: "fol2/sub2"),
                    .fixture(id: "5", name: "fol2/sub2/sub1"),
                ],
                folderCipherIds: [
                    "3": .cipherIds(15, prefix: "folder3"),
                    "4": .cipherIds(6, prefix: "folder4"),
                    "5": ["folder4-cipher-0", "folder5-cipher-0"],
                ],
            ),
        )

        let vaultListData = try await subject.addFoldersSection(nestedFolderId: "2").build()

        assertInlineSnapshot(of: vaultListData.sections.dump(), as: .lines) {
            """
            Section[Folders]: Folders
              - Group[3]: sub1 (15)
              - Group[4]: sub2 (7)
            """
        }
    }

    /// `addFoldersSection(nestedFolderId:)` adds the folders section to the list of sections
    /// with the count of ciphers per folder and the "No Folder" section.
    func test_addFoldersSection_withNoFolderSection() async throws {
        setUpSubject(
            withData: VaultListPreparedData(
                folders: [
                    .fixture(id: "1", name: "folder1"),
                    .fixture(id: "2", name: "afolder2"),
                    .fixture(id: "3", name: "folder3"),
                ],
                folderCipherIds: [
                    "1": .cipherIds(20, prefix: "folder1"),
                    "2": .cipherIds(5, prefix: "folder2"),
                ],
                noFolderItems: [
                    .fixture(cipherListView: .fixture(id: "2", name: "Cipher2")),
                    .fixture(cipherListView: .fixture(id: "3", name: "Cipher3")),
                    .fixture(cipherListView: .fixture(id: "1", name: "Cipher1")),
                ],
            ),
        )

        let vaultListData = try await subject.addFoldersSection().build()

        assertInlineSnapshot(of: vaultListData.sections.dump(), as: .lines) {
            """
            Section[Folders]: Folders
              - Group[2]: afolder2 (5)
              - Group[1]: folder1 (20)
              - Group[3]: folder3 (0)
            Section[NoFolder]: No Folder
              - Cipher: Cipher1
              - Cipher: Cipher2
              - Cipher: Cipher3
            """
        }
    }

    /// `addFoldersSection(:)` adds the "No Folder" section even when there are no
    /// other folders.
    func test_addFoldersSection_noFolderWithEmptyFolders() async throws {
        setUpSubject(
            withData: VaultListPreparedData(
                folders: [],
                noFolderItems: [
                    .fixture(cipherListView: .fixture(id: "2", name: "Cipher2")),
                    .fixture(cipherListView: .fixture(id: "3", name: "Cipher3")),
                    .fixture(cipherListView: .fixture(id: "1", name: "Cipher1")),
                ],
            ),
        )

        let vaultListData = try await subject.addFoldersSection().build()

        assertInlineSnapshot(of: vaultListData.sections.dump(), as: .lines) {
            """
            Section[NoFolder]: No Folder
              - Cipher: Cipher1
              - Cipher: Cipher2
              - Cipher: Cipher3
            """
        }
    }

    /// `addFoldersSection(nestedFolderId:)` adds the folders section to the list of sections
    /// with the count of ciphers per folder and a "No Folder" item because there are collections.
    func test_addFoldersSection_withNoFolderItem() async throws {
        setUpSubject(
            withData: VaultListPreparedData(
                collections: [.fixture()],
                folders: [
                    .fixture(id: "1", name: "folder1"),
                    .fixture(id: "2", name: "afolder2"),
                    .fixture(id: "3", name: "folder3"),
                ],
                folderCipherIds: [
                    "1": .cipherIds(20, prefix: "folder1"),
                    "2": .cipherIds(5, prefix: "folder2"),
                ],
                noFolderItems: [
                    .fixture(cipherListView: .fixture(id: "1", name: "Cipher1")),
                    .fixture(cipherListView: .fixture(id: "2", name: "Cipher2")),
                    .fixture(cipherListView: .fixture(id: "3", name: "Cipher3")),
                ],
            ),
        )

        let vaultListData = try await subject.addFoldersSection().build()

        assertInlineSnapshot(of: vaultListData.sections.dump(), as: .lines) {
            """
            Section[Folders]: Folders
              - Group[2]: afolder2 (5)
              - Group[1]: folder1 (20)
              - Group[3]: folder3 (0)
              - Group[NoFolderFolderItem]: No Folder (3)
            """
        }
    }

    /// `addFoldersSection(nestedFolderId:)` adds the folders section to the list of sections
    /// with the count of ciphers per folder and a "No Folder" item because there are more than 100 items.
    func test_addFoldersSection_withNoFolderItemWhenMoreThan100() async throws {
        var noFolderItems: [VaultListItem] = []
        for cipherIndex in 1 ... 101 {
            noFolderItems.append(
                .fixture(cipherListView: .fixture(id: "\(cipherIndex)", name: "Cipher\(cipherIndex)")),
            )
        }
        setUpSubject(
            withData: VaultListPreparedData(
                folders: [
                    .fixture(id: "1", name: "folder1"),
                    .fixture(id: "2", name: "afolder2"),
                    .fixture(id: "3", name: "folder3"),
                ],
                folderCipherIds: [
                    "1": .cipherIds(20, prefix: "folder1"),
                    "2": .cipherIds(5, prefix: "folder2"),
                ],
                noFolderItems: noFolderItems,
            ),
        )

        let vaultListData = try await subject.addFoldersSection().build()

        assertInlineSnapshot(of: vaultListData.sections.dump(), as: .lines) {
            """
            Section[Folders]: Folders
              - Group[2]: afolder2 (5)
              - Group[1]: folder1 (20)
              - Group[3]: folder3 (0)
              - Group[NoFolderFolderItem]: No Folder (101)
            """
        }
    }

    /// `addFoldersSection(nestedFolderId:)` includes the unique ciphers of all descendant folders at
    /// any depth in a folder's count.
    func test_addFoldersSection_countIncludesDescendantFolders() async throws {
        setUpSubject(
            withData: VaultListPreparedData(
                folders: [
                    .fixture(id: "1", name: "F1"),
                    .fixture(id: "2", name: "F1/Child1"),
                    .fixture(id: "3", name: "F1/Child1/Grandchild"),
                    .fixture(id: "4", name: "F1/Child2"),
                ],
                folderCipherIds: [
                    "1": ["a", "b", "c", "d"],
                    "2": ["e", "f"],
                    "3": ["g", "h"],
                    "4": ["d", "i"],
                ],
            ),
        )

        let vaultListData = try await subject.addFoldersSection().build()

        assertInlineSnapshot(of: vaultListData.sections.dump(), as: .lines) {
            """
            Section[Folders]: Folders
              - Group[1]: F1 (9)
            """
        }
    }

    // MARK: Private

    /// Sets up the subject with the appropriate `VaultListPreparedData`.
    func setUpSubject(withData: VaultListPreparedData) {
        let collectionHelper = MockCollectionHelper()
        collectionHelper.orderClosure = { collections in collections }
        subject = DefaultVaultListSectionsBuilder(
            clientService: clientService,
            collectionHelper: collectionHelper,
            configService: configService,
            errorReporter: errorReporter,
            premiumStatusService: MockPremiumStatusService.withDefaults(),
            withData: withData,
        )
    }
}
