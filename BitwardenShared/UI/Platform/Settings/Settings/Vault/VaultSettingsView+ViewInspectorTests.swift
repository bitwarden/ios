// swiftlint:disable:this file_name
import BitwardenKit
import BitwardenKitMocks
import BitwardenResources
import ViewInspector
import XCTest

@testable import BitwardenShared

class VaultSettingsViewTests: BitwardenTestCase {
    // MARK: Properties

    var processor: MockProcessor<VaultSettingsState, VaultSettingsAction, VaultSettingsEffect>!
    var subject: VaultSettingsView!

    // MARK: Setup & Teardown

    override func setUp() {
        super.setUp()

        processor = MockProcessor(state: VaultSettingsState())
        let store = Store(processor: processor)

        subject = VaultSettingsView(store: store)
    }

    override func tearDown() {
        super.tearDown()

        processor = nil
        subject = nil
    }

    // MARK: Tests

    /// Updating the default collection picker dispatches `.defaultCollectionChanged` when an
    /// organization owner is selected.
    @MainActor
    func test_defaultCollectionChanged_updateValue() throws {
        let org = CipherOwner.organization(id: "org-1", name: "Org 1")
        let collection = DefaultCollectionOption.collection(id: "col-1", name: "Engineering")
        processor.state.hasOrganizations = true
        processor.state.defaultOwnerOptions = [org]
        processor.state.selectedDefaultOwner = org
        processor.state.defaultCollectionOptions = [.none, collection]
        processor.state.selectedDefaultCollection = .none

        let menuField = try subject.inspect().find(bitwardenMenuField: Localizations.defaultCollection)
        XCTAssertEqual(try menuField.find(ViewType.Menu.self).accessibilityIdentifier(), "DefaultCollectionChooser")
        try menuField.select(newValue: collection)
        XCTAssertEqual(processor.dispatchedActions.last, .defaultCollectionChanged(collection))
    }

    /// Selecting between collections with duplicate display names and resetting to `.none`
    /// dispatches `.defaultCollectionChanged` with the exact selected option.
    @MainActor
    func test_defaultCollectionChanged_duplicateNamesAndResetToNone() throws {
        let org = CipherOwner.organization(id: "org-1", name: "Org 1")
        let collection1 = DefaultCollectionOption.collection(id: "col-1", name: "Shared")
        let collection2 = DefaultCollectionOption.collection(id: "col-2", name: "Shared")
        processor.state.hasOrganizations = true
        processor.state.defaultOwnerOptions = [org]
        processor.state.selectedDefaultOwner = org
        processor.state.defaultCollectionOptions = [.none, collection1, collection2]
        processor.state.selectedDefaultCollection = collection1

        let menuField = try subject.inspect().find(bitwardenMenuField: Localizations.defaultCollection)
        XCTAssertEqual(try menuField.find(ViewType.Menu.self).accessibilityIdentifier(), "DefaultCollectionChooser")
        try menuField.select(newValue: collection2)
        XCTAssertEqual(processor.dispatchedActions.last, .defaultCollectionChanged(collection2))

        try menuField.select(newValue: DefaultCollectionOption.none)
        XCTAssertEqual(processor.dispatchedActions.last, .defaultCollectionChanged(.none))
    }

    /// The default owner and collection pickers are hidden when the user has no organizations.
    @MainActor
    func test_defaultItemOwnershipSettings_hidden() {
        XCTAssertThrowsError(try subject.inspect().find(bitwardenMenuField: Localizations.defaultOwner))
        XCTAssertThrowsError(try subject.inspect().find(bitwardenMenuField: Localizations.defaultCollection))
    }

    /// Selecting a distinct organization when two organizations share the same display name
    /// dispatches `.defaultOwnerChanged` with the chosen organization ID.
    @MainActor
    func test_defaultOwnerChanged_duplicateNames() throws {
        let org1 = CipherOwner.organization(id: "org-1", name: "Team")
        let org2 = CipherOwner.organization(id: "org-2", name: "Team")
        processor.state.hasOrganizations = true
        processor.state.defaultOwnerOptions = [org1, org2]
        processor.state.selectedDefaultOwner = org1

        let menuField = try subject.inspect().find(bitwardenMenuField: Localizations.defaultOwner)
        XCTAssertEqual(try menuField.find(ViewType.Menu.self).accessibilityIdentifier(), "DefaultOwnerChooser")
        try menuField.select(newValue: org2)
        XCTAssertEqual(processor.dispatchedActions.last, .defaultOwnerChanged(org2))
    }

    /// Updating the default owner picker dispatches `.defaultOwnerChanged`, and the collection
    /// picker is hidden while personal ownership is selected.
    @MainActor
    func test_defaultOwnerChanged_updateValue() throws {
        let personal = CipherOwner.personal(displayName: Localizations.myVault)
        let org = CipherOwner.organization(id: "org-1", name: "Org 1")
        processor.state.hasOrganizations = true
        processor.state.defaultOwnerOptions = [personal, org]
        processor.state.selectedDefaultOwner = personal

        let menuField = try subject.inspect().find(bitwardenMenuField: Localizations.defaultOwner)
        XCTAssertEqual(try menuField.find(ViewType.Menu.self).accessibilityIdentifier(), "DefaultOwnerChooser")
        XCTAssertThrowsError(try subject.inspect().find(bitwardenMenuField: Localizations.defaultCollection))

        try menuField.select(newValue: org)
        XCTAssertEqual(processor.dispatchedActions.last, .defaultOwnerChanged(org))
    }

    /// Tapping the export vault button dispatches the `.exportVaultTapped` action.
    @MainActor
    func test_exportVaultButton_tap() throws {
        let button = try subject.inspect().find(button: Localizations.exportVault)
        try button.tap()
        XCTAssertEqual(processor.dispatchedActions.last, .exportVaultTapped)
    }

    /// Tapping the folders button dispatches the `.foldersTapped` action.
    @MainActor
    func test_foldersButton_tap() throws {
        let button = try subject.inspect().find(button: Localizations.myFolders)
        try button.tap()
        XCTAssertEqual(processor.dispatchedActions.last, .foldersTapped)
    }

    /// Tapping the version button dispatches the `.importItemsTapped` action.
    @MainActor
    func test_importItemsButton_tap() throws {
        let button = try subject.inspect().find(button: Localizations.importItems)
        try button.tap()
        XCTAssertEqual(processor.dispatchedActions.last, .importItemsTapped)
    }

    /// The action card is hidden if the import logins setup progress is incomplete or complete.
    @MainActor
    func test_importLoginsActionCard_hidden() {
        processor.state.badgeState = .fixture(importLoginsSetupProgress: .incomplete)
        XCTAssertThrowsError(try subject.inspect().find(actionCard: Localizations.importSavedLogins))

        processor.state.badgeState = .fixture(importLoginsSetupProgress: .complete)
        XCTAssertThrowsError(try subject.inspect().find(actionCard: Localizations.importSavedLogins))
    }

    /// The action card is visible if the import logins setup progress is set up later.
    @MainActor
    func test_importLoginsActionCard_visible() async throws {
        processor.state.badgeState = .fixture(importLoginsSetupProgress: .setUpLater)
        let actionCard = try subject.inspect().find(actionCard: Localizations.importSavedLogins)

        let badge = try actionCard.find(BitwardenBadge.self)
        try XCTAssertEqual(badge.text().string(), "1")
    }

    /// Tapping the dismiss button in the import logins action card sends the
    /// `.dismissImportLoginsActionCard` effect.
    @MainActor
    func test_importLoginsActionCard_visible_tapDismiss() async throws {
        processor.state.badgeState = .fixture(importLoginsSetupProgress: .setUpLater)
        let actionCard = try subject.inspect().find(actionCard: Localizations.importSavedLogins)

        let button = try actionCard.find(asyncButton: Localizations.dismiss)
        try await button.tap()
        XCTAssertEqual(processor.effects, [.dismissImportLoginsActionCard])
    }

    /// Tapping the get started button in the import logins action card sends the
    /// `.showImportLogins` action.
    @MainActor
    func test_importLoginsActionCard_visible_tapGetStarted() async throws {
        processor.state.badgeState = .fixture(importLoginsSetupProgress: .setUpLater)
        let actionCard = try subject.inspect().find(actionCard: Localizations.importSavedLogins)

        let button = try actionCard.find(asyncButton: Localizations.getStarted)
        try await button.tap()
        XCTAssertEqual(processor.dispatchedActions, [.showImportLogins])
    }
}
