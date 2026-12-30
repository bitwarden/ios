import BitwardenKit
import BitwardenKitMocks
import BitwardenResources
import BitwardenSdk
import BitwardenSdkMocks
import Combine
import InlineSnapshotTesting
import TestHelpers
import XCTest

@testable import BitwardenShared
@testable import BitwardenSharedMocks

@MainActor
class VaultRepositoryTests: BitwardenTestCase { // swiftlint:disable:this type_body_length
    // MARK: Properties

    var cipherEncryptionMediator: MockCipherEncryptionMediator!
    var cipherService: MockCipherService!
    var client: MockHTTPClient!
    var clientAttachments: MockAttachmentsClientProtocol!
    var clientCiphers: MockCiphersClientProtocol!
    var clientService: MockClientService!
    var collectionHelper: MockCollectionHelper!
    var collectionService: MockCollectionService!
    var configService: MockConfigService!
    var environmentService: MockEnvironmentService!
    var errorReporter: MockErrorReporter!
    var fileAPIService: MockFileAPIService!
    var fido2UserInterfaceHelper: MockFido2UserInterfaceHelper!
    var folderService: MockFolderService!
    var nonPremiumAccount = Account.fixture(profile: .fixture(hasPremiumPersonally: false))
    var now: Date!
    var premiumAccount = Account.fixture(profile: .fixture(hasPremiumPersonally: true))
    var organizationService: MockOrganizationService!
    var policyService: MockPolicyService!
    var premiumStatusService: MockPremiumStatusService!
    var stateService: MockStateService!
    var subject: DefaultVaultRepository!
    var syncService: MockSyncService!
    var timeProvider: MockTimeProvider!
    var totpService: MockTOTPService!
    var vaultListDirectorStrategy: MockVaultListDirectorStrategy!
    var vaultListSearchDirectorStrategy: MockVaultListSearchDirectorStrategy!
    var vaultListDirectorStrategyFactory: MockVaultListDirectorStrategyFactory!
    var vaultTimeoutService: MockVaultTimeoutService!

    // MARK: Setup & Teardown

    override func setUp() { // swiftlint:disable:this function_body_length
        super.setUp()

        cipherEncryptionMediator = MockCipherEncryptionMediator()
        cipherEncryptionMediator.encryptAndUpdateCipherClosure = { cipherView in
            Cipher(cipherView: cipherView)
        }
        cipherEncryptionMediator.updateCipherKeyIfNeededClosure = { cipherView in
            cipherView
        }

        cipherService = MockCipherService()
        client = MockHTTPClient()
        clientService = MockClientService()
        collectionHelper = MockCollectionHelper()
        collectionService = MockCollectionService()
        configService = MockConfigService()
        environmentService = MockEnvironmentService.withDefaults()
        errorReporter = MockErrorReporter()
        fileAPIService = MockFileAPIService()
        fido2UserInterfaceHelper = MockFido2UserInterfaceHelper()
        folderService = MockFolderService()
        now = Date(year: 2024, month: 1, day: 18)
        organizationService = MockOrganizationService()
        policyService = MockPolicyService()
        premiumStatusService = MockPremiumStatusService.withDefaults()
        syncService = MockSyncService()
        timeProvider = MockTimeProvider(.mockTime(now))
        totpService = MockTOTPService.withDefaults()
        vaultListDirectorStrategyFactory = MockVaultListDirectorStrategyFactory()
        vaultTimeoutService = MockVaultTimeoutService()
        stateService = MockStateService()

        clientAttachments = clientService.mockVault.clientAttachments
        clientCiphers = clientService.mockVault.clientCiphers

        vaultListDirectorStrategy = MockVaultListDirectorStrategy()
        vaultListSearchDirectorStrategy = MockVaultListSearchDirectorStrategy()
        vaultListDirectorStrategyFactory.makeReturnValue = vaultListDirectorStrategy
        vaultListDirectorStrategyFactory.makeSearchStrategyReturnValue = vaultListSearchDirectorStrategy

        subject = DefaultVaultRepository(
            cipherEncryptionMediator: cipherEncryptionMediator,
            cipherService: cipherService,
            clientService: clientService,
            collectionHelper: collectionHelper,
            collectionService: collectionService,
            configService: configService,
            environmentService: environmentService,
            errorReporter: errorReporter,
            fileAPIService: fileAPIService,
            folderService: folderService,
            organizationService: organizationService,
            policyService: policyService,
            premiumStatusService: premiumStatusService,
            settingsService: MockSettingsService(),
            stateService: stateService,
            syncService: syncService,
            timeProvider: timeProvider,
            totpService: totpService,
            vaultListDirectorStrategyFactory: vaultListDirectorStrategyFactory,
            vaultTimeoutService: vaultTimeoutService,
        )
    }

    override func tearDown() async throws {
        try await super.tearDown()

        cipherEncryptionMediator = nil
        cipherService = nil
        client = nil
        clientAttachments = nil
        clientCiphers = nil
        clientService = nil
        collectionHelper = nil
        collectionService = nil
        configService = nil
        environmentService = nil
        errorReporter = nil
        fileAPIService = nil
        fido2UserInterfaceHelper = nil
        folderService = nil
        organizationService = nil
        policyService = nil
        now = nil
        premiumStatusService = nil
        stateService = nil
        subject = nil
        timeProvider = nil
        totpService = nil
        vaultListDirectorStrategy = nil
        vaultListDirectorStrategyFactory = nil
        vaultTimeoutService = nil
    }

    // MARK: Tests

    /// `addCipher()` makes the add cipher API request and updates the vault.
    func test_addCipher() async throws {
        let cipher = CipherView.fixture()
        let addedCipherView = CipherView.fixture(id: "1")
        clientCiphers.decryptClosure = { _ in addedCipherView }

        let result = try await subject.addCipher(cipher)

        XCTAssertEqual(clientCiphers.encryptReceivedCipherView, cipher)

        XCTAssertEqual(cipherService.addCipherWithServerCiphers.last, Cipher(cipherView: cipher))
        XCTAssertNil(cipherService.addCipherWithServerEncryptedByKeyId)
        XCTAssertEqual(cipherService.addCipherWithServerEncryptedFor, "1")
        XCTAssertEqual(result, addedCipherView)
    }

    /// `addCipher()` throws an error if encrypting the cipher fails.
    func test_addCipher_encryptError() async {
        clientCiphers.encryptThrowableError = BitwardenTestError.example

        await assertAsyncThrows(error: BitwardenTestError.example) {
            try await subject.addCipher(.fixture())
        }
    }

    /// `addCipher()` creates the cipher with the SDK when the SDK cipher operations feature flag
    /// is enabled.
    func test_addCipher_sdkCipherOperations() async throws {
        configService.featureFlagsBool[.sdkCipherOperations] = true
        let cipher = CipherView.fixture(id: nil, login: .fixture(username: "user"))
        let addedCipherView = CipherView.fixture(id: "1", login: .fixture(username: "user"))
        clientCiphers.createReturnValue = addedCipherView

        let result = try await subject.addCipher(cipher)

        XCTAssertEqual(result, addedCipherView)
        XCTAssertEqual(clientCiphers.createReceivedRequest, try CipherCreateRequest(cipherView: cipher))
        XCTAssertFalse(clientCiphers.encryptCalled)
        XCTAssertTrue(cipherService.addCipherWithServerCiphers.isEmpty)
    }

    /// `addCipher()` creates a cipher containing Fido2 credentials with the SDK when the SDK cipher
    /// operations feature flag is enabled.
    func test_addCipher_sdkCipherOperations_fido2Credentials() async throws {
        configService.featureFlagsBool[.sdkCipherOperations] = true
        let cipher = CipherView.fixture(
            id: nil,
            login: .fixture(fido2Credentials: [.fixture(credentialId: "credential-id")]),
        )
        clientCiphers.createReturnValue = .fixture(id: "1")

        try await subject.addCipher(cipher)

        XCTAssertEqual(clientCiphers.createReceivedRequest, try CipherCreateRequest(cipherView: cipher))
        XCTAssertTrue(cipherService.addCipherWithServerCiphers.isEmpty)
    }

    /// `addCipher()` throws a `ServerError` if the SDK fails to create the cipher due to a server
    /// error response.
    func test_addCipher_sdkCipherOperations_serverError() async throws {
        configService.featureFlagsBool[.sdkCipherOperations] = true
        let message = #"error in response: status code 400 Bad Request: {"message":"Error!","object":"error"}"#
        clientCiphers.createThrowableError = BitwardenSdk.BitwardenError.CreateCipher(.Api(message: message))

        let serverError = ServerError.error(errorResponse: .init(validationErrors: nil, message: "Error!"))
        await assertAsyncThrows(error: serverError) {
            try await subject.addCipher(.fixture(id: nil, login: .fixture()))
        }
    }

    /// `archiveCipher()` throws on id errors.
    func test_archiveCipher_idError_nil() async throws {
        stateService.accounts = [.fixtureAccountLogin()]
        stateService.activeAccount = .fixtureAccountLogin()
        await assertAsyncThrows(error: CipherAPIServiceError.updateMissingId) {
            try await subject.archiveCipher(.fixture(id: nil))
        }
    }

    /// `archiveCipher()` archives cipher for the back end and in local storage.
    func test_archiveCipher() async throws {
        client.result = .httpSuccess(testData: APITestData(data: Data()))
        stateService.accounts = [.fixtureAccountLogin()]
        stateService.activeAccount = .fixtureAccountLogin()
        let cipherView: CipherView = .fixture(id: "123")
        cipherService.archiveCipherResult = .success(())

        try await subject.archiveCipher(cipherView)

        XCTAssertNil(cipherView.archivedDate)
        XCTAssertNotNil(cipherService.archiveCipher?.archivedDate)
        XCTAssertEqual(cipherService.archiveCipherId, "123")
        XCTAssertNil(cipherEncryptionMediator.updateCipherKeyIfNeededReceivedCipherView?.archivedDate)
        XCTAssertNotNil(cipherEncryptionMediator.encryptAndUpdateCipherReceivedCipherView?.archivedDate)
    }

    /// `bulkShareCiphers()` ensures cipher keys, prepares ciphers and calls the cipher service.
    func test_bulkShareCiphers() async throws {
        stateService.activeAccount = .fixtureAccountLogin()

        let ciphers = [
            CipherView.fixture(id: "1"),
            CipherView.fixture(id: "2"),
        ]
        let encryptionContexts = [
            EncryptionContext(encryptedFor: "1", encryptedByKeyId: "key-1", cipher: .fixture(id: "1")),
            EncryptionContext(encryptedFor: "1", encryptedByKeyId: "key-1", cipher: .fixture(id: "2")),
        ]
        clientCiphers.prepareCiphersForBulkShareReturnValue = encryptionContexts

        try await subject.bulkShareCiphers(ciphers, newOrganizationId: "org-123", newCollectionIds: ["col-1", "col-2"])

        // Verify ciphers were encrypted (to ensure cipher key).
        XCTAssertEqual(cipherEncryptionMediator.encryptAndUpdateCipherCallsCount, 2)

        // Verify bulk share was called.
        XCTAssertEqual(cipherService.bulkShareCiphersEncryptionContexts.last, encryptionContexts)
        XCTAssertEqual(cipherService.bulkShareCiphersWithServerCollectionIds, ["col-1", "col-2"])
    }

    /// `bulkShareCiphers()` migrates attachments without an attachment key.
    func test_bulkShareCiphers_attachmentMigration() async throws { // swiftlint:disable:this function_body_length
        let account = Account.fixtureAccountLogin()
        stateService.activeAccount = account

        // The original cipher with an attachment without a key.
        let cipherViewOriginal = CipherView.fixture(
            attachments: [
                .fixture(fileName: "file.txt", id: "1", key: nil),
                .fixture(fileName: "existing-attachment-key.txt", id: "2", key: "abc"),
            ],
            id: "1",
        )

        // The cipher after saving the new attachment, encrypted with an attachment key.
        let cipherAfterAttachmentSave = Cipher.fixture(
            attachments: [
                .fixture(id: "1", fileName: "file.txt", key: nil),
                .fixture(id: "2", fileName: "existing-attachment-key.txt", key: "abc"),
                .fixture(id: "3", fileName: "file.txt", key: "def"),
            ],
            id: "1",
        )
        cipherService.saveAttachmentWithServerResult = .success(cipherAfterAttachmentSave)

        // The cipher after deleting the old attachment without an attachment key.
        let cipherAfterAttachmentDelete = Cipher.fixture(
            attachments: [
                .fixture(id: "2", fileName: "existing-attachment-key.txt", key: "abc"),
                .fixture(id: "3", fileName: "file.txt", key: "def"),
            ],
            id: "1",
        )
        cipherService.deleteAttachmentWithServerResult = .success(cipherAfterAttachmentDelete)
        cipherService.fetchCipherResult = .success(cipherAfterAttachmentSave)

        // Temporary download file (would normally be created by the network layer).
        let downloadUrl = FileManager.default.temporaryDirectory.appendingPathComponent("file.txt")
        try Data("📁".utf8).write(to: downloadUrl)
        cipherService.downloadAttachmentResult = .success(downloadUrl)

        // Decrypted download file (would normally be created by the SDK when decrypting the attachment).
        clientService.mockVault.clientAttachments.decryptFileClosure = { _, _, _, decryptedFilePath in
            try Data("🗂️".utf8).write(to: URL(fileURLWithPath: decryptedFilePath))
        }

        clientService.mockVault.clientAttachments.encryptBufferReturnValue = AttachmentEncryptResult(
            attachment: .fixture(),
            contents: Data(),
        )

        let encryptionContexts = [
            EncryptionContext(encryptedFor: "1", encryptedByKeyId: "key-1", cipher: cipherAfterAttachmentDelete),
        ]
        clientCiphers.prepareCiphersForBulkShareReturnValue = encryptionContexts

        try await subject.bulkShareCiphers(
            [cipherViewOriginal],
            newOrganizationId: "org-123",
            newCollectionIds: ["col-1"],
        )

        // Attachment migration: download attachment, save updated and delete old.
        XCTAssertEqual(cipherService.downloadAttachmentId, "1")
        XCTAssertEqual(cipherService.saveAttachmentWithServerCipher, Cipher(cipherView: cipherViewOriginal))
        XCTAssertEqual(cipherService.deleteAttachmentWithServerAttachmentId, "1")
        XCTAssertThrowsError(try Data(contentsOf: downloadUrl))
        let decryptedFilePath = try XCTUnwrap(
            clientService.mockVault.clientAttachments.decryptFileReceivedArguments?.decryptedFilePath,
        )
        let decryptedDirectoryUrl = URL(fileURLWithPath: decryptedFilePath).deletingLastPathComponent()
        XCTAssertFalse(FileManager.default.fileExists(atPath: decryptedDirectoryUrl.path))

        // Verify bulk share was called.
        XCTAssertEqual(cipherService.bulkShareCiphersEncryptionContexts.last, encryptionContexts)
        XCTAssertEqual(cipherService.bulkShareCiphersWithServerCollectionIds, ["col-1"])
    }

    /// `bulkShareCiphers()` does not call the cipher service when encryption contexts are empty.
    func test_bulkShareCiphers_emptyContexts() async throws {
        stateService.activeAccount = .fixtureAccountLogin()

        let ciphers = [CipherView.fixture(id: "1")]
        clientCiphers.prepareCiphersForBulkShareReturnValue = []

        try await subject.bulkShareCiphers(ciphers, newOrganizationId: "org-123", newCollectionIds: ["col-1"])

        XCTAssertTrue(cipherService.bulkShareCiphersEncryptionContexts.isEmpty)
    }

    /// `bulkShareCiphers()` ensures cipher keys and shares the ciphers with the SDK when the SDK
    /// cipher operations feature flag is enabled.
    func test_bulkShareCiphers_sdkCipherOperations() async throws {
        configService.featureFlagsBool[.sdkCipherOperations] = true
        let ciphers = [CipherView.fixture(id: "1"), CipherView.fixture(id: "2")]
        clientCiphers.shareCiphersBulkReturnValue = ciphers

        try await subject.bulkShareCiphers(ciphers, newOrganizationId: "org-123", newCollectionIds: ["col-1"])

        XCTAssertEqual(cipherEncryptionMediator.encryptAndUpdateCipherCallsCount, 2)
        XCTAssertEqual(clientCiphers.shareCiphersBulkReceivedArguments?.cipherViews, ciphers)
        XCTAssertEqual(clientCiphers.shareCiphersBulkReceivedArguments?.organizationId, "org-123")
        XCTAssertEqual(clientCiphers.shareCiphersBulkReceivedArguments?.collectionIds, ["col-1"])
        XCTAssertFalse(clientCiphers.prepareCiphersForBulkShareCalled)
        XCTAssertTrue(cipherService.bulkShareCiphersEncryptionContexts.isEmpty)
    }

    /// `bulkShareCiphers()` migrates attachments without an attachment key before sharing the
    /// ciphers with the SDK when the SDK cipher operations feature flag is enabled.
    func test_bulkShareCiphers_sdkCipherOperations_attachmentMigration() async throws {
        configService.featureFlagsBool[.sdkCipherOperations] = true
        let account = Account.fixtureAccountLogin()
        stateService.activeAccount = account

        let cipherWithoutAttachmentKey = CipherView.fixture(
            attachments: [.fixture(fileName: "file.txt", id: "1", key: nil)],
            id: "1",
        )
        let cipherWithAttachmentKey = CipherView.fixture(
            attachments: [.fixture(fileName: "file.txt", id: "2", key: "abc")],
            id: "2",
        )
        let cipherAfterAttachmentDelete = Cipher.fixture(
            attachments: [.fixture(id: "3", fileName: "file.txt", key: "def")],
            id: "1",
        )
        clientAttachments.createAttachmentReturnValue = CreatedAttachment(
            attachmentId: "3",
            uploadUrl: "https://example.com/upload",
            fileUploadType: .direct,
            cipher: .fixture(id: "1"),
        )
        clientAttachments.deleteAttachmentReturnValue = cipherAfterAttachmentDelete
        cipherService.fetchCipherResult = .success(.fixture(id: "1"))

        let downloadUrl = FileManager.default.temporaryDirectory.appendingPathComponent("file.txt")
        try Data("📁".utf8).write(to: downloadUrl)
        cipherService.downloadAttachmentResult = .success(downloadUrl)
        clientAttachments.decryptFileClosure = { try Data("🗂️".utf8).write(to: URL(fileURLWithPath: $3)) }

        clientService.mockVault.clientAttachments.encryptBufferReturnValue = AttachmentEncryptResult(
            attachment: .fixture(size: "10", fileName: "encrypted-file.txt", key: "key"),
            contents: Data(),
        )
        clientCiphers.shareCiphersBulkReturnValue = []

        try await subject.bulkShareCiphers(
            [cipherWithoutAttachmentKey, cipherWithAttachmentKey],
            newOrganizationId: "org-123",
            newCollectionIds: ["col-1"],
        )

        XCTAssertEqual(cipherService.downloadAttachmentId, "1")
        XCTAssertEqual(fileAPIService.uploadCipherAttachmentReceivedArguments?.attachmentId, "3")
        XCTAssertEqual(clientAttachments.deleteAttachmentReceivedArguments?.attachmentId, "1")
        XCTAssertNil(cipherService.saveAttachmentWithServerCipher)
        let decryptedFilePath = try XCTUnwrap(clientAttachments.decryptFileReceivedArguments?.decryptedFilePath)
        let decryptedDirectoryUrl = URL(fileURLWithPath: decryptedFilePath).deletingLastPathComponent()
        XCTAssertFalse(FileManager.default.fileExists(atPath: decryptedDirectoryUrl.path))
        XCTAssertEqual(
            clientCiphers.shareCiphersBulkReceivedArguments?.cipherViews,
            [CipherView(cipher: cipherAfterAttachmentDelete), cipherWithAttachmentKey],
        )
        XCTAssertTrue(cipherService.bulkShareCiphersEncryptionContexts.isEmpty)
    }

    /// `bulkShareCiphers()` doesn't call the SDK if there are no ciphers to share when the SDK
    /// cipher operations feature flag is enabled.
    func test_bulkShareCiphers_sdkCipherOperations_empty() async throws {
        configService.featureFlagsBool[.sdkCipherOperations] = true

        try await subject.bulkShareCiphers([], newOrganizationId: "org-123", newCollectionIds: ["col-1"])

        XCTAssertFalse(clientCiphers.shareCiphersBulkCalled)
    }

    /// `bulkShareCiphers()` throws a `ServerError` if the SDK fails to share the ciphers due to a
    /// server error response.
    func test_bulkShareCiphers_sdkCipherOperations_serverError() async throws {
        configService.featureFlagsBool[.sdkCipherOperations] = true
        let message = #"error in response: status code 400 Bad Request: {"message":"Error!","object":"error"}"#
        clientCiphers.shareCiphersBulkThrowableError = BitwardenSdk.BitwardenError.Cipher(.Api(message: message))

        let serverError = ServerError.error(errorResponse: .init(validationErrors: nil, message: "Error!"))
        await assertAsyncThrows(error: serverError) {
            try await subject.bulkShareCiphers([.fixture(id: "1")], newOrganizationId: "1", newCollectionIds: [])
        }
    }

    /// `canAccessAttachments(for:)` returns `true` for an item owned by an organization, even if the
    /// active account doesn't have Premium.
    func test_canAccessAttachments_organizationItem() async {
        premiumStatusService.doesAccountHavePremiumReturnValue = false

        let canAccess = await subject.canAccessAttachments(for: .fixture(organizationId: "org-1"))

        XCTAssertTrue(canAccess)
    }

    /// `canAccessAttachments(for:)` returns whether the active account has Premium for an item that
    /// isn't owned by an organization.
    func test_canAccessAttachments_personalItem() async {
        let cipher = CipherView.fixture(organizationId: nil)

        premiumStatusService.doesAccountHavePremiumReturnValue = true
        var canAccess = await subject.canAccessAttachments(for: cipher)
        XCTAssertTrue(canAccess)

        premiumStatusService.doesAccountHavePremiumReturnValue = false
        canAccess = await subject.canAccessAttachments(for: cipher)
        XCTAssertFalse(canAccess)
    }

    /// `canShowVaultFilter()` returns true if only org and personal ownership policies are disabled.
    func test_canShowVaultFilter_onlyOrgAndPersonalOwnershipDisabled() async {
        policyService.policyAppliesToUserResult[.onlyOrg] = false
        policyService.policyAppliesToUserResult[.personalOwnership] = false

        let canShowVaultFilter = await subject.canShowVaultFilter()
        XCTAssertTrue(canShowVaultFilter)
    }

    /// `canShowVaultFilter()` returns false if the only org and personal ownership policies are enabled.
    func test_canShowVaultFilter_onlyOrgAndPersonalOwnershipEnabled() async {
        policyService.policyAppliesToUserResult[.onlyOrg] = true
        policyService.policyAppliesToUserResult[.personalOwnership] = true

        let canShowVaultFilter = await subject.canShowVaultFilter()
        XCTAssertFalse(canShowVaultFilter)
    }

    /// `canShowVaultFilter()` returns false if the only org is enabled but not personal ownership.
    func test_canShowVaultFilter_onlyOrgEnabled() async {
        policyService.policyAppliesToUserResult[.onlyOrg] = true
        policyService.policyAppliesToUserResult[.personalOwnership] = false

        let canShowVaultFilter = await subject.canShowVaultFilter()
        XCTAssertTrue(canShowVaultFilter)
    }

    /// `canShowVaultFilter()` returns false if the personal ownership is enabled but not only org.
    func test_canShowVaultFilter_personalOwnershipEnabled() async {
        policyService.policyAppliesToUserResult[.onlyOrg] = false
        policyService.policyAppliesToUserResult[.personalOwnership] = true

        let canShowVaultFilter = await subject.canShowVaultFilter()
        XCTAssertTrue(canShowVaultFilter)
    }

    /// `cipherPublisher()` returns a publisher for the list of a user's ciphers.
    func test_cipherPublisher() async throws {
        let ciphers: [Cipher] = [.fixture(name: "Bitwarden")]
        cipherService.ciphersSubject.value = ciphers

        var iterator = try await subject.cipherPublisher().makeAsyncIterator()
        let publishedCiphers = try await iterator.next()

        XCTAssertEqual(publishedCiphers, ciphers.map { CipherListView(cipher: $0) })
    }

    /// `ciphersAutofillPublisher(availableFido2CredentialsPublisher:mode:rpID:uri:)`
    /// returns a publisher for the list of a user's ciphers matching a URI in `.passwords` mode.
    func test_ciphersAutofillPublisher_mode_passwords() async throws {
        let expectedSections = [
            VaultListSection(
                id: "",
                items: [
                    VaultListItem(
                        cipherListView: .fixture(
                            id: "2",
                            login: .fixture(uris: [.fixture(uri: "https://example.com", match: .exact)]),
                            name: "Example",
                            creationDate: Date(year: 2024, month: 1, day: 1),
                            revisionDate: Date(year: 2024, month: 1, day: 1),
                        ),
                    )!,
                ],
                name: "",
            ),
        ]

        let publisher = Just(VaultListData(sections: expectedSections))
            .setFailureType(to: Error.self)
            .eraseToAnyPublisher()

        vaultListDirectorStrategy.buildReturnValue = AsyncThrowingPublisher(publisher)

        var iterator = try await subject.ciphersAutofillPublisher(
            availableFido2CredentialsPublisher: MockFido2UserInterfaceHelper()
                .availableCredentialsForAuthenticationPublisher(),
            mode: .passwords,
            rpID: nil,
            uri: "https://example.com",
        ).makeAsyncIterator()
        let publishedSections = try await iterator.next()?.sections

        try assertInlineSnapshot(of: XCTUnwrap(publishedSections).dump(), as: .lines) {
            """
            Section[]: 
              - Cipher: Example
            """
        }
    }

    /// `ciphersAutofillPublisher(availableFido2CredentialsPublisher:mode:rpID:uri:)`
    /// returns a publisher for the list of a user's ciphers in `.all` mode.
    @MainActor
    func test_ciphersAutofillPublisher_mode_all() async throws {
        let expectedSections = [
            VaultListSection(
                id: "1",
                items: [VaultListItem(cipherListView: .fixture())!],
                name: "TestingSection",
            ),
        ]
        let publisher = Just(VaultListData(sections: expectedSections))
            .setFailureType(to: Error.self)
            .eraseToAnyPublisher()

        vaultListDirectorStrategy.buildReturnValue = AsyncThrowingPublisher(publisher)

        var iterator = try await subject.ciphersAutofillPublisher(
            availableFido2CredentialsPublisher: MockFido2UserInterfaceHelper()
                .availableCredentialsForAuthenticationPublisher(),
            mode: .all,
            rpID: nil,
            uri: nil,
        ).makeAsyncIterator()

        let vaultListData = try await iterator.next()
        let sections = try XCTUnwrap(vaultListData?.sections)

        XCTAssertTrue(vaultListDirectorStrategyFactory.makeCalled)
        XCTAssertNotNil(vaultListDirectorStrategyFactory.makeReceivedFilter)
        XCTAssertTrue(vaultListDirectorStrategy.buildCalled)
        XCTAssertEqual(sections.count, 1)
        XCTAssertEqual(sections[safeIndex: 0]?.id, "1")
        XCTAssertEqual(sections[safeIndex: 0]?.name, "TestingSection")
        XCTAssertEqual(sections[safeIndex: 0]?.items.count, 1)
    }

    /// `ciphersAutofillPublisher(availableFido2CredentialsPublisher:mode:rpID:uri:)`
    /// returns a publisher for the list of a user's ciphers matching a URI in `.combinedMultipleSections` mode.
    func test_ciphersAutofillPublisher_mode_combinedMultipleSections() async throws {
        // swiftlint:disable:previous function_body_length
        let expectedSections = [
            VaultListSection(
                id: Localizations.passkeysForX("myApp.com"),
                items: [
                    VaultListItem(
                        cipherListView: .fixture(
                            id: "1",
                            login: .fixture(
                                fido2Credentials: [.fixture()],
                                uris: [.fixture(uri: "https://example.com", match: .exact)],
                            ),
                            name: "Example 1",
                            creationDate: Date(year: 2024, month: 1, day: 1),
                            revisionDate: Date(year: 2024, month: 1, day: 1),
                        ),
                        fido2CredentialAutofillView: .fixture(
                            credentialId: Data(repeating: 123, count: 16),
                            cipherId: "1",
                            rpId: "myApp.com",
                        ),
                    )!,
                    VaultListItem(
                        cipherListView: .fixture(
                            id: "3",
                            login: .fixture(
                                fido2Credentials: [.fixture()],
                                uris: [.fixture(uri: "https://example.com", match: .exact)],
                            ),
                            name: "Example 3",
                            creationDate: Date(year: 2024, month: 1, day: 1),
                            revisionDate: Date(year: 2024, month: 1, day: 1),
                        ),
                        fido2CredentialAutofillView: .fixture(
                            credentialId: Data(repeating: 123, count: 16),
                            cipherId: "3",
                            rpId: "myApp.com",
                        ),
                    )!,
                ],
                name: Localizations.passkeysForX("myApp.com"),
            ),
            VaultListSection(
                id: Localizations.passwordsForX("myApp.com"),
                items: [
                    VaultListItem(
                        cipherListView: .fixture(
                            id: "2",
                            login: .fixture(uris: [.fixture(uri: "https://example.com", match: .exact)]),
                            name: "Example 2",
                            creationDate: Date(year: 2024, month: 1, day: 1),
                            revisionDate: Date(year: 2024, month: 1, day: 1),
                        ),
                    )!,
                ],
                name: Localizations.passwordsForX("myApp.com"),
            ),
        ]

        let publisher = Just(VaultListData(sections: expectedSections))
            .setFailureType(to: Error.self)
            .eraseToAnyPublisher()

        vaultListDirectorStrategy.buildReturnValue = AsyncThrowingPublisher(publisher)

        var iterator = try await subject.ciphersAutofillPublisher(
            availableFido2CredentialsPublisher: fido2UserInterfaceHelper
                .availableCredentialsForAuthenticationPublisher(),
            mode: .combinedMultipleSections,
            rpID: "myApp.com",
            uri: "https://example.com",
        ).makeAsyncIterator()
        let publishedSections = try await iterator.next()?.sections

        try assertInlineSnapshot(of: XCTUnwrap(publishedSections).dump(), as: .lines) {
            """
            Section[Passkeys for myApp.com]: Passkeys for myApp.com
              - Cipher: Example 1
              - Cipher: Example 3
            Section[Passwords for myApp.com]: Passwords for myApp.com
              - Cipher: Example 2
            """
        }
    }

    /// `ciphersAutofillPublisher(availableFido2CredentialsPublisher:mode:rpID:uri:)`
    /// returns a publisher for the list of a user's ciphers matching a URI in `.combinedSingleSection` mode.
    func test_ciphersAutofillPublisher_mode_combinedSingle() async throws {
        // swiftlint:disable:previous function_body_length
        let expectedSections = [
            VaultListSection(
                id: Localizations.chooseALoginToSaveThisPasskeyTo,
                items: [
                    VaultListItem(
                        cipherListView: .fixture(
                            id: "2",
                            login: .fixture(uris: [.fixture(uri: "https://example.com", match: .exact)]),
                            name: "Example",
                            creationDate: Date(year: 2024, month: 1, day: 1),
                            revisionDate: Date(year: 2024, month: 1, day: 1),
                        ),
                    )!,
                    VaultListItem(
                        cipherListView: .fixture(
                            id: "3",
                            login: .fixture(
                                fido2Credentials: [.fixture()],
                                uris: [.fixture(uri: "https://example.com", match: .exact)],
                            ),
                            name: "Example 3",
                            creationDate: Date(year: 2024, month: 1, day: 1),
                            revisionDate: Date(year: 2024, month: 1, day: 1),
                        ),
                        fido2CredentialAutofillView: .fixture(
                            credentialId: Data(repeating: 123, count: 16),
                            cipherId: "3",
                            rpId: "myApp.com",
                        ),
                    )!,
                ],
                name: Localizations.chooseALoginToSaveThisPasskeyTo,
            ),
        ]

        let publisher = Just(VaultListData(sections: expectedSections))
            .setFailureType(to: Error.self)
            .eraseToAnyPublisher()

        vaultListDirectorStrategy.buildReturnValue = AsyncThrowingPublisher(publisher)

        var iterator = try await subject.ciphersAutofillPublisher(
            availableFido2CredentialsPublisher: fido2UserInterfaceHelper
                .availableCredentialsForAuthenticationPublisher(),
            mode: .combinedSingleSection,
            rpID: "myApp.com",
            uri: "https://example.com",
        ).makeAsyncIterator()
        let publishedSections = try await iterator.next()?.sections

        try assertInlineSnapshot(of: XCTUnwrap(publishedSections).dump(), as: .lines) {
            """
            Section[Choose a login to save this passkey to]: Choose a login to save this passkey to
              - Cipher: Example
              - Cipher: Example 3
            """
        }
    }

    /// `ciphersAutofillPublisher(availableFido2CredentialsPublisher:mode:rpID:uri:)`
    /// returns a publisher for the list of a user's ciphers matching a URI in `.totp` mode.
    func test_ciphersAutofillPublisher_mode_totp() async throws {
        let expectedSections = [
            VaultListSection(
                id: "",
                items: [
                    VaultListItem(
                        id: "1",
                        itemType: .totp(
                            name: "Example",
                            totpModel: VaultListTOTP(
                                id: "2",
                                cipherListView: .fixture(),
                                requiresMasterPassword: false,
                                totpCode: TOTPCodeModel(
                                    code: "123456",
                                    codeGenerationDate: .now,
                                    period: 30,
                                ),
                            ),
                        ),
                    ),
                ],
                name: "",
            ),
        ]
        let publisher = Just(VaultListData(sections: expectedSections))
            .setFailureType(to: Error.self)
            .eraseToAnyPublisher()

        vaultListDirectorStrategy.buildReturnValue = AsyncThrowingPublisher(publisher)

        var iterator = try await subject.ciphersAutofillPublisher(
            availableFido2CredentialsPublisher: MockFido2UserInterfaceHelper()
                .availableCredentialsForAuthenticationPublisher(),
            mode: .totp,
            rpID: nil,
            uri: "https://example.com",
        ).makeAsyncIterator()
        let publishedSections = try await iterator.next()?.sections

        try assertInlineSnapshot(of: XCTUnwrap(publishedSections).dump(), as: .lines) {
            """
            Section[]: 
              - TOTP: 2 Example 123 456
            """
        }
    }

    /// `ciphersAutofillPublisher(availableFido2CredentialsPublisher:mode:rpID:uri:)`
    /// doesn't return the item on `.totp` mode because of the vault list publisher buildthrows.
    func test_ciphersAutofillPublisher_mode_totpThrows() async throws {
        vaultListDirectorStrategy.buildThrowableError = BitwardenTestError.example

        await assertAsyncThrows(error: BitwardenTestError.example) {
            _ = try await subject.ciphersAutofillPublisher(
                availableFido2CredentialsPublisher: MockFido2UserInterfaceHelper()
                    .availableCredentialsForAuthenticationPublisher(),
                mode: .totp,
                rpID: nil,
                uri: "https://example.com",
            )
        }
    }

    /// `createAutofillListExcludedCredentialSection(from:)` creates a `VaultListSection`
    /// from the given excluded credential cipher.
    func test_createAutofillListExcludedCredentialSection() async throws {
        let cipher = CipherView.fixture()
        let expectedCredentialId = Data(repeating: 123, count: 16)
        cipherService.fetchCipherResult = .success(.fixture(id: "1"))
        setupDefaultDecryptFido2AutofillCredentialsMocker(expectedCredentialId: expectedCredentialId)

        let result = try await subject.createAutofillListExcludedCredentialSection(from: cipher)
        XCTAssertEqual(result.id, Localizations.aPasskeyAlreadyExistsForThisApplication)
        XCTAssertEqual(result.name, Localizations.aPasskeyAlreadyExistsForThisApplication)
        XCTAssertEqual(result.items.count, 1)
        XCTAssertEqual(result.items.first?.id, cipher.id)
        XCTAssertEqual(result.items.first?.fido2CredentialRpId, "myApp.com")
    }

    /// `createAutofillListExcludedCredentialSection(from:)` throws when decrypting Fido2 credentials.
    func test_createAutofillListExcludedCredentialSection_throws() async throws {
        let cipher = CipherView.fixture()
        cipherService.fetchCipherResult = .success(.fixture(id: "1"))
        clientService.mockPlatform.mockFido2.getFido2AutofillCredentialsThrowableError = BitwardenTestError.example

        await assertAsyncThrows(error: BitwardenTestError.example) {
            _ = try await subject.createAutofillListExcludedCredentialSection(from: cipher)
        }
    }

    /// `deleteCipher()` throws on id errors.
    func test_deleteCipher_idError_nil() async throws {
        cipherService.deleteCipherWithServerResult = .failure(CipherAPIServiceError.updateMissingId)
        await assertAsyncThrows(error: CipherAPIServiceError.updateMissingId) {
            try await subject.deleteCipher("")
        }
    }

    /// `deleteAttachment(withId:cipherId)` deletes attachment from backend and local storage.
    func test_deleteAttachment() async throws {
        cipherService.deleteAttachmentWithServerResult = .success(.fixture(id: "2"))

        let updatedCipher = try await subject.deleteAttachment(withId: "10", cipherId: "")

        XCTAssertEqual(cipherService.deleteAttachmentWithServerAttachmentId, "10")
        XCTAssertEqual(updatedCipher, CipherView(cipher: .fixture(id: "2")))
    }

    /// `deleteAttachment(withId:cipherId)` returns nil if the cipher couldn't be found for some reason.
    func test_deleteAttachment_nilResult() async throws {
        cipherService.deleteAttachmentWithServerResult = .success(nil)

        let updatedCipher = try await subject.deleteAttachment(withId: "10", cipherId: "")

        XCTAssertEqual(cipherService.deleteAttachmentWithServerAttachmentId, "10")
        XCTAssertNil(updatedCipher)
    }

    /// `deleteAttachment(withId:cipherId:)` deletes the attachment with the SDK and returns the
    /// updated cipher when the SDK cipher operations feature flag is enabled.
    func test_deleteAttachment_sdkCipherOperations() async throws {
        configService.featureFlagsBool[.sdkCipherOperations] = true
        clientAttachments.deleteAttachmentReturnValue = .fixture(id: "2")

        let updatedCipher = try await subject.deleteAttachment(withId: "10", cipherId: "2")

        XCTAssertEqual(clientAttachments.deleteAttachmentReceivedArguments?.cipherId, "2")
        XCTAssertEqual(clientAttachments.deleteAttachmentReceivedArguments?.attachmentId, "10")
        XCTAssertEqual(updatedCipher, CipherView(cipher: .fixture(id: "2")))
        XCTAssertNil(cipherService.deleteAttachmentWithServerAttachmentId)
    }

    /// `deleteAttachment(withId:cipherId:)` throws a `ServerError` if the SDK fails to delete the
    /// attachment due to a server error response.
    func test_deleteAttachment_sdkCipherOperations_serverError() async throws {
        configService.featureFlagsBool[.sdkCipherOperations] = true
        let message = #"error in response: status code 400 Bad Request: {"message":"Error!","object":"error"}"#
        clientAttachments.deleteAttachmentThrowableError = BitwardenSdk.BitwardenError.DeleteAttachment(
            .Api(message: message),
        )

        let serverError = ServerError.error(errorResponse: .init(validationErrors: nil, message: "Error!"))
        await assertAsyncThrows(error: serverError) {
            _ = try await subject.deleteAttachment(withId: "10", cipherId: "2")
        }
    }

    /// `deleteCipher()` deletes cipher from backend and local storage.
    func test_deleteCipher() async throws {
        cipherService.deleteCipherWithServerResult = .success(())
        try await subject.deleteCipher("123")
        XCTAssertEqual(cipherService.deleteCipherId, "123")
    }

    /// `deleteCipher()` deletes the cipher with the SDK when the SDK cipher operations feature flag
    /// is enabled.
    func test_deleteCipher_sdkCipherOperations() async throws {
        configService.featureFlagsBool[.sdkCipherOperations] = true

        try await subject.deleteCipher("123")

        XCTAssertEqual(clientCiphers.deleteReceivedCipherId, "123")
        XCTAssertNil(cipherService.deleteCipherId)
    }

    /// `deleteCipher()` throws a `ServerError` if the SDK fails to delete the cipher due to a server
    /// error response.
    func test_deleteCipher_sdkCipherOperations_serverError() async throws {
        configService.featureFlagsBool[.sdkCipherOperations] = true
        let message = #"error in response: status code 400 Bad Request: {"message":"Error!","object":"error"}"#
        clientCiphers.deleteThrowableError = BitwardenSdk.BitwardenError.DeleteCipher(.Api(message: message))

        let serverError = ServerError.error(errorResponse: .init(validationErrors: nil, message: "Error!"))
        await assertAsyncThrows(error: serverError) {
            try await subject.deleteCipher("123")
        }
    }

    /// `doesActiveAccountHavePremium()` returns whether the active account has access to Premium features.
    func test_doesActiveAccountHavePremium() async throws {
        premiumStatusService.doesAccountHavePremiumReturnValue = true
        var hasPremium = await subject.doesActiveAccountHavePremium()
        XCTAssertTrue(hasPremium)

        premiumStatusService.doesAccountHavePremiumReturnValue = false
        hasPremium = await subject.doesActiveAccountHavePremium()
        XCTAssertFalse(hasPremium)
    }

    /// `downloadAttachment(_:cipher:)` downloads the attachment data and saves the result, with the
    /// attachment's file name, in a new directory within the user's attachments directory.
    func test_downloadAttachment() async throws {
        // Set up the mock data.
        let account = Account.fixture()
        stateService.activeAccount = account
        let downloadUrl = FileManager.default.temporaryDirectory.appendingPathComponent("sillyGoose.txt")
        try Data("🪿".utf8).write(to: downloadUrl)
        cipherService.downloadAttachmentResult = .success(downloadUrl)

        let attachment = AttachmentView.fixture(fileName: "sillyGoose.txt")
        let cipherView = CipherView.fixture(
            attachments: [attachment],
            id: "2",
        )
        let cipher = Cipher.fixture(
            attachments: [Attachment(attachmentView: attachment)],
            id: "2",
            key: "new key",
        )
        cipherService.fetchCipherResult = .success(cipher)
        // Test.
        let result = try await subject.downloadAttachment(attachment, cipher: cipherView)

        // Confirm the results.
        let resultUrl = try XCTUnwrap(result)
        XCTAssertEqual(cipherService.downloadAttachmentId, attachment.id)
        XCTAssertEqual(cipherService.fetchCipherId, cipher.id)
        XCTAssertEqual(
            clientService.mockVault.clientAttachments.decryptFileReceivedArguments?.encryptedFilePath,
            downloadUrl.path,
        )
        XCTAssertEqual(
            clientService.mockVault.clientAttachments.decryptFileReceivedArguments?.decryptedFilePath,
            resultUrl.path,
        )
        let directoryUrl = resultUrl.deletingLastPathComponent()
        XCTAssertEqual(resultUrl.lastPathComponent, "sillyGoose.txt")
        XCTAssertNotNil(UUID(uuidString: directoryUrl.lastPathComponent))
        XCTAssertEqual(
            directoryUrl.deletingLastPathComponent().path,
            FileManager.default.attachmentsUrl(for: account.profile.userId).path,
        )
        XCTAssertTrue(FileManager.default.fileExists(atPath: directoryUrl.path))
        XCTAssertFalse(FileManager.default.fileExists(atPath: downloadUrl.path))
        try FileManager.default.removeAttachments(for: account.profile.userId)
    }

    /// `downloadAttachment(_:cipher:)` throws a cancellation and removes the attachments of the account if the
    /// account is logged out while the attachment is downloading.
    func test_downloadAttachment_activeAccountChanged_removesAttachments() async throws {
        let account = Account.fixture()
        stateService.activeAccount = account
        let downloadUrl = FileManager.default.temporaryDirectory.appendingPathComponent("silentGoose.txt")
        try Data("🪿".utf8).write(to: downloadUrl)
        cipherService.downloadAttachmentResult = .success(downloadUrl)

        // Simulate the account being logged out while the attachment is downloading, after the decrypted
        // file has been written to the attachments directory.
        let attachmentsUrl = FileManager.default.attachmentsUrl(for: account.profile.userId)
        let decryptedUrl = attachmentsUrl.appendingPathComponent("silentGoose.txt")
        let mockStateService = stateService
        cipherService.downloadAttachmentAction = {
            try? FileManager.default.createDirectory(at: attachmentsUrl, withIntermediateDirectories: true)
            try? Data("🗂️".utf8).write(to: decryptedUrl)
            mockStateService?.activeAccount = nil
        }

        let attachment = AttachmentView.fixture(fileName: "silentGoose.txt")
        let cipherView = CipherView.fixture(
            attachments: [attachment],
            id: "2",
        )
        let cipher = Cipher.fixture(
            attachments: [Attachment(attachmentView: attachment)],
            id: "2",
            key: "new key",
        )
        cipherService.fetchCipherResult = .success(cipher)

        do {
            _ = try await subject.downloadAttachment(attachment, cipher: cipherView)
            XCTFail("Expected downloading the attachment to throw")
        } catch {
            XCTAssertTrue(error is CancellationError)
        }

        XCTAssertFalse(FileManager.default.fileExists(atPath: attachmentsUrl.path))
        XCTAssertFalse(FileManager.default.fileExists(atPath: downloadUrl.path))
    }

    /// `downloadAttachment(_:cipher:)` throws the error and removes the encrypted download, and the
    /// directory created for the decrypted file along with anything partially written to it, if the
    /// attachment can't be decrypted.
    func test_downloadAttachment_decryptFails_removesDownloadedFiles() async throws {
        stateService.activeAccount = .fixture()
        let downloadUrl = FileManager.default.temporaryDirectory.appendingPathComponent("sadGoose.txt")
        try Data("🪿".utf8).write(to: downloadUrl)
        cipherService.downloadAttachmentResult = .success(downloadUrl)
        clientService.mockVault.clientAttachments.decryptFileClosure = { _, _, _, decryptedFilePath in
            try Data("🗂️".utf8).write(to: URL(fileURLWithPath: decryptedFilePath))
            throw BitwardenTestError.example
        }

        let attachment = AttachmentView.fixture(fileName: "sadGoose.txt")
        let cipherView = CipherView.fixture(attachments: [attachment], id: "2")
        let cipher = Cipher.fixture(
            attachments: [Attachment(attachmentView: attachment)],
            id: "2",
            key: "new key",
        )
        cipherService.fetchCipherResult = .success(cipher)

        await assertAsyncThrows(error: BitwardenTestError.example) {
            _ = try await subject.downloadAttachment(attachment, cipher: cipherView)
        }

        let decryptedFilePath = try XCTUnwrap(
            clientService.mockVault.clientAttachments.decryptFileReceivedArguments?.decryptedFilePath,
        )
        let decryptedDirectoryUrl = URL(fileURLWithPath: decryptedFilePath).deletingLastPathComponent()
        XCTAssertFalse(FileManager.default.fileExists(atPath: decryptedDirectoryUrl.path))
        XCTAssertFalse(FileManager.default.fileExists(atPath: downloadUrl.path))
    }

    /// `downloadAttachment(_:cipher:)` only uses the last path component of the attachment's file name, so
    /// that the file is saved within the user's attachments directory.
    func test_downloadAttachment_fileNameWithPathComponents_savesWithinAttachmentsDirectory() async throws {
        let account = Account.fixture()
        stateService.activeAccount = account
        let downloadUrl = FileManager.default.temporaryDirectory.appendingPathComponent("sillyGoose.txt")
        try Data("🪿".utf8).write(to: downloadUrl)
        cipherService.downloadAttachmentResult = .success(downloadUrl)

        let attachment = AttachmentView.fixture(fileName: "../../sillyGoose.txt")
        let cipherView = CipherView.fixture(attachments: [attachment], id: "2")
        let cipher = Cipher.fixture(
            attachments: [Attachment(attachmentView: attachment)],
            id: "2",
            key: "new key",
        )
        cipherService.fetchCipherResult = .success(cipher)

        let result = try await subject.downloadAttachment(attachment, cipher: cipherView)

        let resultUrl = try XCTUnwrap(result)
        let attachmentsUrl = FileManager.default.attachmentsUrl(for: account.profile.userId)
        XCTAssertEqual(resultUrl.lastPathComponent, "sillyGoose.txt")
        XCTAssertEqual(resultUrl.deletingLastPathComponent().deletingLastPathComponent().path, attachmentsUrl.path)
        XCTAssertEqual(
            clientService.mockVault.clientAttachments.decryptFileReceivedArguments?.decryptedFilePath,
            resultUrl.path,
        )
        try FileManager.default.removeAttachments(for: account.profile.userId)
    }

    /// `downloadAttachment(_:cipher:)` throws an error, without downloading anything, if the attachment's
    /// file name can't be used as a file name.
    func test_downloadAttachment_invalidFileName() async throws {
        stateService.activeAccount = .fixture()
        let attachment = AttachmentView.fixture(fileName: "../")
        let cipherView = CipherView.fixture(attachments: [attachment], id: "2")

        await assertAsyncThrows(error: BitwardenError.dataError("Invalid attachment file name")) {
            _ = try await subject.downloadAttachment(attachment, cipher: cipherView)
        }

        XCTAssertNil(cipherService.downloadAttachmentId)
    }

    /// `downloadAttachment(_:cipher:)` throws an error for nil id's.
    func test_downloadAttachment_nilId() async throws {
        await assertAsyncThrows(error: BitwardenError.dataError("Missing data")) {
            stateService.activeAccount = .fixture()
            _ = try await subject.downloadAttachment(.fixture(id: nil), cipher: .fixture(id: nil))
        }
    }

    /// `downloadAttachment(_:cipher:)` saves each download in its own directory, so that two attachments
    /// with the same file name don't replace each other.
    func test_downloadAttachment_sameFileName_savesInSeparateDirectories() async throws {
        let account = Account.fixture()
        stateService.activeAccount = account
        clientService.mockVault.clientAttachments.decryptFileClosure = { _, attachment, _, decryptedFilePath in
            try Data((attachment.id ?? "").utf8).write(to: URL(fileURLWithPath: decryptedFilePath))
        }

        let firstAttachment = AttachmentView.fixture(fileName: "photo.jpg", id: "1")
        let secondAttachment = AttachmentView.fixture(fileName: "photo.jpg", id: "2")
        let cipherView = CipherView.fixture(attachments: [firstAttachment, secondAttachment], id: "2")
        cipherService.fetchCipherResult = .success(Cipher.fixture(
            attachments: [Attachment(attachmentView: firstAttachment), Attachment(attachmentView: secondAttachment)],
            id: "2",
            key: "new key",
        ))

        var resultUrls = [URL]()
        for attachment in [firstAttachment, secondAttachment] {
            let downloadUrl = FileManager.default.temporaryDirectory.appendingPathComponent("photo.jpg")
            try Data("🪿".utf8).write(to: downloadUrl)
            cipherService.downloadAttachmentResult = .success(downloadUrl)
            let result = try await subject.downloadAttachment(attachment, cipher: cipherView)
            try resultUrls.append(XCTUnwrap(result))
        }

        XCTAssertNotEqual(resultUrls[0], resultUrls[1])
        XCTAssertEqual(try Data(contentsOf: resultUrls[0]), Data("1".utf8))
        XCTAssertEqual(try Data(contentsOf: resultUrls[1]), Data("2".utf8))
        try FileManager.default.removeAttachments(for: account.profile.userId)
    }

    /// `downloadAttachment(_:cipher:)` throws an error if the cipher can't be found in local data storage.
    func test_downloadAttachment_cipherNotFound() async throws {
        await assertAsyncThrows(error: BitwardenError.dataError("Unable to fetch cipher with ID 2")) {
            stateService.activeAccount = .fixture()
            let attachment = AttachmentView.fixture(fileName: "sillyGoose.txt")
            let cipherView = CipherView.fixture(
                attachments: [attachment],
                id: "2",
            )
            _ = try await subject.downloadAttachment(attachment, cipher: cipherView)
        }
    }

    /// `existingLogin(matchingUri:username:password:)` returns the login with the same URI,
    /// username and password.
    func test_existingLogin() async {
        let differentPassword = Cipher.fixture(
            id: "1",
            login: .fixture(password: "other", uris: [.fixture(uri: "https://example.com")], username: "user"),
        )
        let match = Cipher.fixture(
            id: "2",
            login: .fixture(password: "pass", uris: [.fixture(uri: "https://example.com")], username: "user"),
        )
        prepareExistingLoginCiphers([differentPassword, match])

        let result = await subject.existingLogin(
            matchingUri: "https://example.com",
            username: "user",
            password: "pass",
        )

        XCTAssertEqual(result, CipherView(cipher: match))
    }

    /// `existingLogin(matchingUri:username:password:)` matches a login without a username when the
    /// username is empty.
    func test_existingLogin_emptyUsername() async {
        let match = Cipher.fixture(
            id: "1",
            login: .fixture(password: "pass", uris: [.fixture(uri: "https://example.com")], username: nil),
        )
        prepareExistingLoginCiphers([match])

        let result = await subject.existingLogin(
            matchingUri: "https://example.com",
            username: "",
            password: "pass",
        )

        XCTAssertEqual(result, CipherView(cipher: match))
    }

    /// `existingLogin(matchingUri:username:password:)` ignores archived and deleted logins and
    /// non-login ciphers.
    func test_existingLogin_ignoresHiddenAndNonLogins() async {
        let archived = Cipher.fixture(
            archivedDate: Date(),
            id: "3",
            login: .fixture(password: "pass", uris: [.fixture(uri: "https://example.com")], username: "user"),
        )
        let deleted = Cipher.fixture(
            deletedDate: Date(),
            id: "1",
            login: .fixture(password: "pass", uris: [.fixture(uri: "https://example.com")], username: "user"),
        )
        let secureNote = Cipher.fixture(
            id: "2",
            login: .fixture(password: "pass", uris: [.fixture(uri: "https://example.com")], username: "user"),
            type: .secureNote,
        )
        prepareExistingLoginCiphers([archived, deleted, secureNote])

        let result = await subject.existingLogin(
            matchingUri: "https://example.com",
            username: "user",
            password: "pass",
        )

        XCTAssertNil(result)
        XCTAssertNil(cipherService.fetchCipherId)
    }

    /// `existingLogin(matchingUri:username:password:)` doesn't match a login by a URI that's never used
    /// for AutoFill, since no credential identity is registered for it.
    func test_existingLogin_ignoresNeverMatchUri() async {
        prepareExistingLoginCiphers([
            .fixture(
                id: "1",
                login: .fixture(
                    password: "pass",
                    uris: [
                        .fixture(uri: "https://example.com", match: .never),
                        .fixture(uri: ""),
                        .fixture(uri: "https://other.com"),
                    ],
                    username: "user",
                ),
            ),
        ])

        let result = await subject.existingLogin(
            matchingUri: "https://example.com",
            username: "user",
            password: "pass",
        )

        XCTAssertNil(result)
        XCTAssertNil(cipherService.fetchCipherId)
    }

    /// `existingLogin(matchingUri:username:password:)` matches a login by any of its AutoFill URIs,
    /// since a credential identity is registered for each of them.
    func test_existingLogin_matchesAnyAutofillUri() async {
        let match = Cipher.fixture(
            id: "1",
            login: .fixture(
                password: "pass",
                uris: [
                    .fixture(uri: "https://never.com", match: .never),
                    .fixture(uri: "https://other.com"),
                    .fixture(uri: "https://example.com"),
                ],
                username: "user",
            ),
        )
        prepareExistingLoginCiphers([match])

        let result = await subject.existingLogin(
            matchingUri: "https://example.com",
            username: "user",
            password: "pass",
        )

        XCTAssertEqual(result, CipherView(cipher: match))
    }

    /// `existingLogin(matchingUri:username:password:)` matches a login whose URI is matched by domain
    /// to a request for the same host with a different path, since the login's credential identity
    /// is registered for the host.
    func test_existingLogin_domainMatchDifferentPath() async {
        let match = Cipher.fixture(
            id: "1",
            login: .fixture(
                password: "pass",
                uris: [.fixture(uri: "https://www.example.com/login", match: .domain)],
                username: "user",
            ),
        )
        prepareExistingLoginCiphers([match])

        let result = await subject.existingLogin(
            matchingUri: "https://www.example.com",
            username: "user",
            password: "pass",
        )

        XCTAssertEqual(result, CipherView(cipher: match))
    }

    /// `existingLogin(matchingUri:username:password:)` doesn't match a login whose URI is matched by
    /// domain to a request for a different host.
    func test_existingLogin_domainMatchDifferentHost() async {
        prepareExistingLoginCiphers([
            .fixture(
                id: "1",
                login: .fixture(
                    password: "pass",
                    uris: [.fixture(uri: "https://login.example.com", match: .domain)],
                    username: "user",
                ),
            ),
        ])

        let result = await subject.existingLogin(
            matchingUri: "https://www.example.com",
            username: "user",
            password: "pass",
        )

        XCTAssertNil(result)
    }

    /// `existingLogin(matchingUri:username:password:)` matches a login whose URI is matched by domain
    /// to a request for a subdomain, since the system matches the login's identity on subdomains, but
    /// not to a request for the parent domain.
    func test_existingLogin_domainMatchSubdomain() async {
        let match = Cipher.fixture(
            id: "1",
            login: .fixture(password: "pass", uris: [.fixture(uri: "saucelabs.com", match: .domain)], username: "user"),
        )
        prepareExistingLoginCiphers([match])

        var result = await subject.existingLogin(
            matchingUri: "https://www.saucelabs.com",
            username: "user",
            password: "pass",
        )
        XCTAssertEqual(result, CipherView(cipher: match))

        prepareExistingLoginCiphers([
            .fixture(
                id: "2",
                login: .fixture(
                    password: "pass",
                    uris: [.fixture(uri: "www.webtests.dev", match: .domain)],
                    username: "user",
                ),
            ),
        ])

        result = await subject.existingLogin(
            matchingUri: "https://webtests.dev",
            username: "user",
            password: "pass",
        )
        XCTAssertNil(result)
    }

    /// `existingLogin(matchingUri:username:password:)` skips desktop app URIs when the
    /// windows-desktop-autotype-ga feature flag is enabled, since no identity is registered for
    /// them, but still matches the login by its other URIs.
    func test_existingLogin_desktopAppURI_flagEnabled() async {
        configService.featureFlagsBool[.windowsDesktopAutotypeGA] = true
        let match = Cipher.fixture(
            id: "1",
            login: .fixture(
                password: "pass",
                uris: [
                    .fixture(uri: "desktopapp://autotype?version=1.0.0&data=abc"),
                    .fixture(uri: "https://example.com"),
                ],
                username: "user",
            ),
        )
        prepareExistingLoginCiphers([match])

        var result = await subject.existingLogin(
            matchingUri: "desktopapp://autotype?version=1.0.0&data=abc",
            username: "user",
            password: "pass",
        )
        XCTAssertNil(result)

        result = await subject.existingLogin(
            matchingUri: "https://example.com",
            username: "user",
            password: "pass",
        )
        XCTAssertEqual(result, CipherView(cipher: match))
    }

    /// `existingLogin(matchingUri:username:password:)` matches a desktop app URI like any other URI
    /// when the windows-desktop-autotype-ga feature flag is disabled.
    func test_existingLogin_desktopAppURI_flagDisabled() async {
        configService.featureFlagsBool[.windowsDesktopAutotypeGA] = false
        let match = Cipher.fixture(
            id: "1",
            login: .fixture(
                password: "pass",
                uris: [.fixture(uri: "desktopapp://autotype?version=1.0.0&data=abc")],
                username: "user",
            ),
        )
        prepareExistingLoginCiphers([match])

        let result = await subject.existingLogin(
            matchingUri: "desktopapp://autotype?version=1.0.0&data=abc",
            username: "user",
            password: "pass",
        )

        XCTAssertEqual(result, CipherView(cipher: match))
    }

    /// `existingLogin(matchingUri:username:password:)` doesn't match a login whose URI is matched
    /// exactly to a request with a different path.
    func test_existingLogin_exactMatchDifferentPath() async {
        prepareExistingLoginCiphers([
            .fixture(
                id: "1",
                login: .fixture(
                    password: "pass",
                    uris: [.fixture(uri: "https://www.example.com/login", match: .exact)],
                    username: "user",
                ),
            ),
        ])

        let result = await subject.existingLogin(
            matchingUri: "https://www.example.com",
            username: "user",
            password: "pass",
        )

        XCTAssertNil(result)
    }

    /// `existingLogin(matchingUri:username:password:)` matches a login whose URI was saved without a
    /// scheme or with a trailing slash, since it refers to the same site.
    func test_existingLogin_uriWithoutSchemeOrWithTrailingSlash() async {
        let withoutScheme = Cipher.fixture(
            id: "1",
            login: .fixture(password: "pass", uris: [.fixture(uri: "www.example.com")], username: "user"),
        )
        prepareExistingLoginCiphers([withoutScheme])

        var result = await subject.existingLogin(
            matchingUri: "https://www.example.com",
            username: "user",
            password: "pass",
        )
        XCTAssertEqual(result, CipherView(cipher: withoutScheme))

        let withTrailingSlash = Cipher.fixture(
            id: "2",
            login: .fixture(password: "pass", uris: [.fixture(uri: "https://www.example.com/")], username: "user"),
        )
        prepareExistingLoginCiphers([withTrailingSlash])

        result = await subject.existingLogin(
            matchingUri: "https://www.example.com",
            username: "user",
            password: "pass",
        )
        XCTAssertEqual(result, CipherView(cipher: withTrailingSlash))
    }

    /// `existingLogin(matchingUri:username:password:)` matches a login saved with an `http://` scheme
    /// and the default match type to an `https://` request, since the login's credential identity is
    /// registered for the host regardless of the scheme.
    func test_existingLogin_differentSchemeDefaultMatch() async {
        let match = Cipher.fixture(
            id: "1",
            login: .fixture(password: "pass", uris: [.fixture(uri: "http://www.example.com")], username: "user"),
        )
        prepareExistingLoginCiphers([match])

        let result = await subject.existingLogin(
            matchingUri: "https://www.example.com",
            username: "user",
            password: "pass",
        )

        XCTAssertEqual(result, CipherView(cipher: match))
    }

    /// `existingLogin(matchingUri:username:password:)` doesn't match a login saved with an explicit
    /// `http://` scheme and exact matching to an `https://` request, since the scheme is part of the URI.
    func test_existingLogin_differentSchemeExactMatch() async {
        prepareExistingLoginCiphers([
            .fixture(
                id: "1",
                login: .fixture(
                    password: "pass",
                    uris: [.fixture(uri: "http://www.example.com", match: .exact)],
                    username: "user",
                ),
            ),
        ])

        let result = await subject.existingLogin(
            matchingUri: "https://www.example.com",
            username: "user",
            password: "pass",
        )

        XCTAssertNil(result)
    }

    /// `existingLogin(matchingUri:username:password:)` returns `nil` without fully decrypting any
    /// cipher when no login has the same URI and username.
    func test_existingLogin_noCandidates() async {
        prepareExistingLoginCiphers([
            .fixture(
                id: "1",
                login: .fixture(password: "pass", uris: [.fixture(uri: "https://example.com")], username: "other"),
            ),
            .fixture(
                id: "2",
                login: .fixture(password: "pass", uris: [.fixture(uri: "https://other.com")], username: "user"),
            ),
        ])

        let result = await subject.existingLogin(
            matchingUri: "https://example.com",
            username: "user",
            password: "pass",
        )

        XCTAssertNil(result)
        XCTAssertNil(cipherService.fetchCipherId)
    }

    /// `existingLogin(matchingUri:username:password:)` returns `nil` when the vault has no ciphers.
    func test_existingLogin_noCiphers() async {
        cipherService.fetchAllCiphersResult = .success([])

        let result = await subject.existingLogin(
            matchingUri: "https://example.com",
            username: "user",
            password: "pass",
        )

        XCTAssertNil(result)
    }

    /// `existingLogin(matchingUri:username:password:)` doesn't match a login whose password is
    /// canonically equivalent but byte-distinct, since a site may treat them as different passwords.
    func test_existingLogin_canonicallyEquivalentPassword() async {
        prepareExistingLoginCiphers([
            .fixture(
                id: "1",
                login: .fixture(password: "\u{00E9}", uris: [.fixture(uri: "https://example.com")], username: "user"),
            ),
        ])

        let result = await subject.existingLogin(
            matchingUri: "https://example.com",
            username: "user",
            password: "e\u{0301}",
        )

        XCTAssertNil(result)
    }

    /// `existingLogin(matchingUri:username:password:)` doesn't match a login whose username is
    /// canonically equivalent but byte-distinct.
    func test_existingLogin_canonicallyEquivalentUsername() async {
        prepareExistingLoginCiphers([
            .fixture(
                id: "1",
                login: .fixture(password: "pass", uris: [.fixture(uri: "https://example.com")], username: "\u{00E9}"),
            ),
        ])

        let result = await subject.existingLogin(
            matchingUri: "https://example.com",
            username: "e\u{0301}",
            password: "pass",
        )

        XCTAssertNil(result)
        XCTAssertNil(cipherService.fetchCipherId)
    }

    /// `existingLogin(matchingUri:username:password:)` logs the error and returns `nil` when fetching
    /// the ciphers fails.
    func test_existingLogin_fetchError() async {
        cipherService.fetchAllCiphersResult = .failure(BitwardenTestError.example)

        let result = await subject.existingLogin(
            matchingUri: "https://example.com",
            username: "user",
            password: "pass",
        )

        XCTAssertNil(result)
        XCTAssertEqual(errorReporter.errors as? [BitwardenTestError], [.example])
    }

    /// `fetchCipher(withId:)` returns the cipher if it exists and `nil` otherwise.
    func test_fetchCipher() async throws {
        var cipher = try await subject.fetchCipher(withId: "1")

        XCTAssertEqual(cipherService.fetchCipherId, "1")
        XCTAssertNil(cipher)

        let testCipher = Cipher.fixture(id: "2")
        cipherService.fetchCipherResult = .success(testCipher)

        cipher = try await subject.fetchCipher(withId: "2")

        XCTAssertEqual(cipherService.fetchCipherId, "2")
        XCTAssertEqual(cipher, CipherView(cipher: testCipher))
    }

    /// `fetchCipherOwnershipOptions()` returns the ownership options containing organizations.
    func test_fetchCipherOwnershipOptions_organizations() async throws {
        stateService.activeAccount = .fixture()
        organizationService.fetchAllOrganizationsResult = .success([
            .fixture(id: "1", name: "Org1"),
            .fixture(id: "2", name: "Org2"),
            .fixture(enabled: false, id: "3", name: "Org Disabled"),
            .fixture(id: "4", name: "Org Invited", status: .invited),
            .fixture(id: "5", name: "Org Accepted", status: .accepted),
            .fixture(id: "6", name: "Org Staged", status: .staged),
        ])

        let ownershipOptions = try await subject.fetchCipherOwnershipOptions(includePersonal: true)

        XCTAssertEqual(
            ownershipOptions,
            [
                .personal(displayName: "user@bitwarden.com"),
                .organization(id: "1", name: "Org1"),
                .organization(id: "2", name: "Org2"),
            ],
        )
    }

    /// `fetchCipherOwnershipOptions()` returns the ownership options containing organizations
    /// without the personal vault.
    func test_fetchCipherOwnershipOptions_organizationsWithoutPersonal() async throws {
        stateService.activeAccount = .fixture()
        organizationService.fetchAllOrganizationsResult = .success([
            .fixture(id: "1", name: "Org1"),
            .fixture(id: "2", name: "Org2"),
            .fixture(enabled: false, id: "3", name: "Org Disabled"),
            .fixture(id: "4", name: "Org Invited", status: .invited),
            .fixture(id: "5", name: "Org Accepted", status: .accepted),
            .fixture(id: "6", name: "Org Staged", status: .staged),
        ])

        let ownershipOptions = try await subject.fetchCipherOwnershipOptions(includePersonal: false)

        XCTAssertEqual(
            ownershipOptions,
            [
                .organization(id: "1", name: "Org1"),
                .organization(id: "2", name: "Org2"),
            ],
        )
    }

    /// `fetchCipherOwnershipOptions()` returns the ownership options containing the user's personal account.
    func test_fetchCipherOwnershipOptions_personal() async throws {
        stateService.activeAccount = .fixture()

        let ownershipOptions = try await subject.fetchCipherOwnershipOptions(includePersonal: true)

        XCTAssertEqual(ownershipOptions, [.personal(displayName: "user@bitwarden.com")])
    }

    /// `fetchCipherOwnershipOptions()` shows the account email for the personal option when the
    /// `.vfo1Foundation` feature flag is disabled.
    func test_fetchCipherOwnershipOptions_personal_vfo1FoundationDisabled() async throws {
        stateService.activeAccount = .fixture()
        configService.featureFlagsBool[.vfo1Foundation] = false

        let ownershipOptions = try await subject.fetchCipherOwnershipOptions(includePersonal: true)

        XCTAssertEqual(ownershipOptions, [.personal(displayName: "user@bitwarden.com")])
    }

    /// `fetchCipherOwnershipOptions()` shows "My vault" for the personal option when the
    /// `.vfo1Foundation` feature flag is enabled.
    func test_fetchCipherOwnershipOptions_personal_vfo1FoundationEnabled() async throws {
        stateService.activeAccount = .fixture()
        configService.featureFlagsBool[.vfo1Foundation] = true

        let ownershipOptions = try await subject.fetchCipherOwnershipOptions(includePersonal: true)

        XCTAssertEqual(ownershipOptions, [.personal(displayName: Localizations.myVault)])
    }

    /// `fetchCollections(includeReadOnly:)` returns the collections for the user.
    func test_fetchCollections() async throws {
        collectionService.fetchAllCollectionsResult = .success([
            .fixture(id: "1", name: "Collection 3", type: .sharedCollection),
            .fixture(id: "2", name: "Collection 2", type: .defaultUserCollection),
            .fixture(id: "3", name: "Collection 1", type: .sharedCollection),
        ])
        collectionHelper.orderReturnValue = [
            .fixture(id: "2", name: "Collection 2", type: .defaultUserCollection),
            .fixture(id: "3", name: "Collection 1", type: .sharedCollection),
            .fixture(id: "1", name: "Collection 3", type: .sharedCollection),
        ]
        let collections = try await subject.fetchCollections(includeReadOnly: false)

        XCTAssertEqual(
            collections.map(\.name),
            [
                "Collection 2",
                "Collection 1",
                "Collection 3",
            ],
        )
        try XCTAssertFalse(XCTUnwrap(collectionService.fetchAllCollectionsIncludeReadOnly))
    }

    /// `fetchFolder(withId:)` fetches and decrypts the folder with the specified id.
    func test_fetchFolder() async throws {
        let folder = Folder.fixture(id: "1")
        folderService.fetchFolderResult = .success(folder)
        let result = try await subject.fetchFolder(withId: "1")
        XCTAssertEqual(result, FolderView(folder: folder))
    }

    /// `fetchFolder(withId:)` returns `nil` when can't be fetched.
    func test_fetchFolder_nil() async throws {
        folderService.fetchFolderResult = .success(nil)
        let result = try await subject.fetchFolder(withId: "1")
        XCTAssertNil(result)
    }

    /// `fetchFolder(withId:)` throws when attempting to fetch the folder.
    func test_fetchFolder_throwsFetching() async throws {
        folderService.fetchFolderResult = .failure(BitwardenTestError.example)
        await assertAsyncThrows(error: BitwardenTestError.example) {
            _ = try await subject.fetchFolder(withId: "1")
        }
    }

    /// `fetchFolder(withId:)` throws when attempting to decrypt the folder.
    func test_fetchFolder_throwsDecrypting() async throws {
        folderService.fetchFolderResult = .success(.fixture(id: "1"))
        clientService.mockVault.clientFolders.decryptThrowableError = BitwardenTestError.example
        await assertAsyncThrows(error: BitwardenTestError.example) {
            _ = try await subject.fetchFolder(withId: "1")
        }
    }

    /// `fetchFolders` returns the folders for the user.
    func test_fetchFolders() async throws {
        let folders: [Folder] = [
            .fixture(id: "1", name: "Other Folder", revisionDate: Date(year: 2023, month: 12, day: 1)),
            .fixture(id: "2", name: "Folder", revisionDate: Date(year: 2023, month: 12, day: 2)),
        ]
        folderService.fetchAllFoldersResult = .success(folders)

        let fetchedFolders = try await subject.fetchFolders()

        XCTAssertEqual(
            fetchedFolders,
            [
                .fixture(id: "2", name: "Folder", revisionDate: Date(year: 2023, month: 12, day: 2)),
                .fixture(id: "1", name: "Other Folder", revisionDate: Date(year: 2023, month: 12, day: 1)),
            ],
        )
        XCTAssertEqual(clientService.mockVault.clientFolders.decryptListReceivedFolders, folders)
    }

    /// `fetchOrganization(withId:)` fetches the organization by its id.
    func test_fetchOrganization() async throws {
        let expectedResult = Organization.fixture(id: "2", useEvents: true)
        organizationService.fetchAllOrganizationsResult = .success([
            .fixture(id: "1", useEvents: true),
            expectedResult,
            .fixture(id: "3", useEvents: true),
        ])

        let result = try await subject.fetchOrganization(withId: "2")
        XCTAssertEqual(result, expectedResult)
    }

    /// `fetchOrganization(withId:)` returns `nil` if the organization is not found.
    func test_fetchOrganization_nil() async throws {
        organizationService.fetchAllOrganizationsResult = .success([
            .fixture(id: "1", useEvents: true),
            .fixture(id: "2", useEvents: true),
            .fixture(id: "3", useEvents: true),
        ])

        let result = try await subject.fetchOrganization(withId: "42")
        XCTAssertNil(result)
    }

    /// `fetchOrganization(withId:)` throws when fetching all organizations.
    func test_fetchOrganization_throws() async throws {
        organizationService.fetchAllOrganizationsResult = .failure(BitwardenTestError.example)
        await assertAsyncThrows(error: BitwardenTestError.example) {
            _ = try await subject.fetchOrganization(withId: "throwing")
        }
    }

    /// `fetchSync(forceSync:)` only syncs when expected.
    func test_fetchSync() async throws {
        stateService.activeAccount = .fixture()

        // If it's not a forced sync, it should sync.
        try await subject.fetchSync(forceSync: false, isPeriodic: true)
        XCTAssertTrue(syncService.didFetchSync)
        XCTAssertTrue(try XCTUnwrap(syncService.fetchSyncIsPeriodic))

        // Same as before but to check `isPeriodic` is passed correctly.
        syncService.didFetchSync = false
        stateService.allowSyncOnRefresh["1"] = true
        try await subject.fetchSync(forceSync: false, isPeriodic: false)
        XCTAssertTrue(syncService.didFetchSync)
        XCTAssertFalse(try XCTUnwrap(syncService.fetchSyncIsPeriodic))

        // If it's a forced sync and the user has allowed sync on refresh,
        // it should sync.
        syncService.didFetchSync = false
        stateService.allowSyncOnRefresh["1"] = true
        try await subject.fetchSync(forceSync: true, isPeriodic: true)
        XCTAssertTrue(syncService.didFetchSync)
        XCTAssertTrue(syncService.fetchSyncIsPeriodic == true)

        // If it's a forced sync and the user has not allowed sync on refresh,
        // it should not sync.
        syncService.didFetchSync = false
        stateService.allowSyncOnRefresh["1"] = false
        try await subject.fetchSync(forceSync: true, isPeriodic: true)
        XCTAssertFalse(syncService.didFetchSync)
    }

    /// `getDisableAutoTotpCopy()` gets the user's disable auto-copy TOTP value.
    func test_getDisableAutoTotpCopy() async throws {
        stateService.activeAccount = .fixture()
        stateService.disableAutoTotpCopyByUserId["1"] = false

        var isDisabled = try await subject.getDisableAutoTotpCopy()
        XCTAssertFalse(isDisabled)

        stateService.disableAutoTotpCopyByUserId["1"] = true
        isDisabled = try await subject.getDisableAutoTotpCopy()
        XCTAssertTrue(isDisabled)
    }

    /// `getItemTypesUserCanCreate()` gets the user's available item types for item creation
    /// when policies are enabled.
    @MainActor
    func test_getItemTypesUserCanCreate() async throws {
        stateService.activeAccount = .fixture()
        policyService.policyAppliesToUserPolicies = [
            .fixture(
                enabled: true,
                id: "restrict_item_type",
                organizationId: "org1",
                type: .restrictItemTypes,
            ),
        ]

        let result = await subject.getItemTypesUserCanCreate()
        XCTAssertEqual(
            result,
            [.secureNote, .identity, .login],
        )
    }

    /// `getItemTypesUserCanCreate()` gets the user's available item types for item creation
    /// when no policies apply to the user.
    @MainActor
    func test_getItemTypesUserCanCreate_no_policies() async throws {
        stateService.activeAccount = .fixture()
        policyService.policyAppliesToUserPolicies = []

        let result = await subject.getItemTypesUserCanCreate()
        XCTAssertEqual(result, [.secureNote, .identity, .card, .login])
    }

    /// `getItemTypesUserCanCreate()` includes the gated `.bankAccount` and `.driversLicense` types
    /// when the `.newItemTypes` feature flag is enabled, returning item types in reverse of the order
    /// they should appear in the add item menu, since the menu content is rendered in reverse so it
    /// displays correctly when it opens upward from the floating action button.
    @MainActor
    func test_getItemTypesUserCanCreate_newItemTypesEnabled() async throws {
        stateService.activeAccount = .fixture()
        policyService.policyAppliesToUserPolicies = []
        configService.featureFlagsBool[.newItemTypes] = true

        let result = await subject.getItemTypesUserCanCreate()
        XCTAssertTrue(result.contains(.bankAccount))
        XCTAssertTrue(result.contains(.driversLicense))
        XCTAssertEqual(
            result,
            [.secureNote, .passport, .driversLicense, .identity, .bankAccount, .card, .login],
        )
    }

    /// `getItemTypesUserCanCreate()` excludes the gated `.bankAccount` and `.driversLicense` types
    /// when the `.newItemTypes` feature flag is disabled.
    @MainActor
    func test_getItemTypesUserCanCreate_newItemTypesDisabled() async throws {
        stateService.activeAccount = .fixture()
        policyService.policyAppliesToUserPolicies = []
        configService.featureFlagsBool[.newItemTypes] = false

        let result = await subject.getItemTypesUserCanCreate()
        XCTAssertFalse(result.contains(.bankAccount))
        XCTAssertFalse(result.contains(.driversLicense))
    }

    /// `getItemTypesUserCanCreate()` still excludes `.card` under the restrict-item-types policy even
    /// when the `.newItemTypes` feature flag is enabled.
    @MainActor
    func test_getItemTypesUserCanCreate_newItemTypesEnabled_restrictPolicy_excludesCard() async throws {
        stateService.activeAccount = .fixture()
        policyService.policyAppliesToUserPolicies = [
            .fixture(
                enabled: true,
                id: "restrict_item_type",
                organizationId: "org1",
                type: .restrictItemTypes,
            ),
        ]
        configService.featureFlagsBool[.newItemTypes] = true

        let result = await subject.getItemTypesUserCanCreate()
        XCTAssertFalse(result.contains(.card))
        XCTAssertTrue(result.contains(.bankAccount))
        XCTAssertTrue(result.contains(.driversLicense))
    }

    /// `getItemTypesUserCanCreate()` includes the gated `.passport` type when the `.newItemTypes`
    /// feature flag is enabled.
    @MainActor
    func test_getItemTypesUserCanCreate_newItemTypesEnabled_includesPassport() async throws {
        stateService.activeAccount = .fixture()
        policyService.policyAppliesToUserPolicies = []
        configService.featureFlagsBool[.newItemTypes] = true

        let result = await subject.getItemTypesUserCanCreate()
        XCTAssertTrue(result.contains(.passport))
    }

    /// `getItemTypesUserCanCreate()` excludes the gated `.passport` type when the `.newItemTypes`
    /// feature flag is disabled.
    @MainActor
    func test_getItemTypesUserCanCreate_newItemTypesDisabled_excludesPassport() async throws {
        stateService.activeAccount = .fixture()
        policyService.policyAppliesToUserPolicies = []
        configService.featureFlagsBool[.newItemTypes] = false

        let result = await subject.getItemTypesUserCanCreate()
        XCTAssertFalse(result.contains(.passport))
    }

    /// `getTOTPKeyIfAllowedToCopy(cipher:)` return the TOTP key when cipher has TOTP key,
    /// is enable to auto copy the TOTP and cipher organization uses TOTP.
    func test_getTOTPKeyIfAllowedToCopy_orgUsesTOTP() async throws {
        stateService.activeAccount = .fixture()
        stateService.disableAutoTotpCopyByUserId["1"] = false
        let totpKey = try await subject.getTOTPKeyIfAllowedToCopy(cipher: .fixture(
            login: .fixture(totp: "123"),
            organizationUseTotp: true,
        ))
        XCTAssertEqual(totpKey, "123")
    }

    /// `getTOTPKeyIfAllowedToCopy(cipher:)` return the TOTP key when cipher has TOTP key,
    /// is enable to auto copy the TOTP and cipher organization doesn't use TOTP but active account
    /// has premiium.
    func test_getTOTPKeyIfAllowedToCopy_accountHasPremium() async throws {
        stateService.activeAccount = .fixture()
        stateService.disableAutoTotpCopyByUserId["1"] = false
        premiumStatusService.doesAccountHavePremiumReturnValue = true
        let totpKey = try await subject.getTOTPKeyIfAllowedToCopy(cipher: .fixture(
            login: .fixture(totp: "123"),
            organizationUseTotp: false,
        ))
        XCTAssertEqual(totpKey, "123")
    }

    /// `getTOTPKeyIfAllowedToCopy(cipher:)` return the TOTP key when cipher has TOTP key,
    /// is enable to auto copy the TOTP and cipher organization use TOTP and active account
    /// has premiium.
    func test_getTOTPKeyIfAllowedToCopy_orgUsesTOTPAndAccountHasPremium() async throws {
        stateService.activeAccount = .fixture()
        stateService.disableAutoTotpCopyByUserId["1"] = false
        premiumStatusService.doesAccountHavePremiumReturnValue = true
        let totpKey = try await subject.getTOTPKeyIfAllowedToCopy(cipher: .fixture(
            login: .fixture(totp: "123"),
            organizationUseTotp: true,
        ))
        XCTAssertEqual(totpKey, "123")
    }

    /// `getTOTPKeyIfAllowedToCopy(cipher:)` return `nil` when cipher has an empty TOTP key.
    func test_getTOTPKeyIfAllowedToCopy_totpEmpty() async throws {
        stateService.activeAccount = .fixture()
        let totpKey = try await subject.getTOTPKeyIfAllowedToCopy(cipher: .fixture(
            login: .fixture(totp: ""),
            organizationUseTotp: true,
        ))
        XCTAssertNil(totpKey)
    }

    /// `getTOTPKeyIfAllowedToCopy(cipher:)` return `nil` when cipher doesn't have TOTP key.
    func test_getTOTPKeyIfAllowedToCopy_totpNil() async throws {
        stateService.activeAccount = .fixture()
        let totpKey = try await subject.getTOTPKeyIfAllowedToCopy(cipher: .fixture(
            login: .fixture(totp: nil),
            organizationUseTotp: true,
        ))
        XCTAssertNil(totpKey)
    }

    /// `getTOTPKeyIfAllowedToCopy(cipher:)` return `nil` when cipher has TOTP key
    /// but auto copy the TOTP is disabled.
    func test_getTOTPKeyIfAllowedToCopy_autoTOTPCopyDisabled() async throws {
        stateService.activeAccount = .fixture()
        stateService.disableAutoTotpCopyByUserId["1"] = true
        let totpKey = try await subject.getTOTPKeyIfAllowedToCopy(cipher: .fixture(
            login: .fixture(totp: "123"),
            organizationUseTotp: false,
        ))
        XCTAssertNil(totpKey)
    }

    /// `getTOTPKeyIfAllowedToCopy(cipher:)` return `nil` when cipher has TOTP key,
    /// and cipher organization doesn't use TOTP and active account doesn't have premiium.
    func test_getTOTPKeyIfAllowedToCopy_totpNotAuthorized_returnsNil() async throws {
        stateService.activeAccount = .fixture()
        totpService.isTotpAuthorizedReturnValue = false

        let totpKey = try await subject.getTOTPKeyIfAllowedToCopy(cipher: .fixture(
            login: .fixture(totp: "123"),
            organizationUseTotp: false,
        ))

        XCTAssertNil(totpKey)
    }

    /// `getTOTPKeyIfAllowedToCopy(cipher:)` throws when no active account.
    func test_getTOTPKeyIfAllowedToCopy_throws() async throws {
        stateService.activeAccount = nil
        await assertAsyncThrows(error: StateServiceError.noActiveAccount) {
            _ = try await subject.getTOTPKeyIfAllowedToCopy(cipher: .fixture(
                login: .fixture(totp: "123"),
                organizationUseTotp: false,
            ))
        }
    }

    /// `needsSync()` Calls the sync service to check it.
    func test_needsSync() async throws {
        stateService.activeAccount = .fixture()
        syncService.needsSyncResult = .success(true)
        let needsSync = try await subject.needsSync()
        XCTAssertTrue(needsSync)
        XCTAssertTrue(syncService.needsSyncOnlyCheckLocalData)
    }

    /// `needsSync()` throws when no active account.
    func test_needsSync_throwsNoActiveAccount() async throws {
        stateService.activeAccount = nil
        await assertAsyncThrows(error: StateServiceError.noActiveAccount) {
            _ = try await subject.needsSync()
        }
    }

    /// `needsSync()` throws when sync service throws.
    func test_needsSync_throwsSyncService() async throws {
        stateService.activeAccount = .fixture()
        syncService.needsSyncResult = .failure(BitwardenTestError.example)
        await assertAsyncThrows(error: BitwardenTestError.example) {
            _ = try await subject.needsSync()
        }
        XCTAssertTrue(syncService.needsSyncOnlyCheckLocalData)
    }

    /// `hasMinimumCipherCount(_:)` throws an error if one occurs.
    func test_hasMinimumCipherCount_error() async {
        cipherService.cipherCountResult = .failure(BitwardenTestError.example)
        await assertAsyncThrows(error: BitwardenTestError.example) {
            _ = try await subject.hasMinimumCipherCount(5)
        }
    }

    /// `hasMinimumCipherCount(_:)` returns `true` when vault has at least the specified count.
    func test_hasMinimumCipherCount_true() async throws {
        cipherService.cipherCountResult = .success(5)
        let hasMinimum = try await subject.hasMinimumCipherCount(5)
        XCTAssertTrue(hasMinimum)
    }

    /// `hasMinimumCipherCount(_:)` returns `true` when vault has more than the specified count.
    func test_hasMinimumCipherCount_moreThanMinimum() async throws {
        cipherService.cipherCountResult = .success(6)
        let hasMinimum = try await subject.hasMinimumCipherCount(5)
        XCTAssertTrue(hasMinimum)
    }

    /// `hasMinimumCipherCount(_:)` returns `false` when vault has fewer than the specified count.
    func test_hasMinimumCipherCount_false() async throws {
        cipherService.cipherCountResult = .success(4)
        let hasMinimum = try await subject.hasMinimumCipherCount(5)
        XCTAssertFalse(hasMinimum)
    }

    /// `isVaultEmpty()` throws an error if one occurs.
    func test_isVaultEmpty_error() async {
        cipherService.cipherCountResult = .failure(BitwardenTestError.example)
        await assertAsyncThrows(error: BitwardenTestError.example) {
            _ = try await subject.isVaultEmpty()
        }
    }

    /// `isVaultEmpty()` returns `false` if the user's vault is not empty.
    func test_isVaultEmpty_false() async throws {
        cipherService.cipherCountResult = .success(2)
        let isEmpty = try await subject.isVaultEmpty()
        XCTAssertFalse(isEmpty)
    }

    /// `isVaultEmpty()` returns `true` if the user's vault is empty.
    func test_isVaultEmpty_true() async throws {
        cipherService.cipherCountResult = .success(0)
        let isEmpty = try await subject.isVaultEmpty()
        XCTAssertTrue(isEmpty)
    }

    /// `migratePersonalVault(to:)` migrates all personal vault items to the organization's default collection,
    /// including items in the trash.
    func test_migratePersonalVault() async throws {
        // Set up personal ciphers (no organizationId), one org cipher, and one deleted personal cipher.
        let personalCipher1 = Cipher.fixture(id: "1", organizationId: nil)
        let personalCipher2 = Cipher.fixture(id: "2", organizationId: nil)
        let orgCipher = Cipher.fixture(id: "3", organizationId: "existing-org")
        let deletedPersonalCipher = Cipher.fixture(deletedDate: Date(), id: "4", organizationId: nil)
        cipherService.fetchAllCiphersResult = .success([
            personalCipher1,
            personalCipher2,
            orgCipher,
            deletedPersonalCipher,
        ])

        // Set up the default collection for the organization.
        collectionService.fetchAllCollectionsResult = .success([
            .fixture(id: "default-collection-id", organizationId: "target-org", type: .defaultUserCollection),
        ])
        collectionHelper.orderReturnValue = [
            .fixture(id: "default-collection-id", organizationId: "target-org", type: .defaultUserCollection),
        ]

        // Mock the prepareCiphersForBulkShare call.
        clientCiphers.prepareCiphersForBulkShareReturnValue = [
            EncryptionContext(encryptedFor: "user-1", cipher: .fixture(id: "1")),
            EncryptionContext(encryptedFor: "user-1", cipher: .fixture(id: "2")),
            EncryptionContext(encryptedFor: "user-1", cipher: .fixture(id: "4")),
        ]

        try await subject.migratePersonalVault(to: "target-org")

        // Verify that prepareCiphersForBulkShare was called with only personal ciphers (IDs 1, 2, 4).
        let cipherIds = clientCiphers.prepareCiphersForBulkShareReceivedArguments?.ciphers.compactMap(\.id)
        XCTAssertEqual(cipherIds?.sorted(), ["1", "2", "4"])
        XCTAssertEqual(clientCiphers.prepareCiphersForBulkShareReceivedArguments?.organizationId, "target-org")
        XCTAssertEqual(
            clientCiphers.prepareCiphersForBulkShareReceivedArguments?.collectionIds,
            ["default-collection-id"],
        )

        // Verify that bulkShareCiphers was called with the correct cipher IDs.
        let sharedCipherIds = cipherService.bulkShareCiphersEncryptionContexts.first?.compactMap(\.cipher.id)
        XCTAssertEqual(sharedCipherIds?.sorted(), ["1", "2", "4"])
        XCTAssertEqual(cipherService.bulkShareCiphersWithServerCollectionIds, ["default-collection-id"])
    }

    /// `migratePersonalVault(to:)` does nothing when there are no personal vault items.
    func test_migratePersonalVault_noPersonalItems() async throws {
        // Set up only organization ciphers.
        let orgCipher = Cipher.fixture(id: "1", organizationId: "target-org")
        cipherService.fetchAllCiphersResult = .success([orgCipher])
        // Set up the default collection for the organization.
        collectionService.fetchAllCollectionsResult = .success([
            .fixture(id: "default-collection-id", organizationId: "target-org", type: .defaultUserCollection),
        ])
        collectionHelper.orderReturnValue = [
            .fixture(id: "default-collection-id", organizationId: "target-org", type: .defaultUserCollection),
        ]

        try await subject.migratePersonalVault(to: "target-org")

        // Verify that no bulk share was attempted.
        XCTAssertTrue(cipherService.bulkShareCiphersEncryptionContexts.isEmpty)
    }

    /// `migratePersonalVault(to:)` throws an error when no default collection is found.
    func test_migratePersonalVault_noDefaultCollection() async throws {
        // Set up personal ciphers.
        let personalCipher = Cipher.fixture(id: "1", organizationId: nil)
        cipherService.fetchAllCiphersResult = .success([personalCipher])

        // Set up collections without a default collection for the target org.
        collectionService.fetchAllCollectionsResult = .success([
            .fixture(id: "shared-collection-id", organizationId: "target-org", type: .sharedCollection),
        ])
        collectionHelper.orderReturnValue = [
            .fixture(id: "shared-collection-id", organizationId: "target-org", type: .sharedCollection),
        ]

        await assertAsyncThrows {
            try await subject.migratePersonalVault(to: "target-org")
        }
    }

    /// `refreshTOTPCode(:)` rethrows errors.
    func test_refreshTOTPCode_error() async throws {
        clientService.mockVault.generateTOTPCodeResult = .failure(BitwardenTestError.example)
        let keyModel = TOTPKeyModel(authenticatorKey: .standardTotpKey)
        await assertAsyncThrows(error: BitwardenTestError.example) {
            _ = try await subject.refreshTOTPCode(for: keyModel)
        }
    }

    /// `refreshTOTPCode(:)` creates a LoginTOTP model on success.
    func test_refreshTOTPCode_success() async throws {
        let newCode = "999232"
        clientService.mockVault.generateTOTPCodeResult = .success(newCode)
        let keyModel = TOTPKeyModel(authenticatorKey: .standardTotpKey)
        let update = try await subject.refreshTOTPCode(for: keyModel)
        XCTAssertEqual(
            update,
            LoginTOTPState(
                authKeyModel: keyModel,
                codeModel: .init(
                    code: newCode,
                    codeGenerationDate: timeProvider.presentTime,
                    period: UInt32(keyModel.period),
                ),
            ),
        )
    }

    /// `refreshTOTPCodes(:)` should not update non-totp items
    func test_refreshTOTPCodes_invalid_noKey() async throws {
        let newCode = "999232"
        clientService.mockVault.generateTOTPCodeResult = .success(newCode)
        let totpModel = VaultListTOTP(
            id: "123",
            cipherListView: .fixture(),
            requiresMasterPassword: false,
            totpCode: .init(
                code: "123456",
                codeGenerationDate: Date(),
                period: 30,
            ),
        )
        let item: VaultListItem = .fixtureTOTP(totp: totpModel)
        let newItems = try await subject.refreshTOTPCodes(for: [item])
        let newItem = try XCTUnwrap(newItems.first)
        XCTAssertEqual(newItem, item)
    }

    /// `refreshTOTPCodes(:)` should not update non-totp items
    func test_refreshTOTPCodes_invalid_nonTOTP() async throws {
        let newCode = "999232"
        clientService.mockVault.generateTOTPCodeResult = .success(newCode)
        let item: VaultListItem = .fixture()
        let newItems = try await subject.refreshTOTPCodes(for: [item])
        let newItem = try XCTUnwrap(newItems.first)
        XCTAssertEqual(newItem, item)
    }

    /// `refreshTOTPCodes(:)` should update correctly
    func test_refreshTOTPCodes_valid() async throws {
        let newCode = "999232"
        clientService.mockVault.generateTOTPCodeResult = .success(newCode)
        let totpModel = VaultListTOTP(
            id: "123",
            cipherListView: .fixture(type: .login(.fixture(totp: .standardTotpKey))),
            requiresMasterPassword: false,
            totpCode: .init(
                code: "123456",
                codeGenerationDate: Date(),
                period: 30,
            ),
        )
        let item: VaultListItem = .fixtureTOTP(totp: totpModel)
        let newItems = try await subject.refreshTOTPCodes(for: [item])
        let newItem = try XCTUnwrap(newItems.first)
        switch newItem.itemType {
        case let .totp(_, model):
            XCTAssertEqual(model.id, totpModel.id)
            XCTAssertEqual(model.cipherListView, totpModel.cipherListView)
            XCTAssertNotEqual(model.totpCode.code, totpModel.totpCode.code)
            XCTAssertNotEqual(model.totpCode.codeGenerationDate, totpModel.totpCode.codeGenerationDate)
            XCTAssertEqual(model.totpCode.period, totpModel.totpCode.period)
            XCTAssertEqual(model.totpCode.code, newCode)
        default:
            XCTFail("Invalid return type")
        }
    }

    /// `shareCipher()` has the cipher service share the cipher and updates the vault.
    func test_shareCipher() async throws {
        stateService.activeAccount = .fixtureAccountLogin()

        let cipher = CipherView.fixture()
        clientCiphers.moveToOrganizationReturnValue = cipher
        try await subject.shareCipher(cipher, newOrganizationId: "5", newCollectionIds: ["6", "7"])

        let updatedCipher = cipher.update(collectionIds: ["6", "7"])

        XCTAssertEqual(cipherService.shareCipherWithServerCiphers, [Cipher(cipherView: updatedCipher)])
        XCTAssertEqual(clientCiphers.encryptReceivedCipherView, updatedCipher)
        XCTAssertEqual(clientCiphers.moveToOrganizationReceivedArguments?.cipher, cipher)
        XCTAssertEqual(clientCiphers.moveToOrganizationReceivedArguments?.organizationId, "5")

        XCTAssertEqual(cipherService.shareCipherWithServerCiphers.last, Cipher(cipherView: updatedCipher))
        XCTAssertNil(cipherService.shareCipherWithServerEncryptedByKeyId)
        XCTAssertEqual(cipherService.shareCipherWithServerEncryptedFor, "1")
    }

    /// `shareCipher()` migrates any attachments without an attachment key.
    func test_shareCipher_attachmentMigration() async throws { // swiftlint:disable:this function_body_length
        let account = Account.fixtureAccountLogin()
        stateService.activeAccount = account

        // The original cipher.
        let cipherViewOriginal = CipherView.fixture(
            attachments: [
                .fixture(fileName: "file.txt", id: "1", key: nil),
                .fixture(fileName: "existing-attachment-key.txt", id: "2", key: "abc"),
            ],
            id: "1",
        )

        // The cipher after saving the new attachment, encrypted with an attachment key.
        let cipherAfterAttachmentSave = Cipher.fixture(
            attachments: [
                .fixture(id: "1", fileName: "file.txt", key: nil),
                .fixture(id: "2", fileName: "existing-attachment-key.txt", key: "abc"),
                .fixture(id: "3", fileName: "file.txt", key: "def"),
            ],
            id: "1",
        )
        cipherService.saveAttachmentWithServerResult = .success(cipherAfterAttachmentSave)

        // The cipher after deleting the old attachment without an attachment key.
        let cipherAfterAttachmentDelete = Cipher.fixture(
            attachments: [
                .fixture(id: "2", fileName: "existing-attachment-key.txt", key: "abc"),
                .fixture(id: "3", fileName: "file.txt", key: "def"),
            ],
            id: "1",
        )
        cipherService.deleteAttachmentWithServerResult = .success(cipherAfterAttachmentDelete)
        cipherService.fetchCipherResult = .success(cipherAfterAttachmentSave)
        clientCiphers.moveToOrganizationReturnValue = CipherView(cipher: cipherAfterAttachmentDelete)

        // Temporary download file (would normally be created by the network layer).
        let downloadUrl = FileManager.default.temporaryDirectory.appendingPathComponent("file.txt")
        try Data("📁".utf8).write(to: downloadUrl)
        cipherService.downloadAttachmentResult = .success(downloadUrl)

        // Decrypted download file (would normally be created by the SDK when decrypting the attachment).
        clientService.mockVault.clientAttachments.decryptFileClosure = { _, _, _, decryptedFilePath in
            try Data("🗂️".utf8).write(to: URL(fileURLWithPath: decryptedFilePath))
        }

        clientService.mockVault.clientAttachments.encryptBufferReturnValue = AttachmentEncryptResult(
            attachment: .fixture(),
            contents: Data(),
        )

        try await subject.shareCipher(cipherViewOriginal, newOrganizationId: "5", newCollectionIds: ["6", "7"])

        let updatedCipherView = CipherView(cipher: cipherAfterAttachmentDelete).update(collectionIds: ["6", "7"])

        // Attachment migration: download attachment, save updated and delete old.
        XCTAssertEqual(cipherService.downloadAttachmentId, "1")
        XCTAssertEqual(cipherService.saveAttachmentWithServerCipher, Cipher(cipherView: cipherViewOriginal))
        XCTAssertEqual(cipherService.deleteAttachmentWithServerAttachmentId, "1")
        XCTAssertThrowsError(try Data(contentsOf: downloadUrl))
        let decryptedFilePath = try XCTUnwrap(
            clientService.mockVault.clientAttachments.decryptFileReceivedArguments?.decryptedFilePath,
        )
        let decryptedDirectoryUrl = URL(fileURLWithPath: decryptedFilePath).deletingLastPathComponent()
        XCTAssertFalse(FileManager.default.fileExists(atPath: decryptedDirectoryUrl.path))

        // Share cipher with updated attachments.
        XCTAssertEqual(cipherService.shareCipherWithServerCiphers, [Cipher(cipherView: updatedCipherView)])
        XCTAssertEqual(clientCiphers.encryptReceivedCipherView, updatedCipherView)
        XCTAssertEqual(
            clientCiphers.moveToOrganizationReceivedArguments?.cipher,
            CipherView(cipher: cipherAfterAttachmentDelete),
        )
        XCTAssertEqual(clientCiphers.moveToOrganizationReceivedArguments?.organizationId, "5")
    }

    /// `shareCipher()` removes the downloaded files if saving the migrated attachment fails.
    func test_shareCipher_attachmentMigration_saveFails_removesDownloadedFiles() async throws {
        stateService.activeAccount = .fixtureAccountLogin()
        let cipherView = CipherView.fixture(
            attachments: [.fixture(fileName: "file.txt", id: "1", key: nil)],
            id: "1",
        )
        cipherService.fetchCipherResult = .success(Cipher(cipherView: cipherView))
        cipherService.saveAttachmentWithServerResult = .failure(BitwardenTestError.example)

        let downloadUrl = FileManager.default.temporaryDirectory.appendingPathComponent("saveFails.txt")
        try Data("📁".utf8).write(to: downloadUrl)
        cipherService.downloadAttachmentResult = .success(downloadUrl)
        clientService.mockVault.clientAttachments.decryptFileClosure = { _, _, _, decryptedFilePath in
            try Data("🗂️".utf8).write(to: URL(fileURLWithPath: decryptedFilePath))
        }
        clientService.mockVault.clientAttachments.encryptBufferReturnValue = AttachmentEncryptResult(
            attachment: .fixture(),
            contents: Data(),
        )

        await assertAsyncThrows(error: BitwardenTestError.example) {
            try await subject.shareCipher(cipherView, newOrganizationId: "5", newCollectionIds: ["6", "7"])
        }

        let decryptedFilePath = try XCTUnwrap(
            clientService.mockVault.clientAttachments.decryptFileReceivedArguments?.decryptedFilePath,
        )
        let decryptedDirectoryUrl = URL(fileURLWithPath: decryptedFilePath).deletingLastPathComponent()
        XCTAssertFalse(FileManager.default.fileExists(atPath: decryptedDirectoryUrl.path))
        XCTAssertFalse(FileManager.default.fileExists(atPath: downloadUrl.path))
        XCTAssertNil(cipherService.deleteAttachmentWithServerAttachmentId)
    }

    /// `shareCipher()` ensures the cipher has a key and shares the cipher with the SDK when the SDK
    /// cipher operations feature flag is enabled.
    func test_shareCipher_sdkCipherOperations() async throws {
        configService.featureFlagsBool[.sdkCipherOperations] = true
        let cipher = CipherView.fixture(id: "1")
        clientCiphers.shareCipherReturnValue = cipher

        try await subject.shareCipher(cipher, newOrganizationId: "5", newCollectionIds: ["6", "7"])

        XCTAssertEqual(cipherEncryptionMediator.encryptAndUpdateCipherReceivedCipherView, cipher)
        let arguments = try XCTUnwrap(clientCiphers.shareCipherReceivedArguments)
        XCTAssertEqual(arguments.cipherView, cipher)
        XCTAssertEqual(arguments.organizationId, "5")
        XCTAssertEqual(arguments.collectionIds, ["6", "7"])
        XCTAssertNil(arguments.originalCipherView)
        XCTAssertFalse(clientCiphers.moveToOrganizationCalled)
        XCTAssertTrue(cipherService.shareCipherWithServerCiphers.isEmpty)
    }

    /// `shareCipher()` migrates any attachments without an attachment key before sharing the cipher
    /// with the SDK when the SDK cipher operations feature flag is enabled.
    func test_shareCipher_sdkCipherOperations_attachmentMigration() async throws {
        configService.featureFlagsBool[.sdkCipherOperations] = true
        let account = Account.fixtureAccountLogin()
        stateService.activeAccount = account

        let cipherViewOriginal = CipherView.fixture(
            attachments: [.fixture(fileName: "file.txt", id: "1", key: nil)],
            id: "1",
        )
        let cipherAfterAttachmentDelete = Cipher.fixture(
            attachments: [.fixture(id: "2", fileName: "file.txt", key: "def")],
            id: "1",
        )
        clientAttachments.createAttachmentReturnValue = CreatedAttachment(
            attachmentId: "3",
            uploadUrl: "https://example.com/upload",
            fileUploadType: .direct,
            cipher: .fixture(id: "1"),
        )
        clientAttachments.deleteAttachmentReturnValue = cipherAfterAttachmentDelete
        cipherService.fetchCipherResult = .success(.fixture(id: "1"))

        let downloadUrl = FileManager.default.temporaryDirectory.appendingPathComponent("file.txt")
        try Data("📁".utf8).write(to: downloadUrl)
        cipherService.downloadAttachmentResult = .success(downloadUrl)
        clientAttachments.decryptFileClosure = { try Data("🗂️".utf8).write(to: URL(fileURLWithPath: $3)) }

        clientService.mockVault.clientAttachments.encryptBufferReturnValue = AttachmentEncryptResult(
            attachment: .fixture(size: "10", fileName: "encrypted-file.txt", key: "key"),
            contents: Data(),
        )
        clientCiphers.shareCipherReturnValue = .fixture(id: "1")

        try await subject.shareCipher(cipherViewOriginal, newOrganizationId: "5", newCollectionIds: ["6"])

        XCTAssertEqual(cipherService.downloadAttachmentId, "1")
        XCTAssertEqual(fileAPIService.uploadCipherAttachmentReceivedArguments?.attachmentId, "3")
        XCTAssertEqual(clientAttachments.deleteAttachmentReceivedArguments?.attachmentId, "1")
        XCTAssertNil(cipherService.saveAttachmentWithServerCipher)
        let decryptedFilePath = try XCTUnwrap(clientAttachments.decryptFileReceivedArguments?.decryptedFilePath)
        let decryptedDirectoryUrl = URL(fileURLWithPath: decryptedFilePath).deletingLastPathComponent()
        XCTAssertFalse(FileManager.default.fileExists(atPath: decryptedDirectoryUrl.path))
        XCTAssertEqual(
            clientCiphers.shareCipherReceivedArguments?.cipherView,
            CipherView(cipher: cipherAfterAttachmentDelete),
        )
        XCTAssertTrue(cipherService.shareCipherWithServerCiphers.isEmpty)
    }

    /// `shareCipher()` throws a `ServerError` if the SDK fails to share the cipher due to a server
    /// error response.
    func test_shareCipher_sdkCipherOperations_serverError() async throws {
        configService.featureFlagsBool[.sdkCipherOperations] = true
        let message = #"error in response: status code 400 Bad Request: {"message":"Error!","object":"error"}"#
        clientCiphers.shareCipherThrowableError = BitwardenSdk.BitwardenError.Cipher(.Api(message: message))

        let serverError = ServerError.error(errorResponse: .init(validationErrors: nil, message: "Error!"))
        await assertAsyncThrows(error: serverError) {
            try await subject.shareCipher(.fixture(id: "1"), newOrganizationId: "5", newCollectionIds: [])
        }
    }

    /// `updateCipherCollections()` throws an error if one occurs.
    func test_updateCipherCollections_error() async throws {
        cipherService.updateCipherCollectionsWithServerResult = .failure(BitwardenTestError.example)

        await assertAsyncThrows(error: BitwardenTestError.example) {
            try await subject.updateCipherCollections(.fixture())
        }
    }

    /// `updateCipherCollections()` has the cipher service update the cipher's collections and updates the vault.
    func test_updateCipherCollections() async throws {
        stateService.activeAccount = .fixtureAccountLogin()

        let cipher = CipherView.fixture()
        try await subject.updateCipherCollections(cipher)

        XCTAssertEqual(cipherService.updateCipherCollectionsWithServerCiphers, [Cipher(cipherView: cipher)])
        XCTAssertEqual(cipherEncryptionMediator.encryptAndUpdateCipherReceivedCipherView, cipher)
    }

    /// `updateCipherCollections()` unarchives the cipher when it's updated and user doesn't have Premium.
    @MainActor
    func test_updateCipherCollections_unarchivesNonPremiumUser() async throws {
        stateService.activeAccount = nonPremiumAccount
        premiumStatusService.doesAccountHavePremiumReturnValue = false

        let archivedCipher = CipherView.fixture(archivedDate: .now, id: "123")
        try await subject.updateCipherCollections(archivedCipher)

        // Verify cipher was unarchived before updating collections
        let unarchivedCipher = archivedCipher.update(archivedDate: nil)
        XCTAssertEqual(cipherEncryptionMediator.encryptAndUpdateCipherReceivedCipherView, unarchivedCipher)
        XCTAssertEqual(
            cipherService.updateCipherCollectionsWithServerCiphers,
            [Cipher(cipherView: unarchivedCipher)],
        )
    }

    /// `updateCipherCollections()` does NOT unarchive the cipher when user has Premium.
    @MainActor
    func test_updateCipherCollections_doesNotUnarchivePremiumUser() async throws {
        stateService.activeAccount = premiumAccount
        premiumStatusService.doesAccountHavePremiumReturnValue = true

        let archivedCipher = CipherView.fixture(archivedDate: .now, id: "123")
        try await subject.updateCipherCollections(archivedCipher)

        // Verify cipher was NOT unarchived (kept archived)
        XCTAssertEqual(cipherEncryptionMediator.encryptAndUpdateCipherReceivedCipherView, archivedCipher)
        XCTAssertEqual(
            cipherService.updateCipherCollectionsWithServerCiphers,
            [Cipher(cipherView: archivedCipher)],
        )
    }

    /// `updateCipherCollections()` proceeds normally when cipher is not archived.
    @MainActor
    func test_updateCipherCollections_notArchivedCipher() async throws {
        stateService.activeAccount = nonPremiumAccount
        premiumStatusService.doesAccountHavePremiumReturnValue = false

        let cipher = CipherView.fixture(archivedDate: nil, id: "123")
        try await subject.updateCipherCollections(cipher)

        // Verify cipher was updated normally (no changes)
        XCTAssertEqual(cipherEncryptionMediator.encryptAndUpdateCipherReceivedCipherView, cipher)
        XCTAssertEqual(
            cipherService.updateCipherCollectionsWithServerCiphers,
            [Cipher(cipherView: cipher)],
        )
    }

    /// `updateCipherCollections()` updates the cipher's collections with the SDK when the SDK cipher
    /// operations feature flag is enabled.
    func test_updateCipherCollections_sdkCipherOperations() async throws {
        configService.featureFlagsBool[.sdkCipherOperations] = true
        stateService.activeAccount = .fixture()
        let cipher = CipherView.fixture(collectionIds: ["1", "2"], id: "123")
        clientCiphers.updateCollectionReturnValue = cipher

        try await subject.updateCipherCollections(cipher)

        XCTAssertEqual(clientCiphers.updateCollectionReceivedArguments?.cipherId, "123")
        XCTAssertEqual(clientCiphers.updateCollectionReceivedArguments?.collectionIds, ["1", "2"])
        XCTAssertEqual(clientService.mockVaultUserId, "1")
        XCTAssertFalse(cipherEncryptionMediator.encryptAndUpdateCipherCalled)
        XCTAssertTrue(cipherService.updateCipherCollectionsWithServerCiphers.isEmpty)
        XCTAssertNil(cipherService.deleteCipherWithLocalStorageId)
    }

    /// `updateCipherCollections()` removes the cipher from local storage for the user that updated
    /// it if the user no longer has access to it after updating its collections with the SDK.
    func test_updateCipherCollections_sdkCipherOperations_lostAccess() async throws {
        configService.featureFlagsBool[.sdkCipherOperations] = true
        stateService.activeAccount = .fixture()
        clientCiphers.updateCollectionThrowableError = BitwardenSdk.BitwardenError.EditCipher(
            .MissingField(message: "Missing field cipher"),
        )

        try await subject.updateCipherCollections(.fixture(collectionIds: ["1"], id: "123"))

        XCTAssertEqual(cipherService.deleteCipherWithLocalStorageId, "123")
        XCTAssertEqual(cipherService.deleteCipherWithLocalStorageUserId, "1")
        XCTAssertEqual(clientService.mockVaultUserId, "1")
    }

    /// `updateCipherCollections()` throws if the cipher doesn't have an ID when the SDK cipher
    /// operations feature flag is enabled.
    func test_updateCipherCollections_sdkCipherOperations_missingId() async throws {
        configService.featureFlagsBool[.sdkCipherOperations] = true

        await assertAsyncThrows(error: CipherAPIServiceError.updateMissingId) {
            try await subject.updateCipherCollections(.fixture(id: nil))
        }
        XCTAssertFalse(clientCiphers.updateCollectionCalled)
    }

    /// `updateCipherCollections()` throws a `ServerError` if the SDK fails to update the cipher's
    /// collections due to a server error response.
    func test_updateCipherCollections_sdkCipherOperations_serverError() async throws {
        configService.featureFlagsBool[.sdkCipherOperations] = true
        stateService.activeAccount = .fixture()
        let message = #"error in response: status code 400 Bad Request: {"message":"Error!","object":"error"}"#
        clientCiphers.updateCollectionThrowableError = BitwardenSdk.BitwardenError.EditCipher(
            .Api(message: message),
        )

        let serverError = ServerError.error(errorResponse: .init(validationErrors: nil, message: "Error!"))
        await assertAsyncThrows(error: serverError) {
            try await subject.updateCipherCollections(.fixture(id: "123"))
        }
        XCTAssertNil(cipherService.deleteCipherWithLocalStorageId)
    }

    /// `updateCipherCollections()` unarchives the cipher when the user doesn't have Premium and the
    /// SDK cipher operations feature flag is enabled.
    @MainActor
    func test_updateCipherCollections_sdkCipherOperations_unarchivesNonPremiumUser() async throws {
        configService.featureFlagsBool[.sdkCipherOperations] = true
        stateService.activeAccount = nonPremiumAccount
        premiumStatusService.doesAccountHavePremiumReturnValue = false
        let archivedCipher = CipherView.fixture(archivedDate: .now, collectionIds: ["1"], id: "123")
        clientCiphers.updateCollectionReturnValue = archivedCipher

        try await subject.updateCipherCollections(archivedCipher)

        XCTAssertEqual(clientCiphers.updateCollectionCallsCount, 1)
        XCTAssertEqual(clientCiphers.updateCollectionReceivedArguments?.collectionIds, ["1"])
    }

    /// `updateCipher()` throws on encryption errors.
    func test_updateCipher_encryptError() async throws {
        clientCiphers.encryptThrowableError = BitwardenTestError.example

        await assertAsyncThrows(error: BitwardenTestError.example) {
            try await subject.updateCipher(.fixture(id: "1"))
        }
    }

    /// `updateCipher()` makes the update cipher API request and updates the vault.
    func test_updateCipher() async throws {
        stateService.activeAccount = .fixtureAccountLogin()
        client.result = .httpSuccess(testData: .cipherResponse)

        let cipher = CipherView.fixture(id: "123")
        try await subject.updateCipher(cipher)

        XCTAssertEqual(clientCiphers.encryptReceivedCipherView, cipher)
        XCTAssertNil(cipherService.updateCipherWithServerEncryptedByKeyId)
        XCTAssertEqual(cipherService.updateCipherWithServerEncryptedFor, "1")
    }

    /// `updateCipher()` unarchives the cipher when it's updated and user doesn't have Premium.
    @MainActor
    func test_updateCipher_unarchivesNonPremiumUser() async throws {
        stateService.activeAccount = nonPremiumAccount
        premiumStatusService.doesAccountHavePremiumReturnValue = false
        client.result = .httpSuccess(testData: .cipherResponse)

        let archivedCipher = CipherView.fixture(archivedDate: .now, id: "123")
        try await subject.updateCipher(archivedCipher)

        // Verify cipher was unarchived before updating
        let unarchivedCipher = archivedCipher.update(archivedDate: nil)
        XCTAssertEqual(clientCiphers.encryptReceivedCipherView, unarchivedCipher)
        XCTAssertNil(cipherService.updateCipherWithServerEncryptedByKeyId)
        XCTAssertEqual(cipherService.updateCipherWithServerEncryptedFor, "1")
    }

    /// `updateCipher()` does NOT unarchive the cipher when user has Premium.
    @MainActor
    func test_updateCipher_doesNotUnarchivePremiumUser() async throws {
        stateService.activeAccount = premiumAccount
        premiumStatusService.doesAccountHavePremiumReturnValue = true
        client.result = .httpSuccess(testData: .cipherResponse)

        let archivedCipher = CipherView.fixture(archivedDate: .now, id: "123")
        try await subject.updateCipher(archivedCipher)

        // Verify cipher was NOT unarchived (kept archived)
        XCTAssertEqual(clientCiphers.encryptReceivedCipherView, archivedCipher)
        XCTAssertNil(cipherService.updateCipherWithServerEncryptedByKeyId)
        XCTAssertEqual(cipherService.updateCipherWithServerEncryptedFor, "1")
    }

    /// `updateCipher()` proceeds normally when cipher is not archived.
    @MainActor
    func test_updateCipher_notArchivedCipher() async throws {
        stateService.activeAccount = nonPremiumAccount
        premiumStatusService.doesAccountHavePremiumReturnValue = false
        client.result = .httpSuccess(testData: .cipherResponse)

        let cipher = CipherView.fixture(archivedDate: nil, id: "123")
        try await subject.updateCipher(cipher)

        // Verify cipher was updated normally (no changes)
        XCTAssertEqual(clientCiphers.encryptReceivedCipherView, cipher)
        XCTAssertNil(cipherService.updateCipherWithServerEncryptedByKeyId)
        XCTAssertEqual(cipherService.updateCipherWithServerEncryptedFor, "1")
    }

    /// `updateCipher()` edits the cipher with the SDK when the SDK cipher operations feature flag
    /// is enabled.
    func test_updateCipher_sdkCipherOperations() async throws {
        configService.featureFlagsBool[.sdkCipherOperations] = true
        let cipher = CipherView.fixture(id: "123", key: "key", login: .fixture(password: "new"))
        clientCiphers.editReturnValue = cipher

        try await subject.updateCipher(cipher)

        XCTAssertEqual(clientCiphers.editReceivedRequest, try CipherEditRequest(cipherView: cipher))
        XCTAssertFalse(clientCiphers.encryptCalled)
        XCTAssertTrue(cipherService.updateCipherWithServerCiphers.isEmpty)
    }

    /// `updateCipher()` only updates the folder and favorite status with the SDK when the user
    /// can't edit the cipher and the SDK cipher operations feature flag is enabled.
    func test_updateCipher_sdkCipherOperations_cannotEdit() async throws {
        configService.featureFlagsBool[.sdkCipherOperations] = true
        let cipher = CipherView.fixture(edit: false, favorite: true, folderId: "folder", id: "123")
        clientCiphers.editPartialReturnValue = cipher

        try await subject.updateCipher(cipher)

        XCTAssertEqual(
            clientCiphers.editPartialReceivedRequest,
            CipherPartialEditRequest(id: "123", folderId: "folder", favorite: true),
        )
        XCTAssertFalse(clientCiphers.editCalled)
        XCTAssertTrue(cipherService.updateCipherWithServerCiphers.isEmpty)
    }

    /// `updateCipher()` unarchives the cipher when the user doesn't have Premium and the SDK cipher
    /// operations feature flag is enabled.
    func test_updateCipher_sdkCipherOperations_unarchivesNonPremiumUser() async throws {
        configService.featureFlagsBool[.sdkCipherOperations] = true
        stateService.activeAccount = nonPremiumAccount
        premiumStatusService.doesAccountHavePremiumReturnValue = false
        let archivedCipher = CipherView.fixture(archivedDate: .now, id: "123", login: .fixture())
        clientCiphers.editReturnValue = archivedCipher

        try await subject.updateCipher(archivedCipher)

        XCTAssertNil(clientCiphers.editReceivedRequest?.archivedDate)
        XCTAssertEqual(
            clientCiphers.editReceivedRequest,
            try CipherEditRequest(cipherView: archivedCipher.update(archivedDate: nil)),
        )
    }

    /// `updateCipher()` throws a `ServerError` if the SDK fails to edit the cipher because it's out
    /// of date.
    func test_updateCipher_sdkCipherOperations_outOfDate() async throws {
        configService.featureFlagsBool[.sdkCipherOperations] = true
        let message = #"error in response: status code 400 Bad Request: {"message":"The cipher you are "#
            + #"updating is out of date.","object":"error"}"#
        clientCiphers.editThrowableError = BitwardenSdk.BitwardenError.EditCipher(.Api(message: message))

        await assertAsyncThrows(
            error: ServerError.error(errorResponse: .init(
                validationErrors: nil,
                message: "The cipher you are updating is out of date.",
            )),
        ) {
            try await subject.updateCipher(.fixture(id: "123", login: .fixture()))
        }
    }

    /// `cipherDetailsPublisher(id:)` returns a publisher for the details of a cipher in the vault.
    func test_cipherDetailsPublisher() async throws {
        cipherService.ciphersSubject.send([.fixture(id: "123", name: "Apple")])

        var iterator = try await subject.cipherDetailsPublisher(id: "123")
            .makeAsyncIterator()
        let cipherDetails = try await iterator.next()

        XCTAssertEqual(cipherDetails??.name, "Apple")
    }

    /// `organizationsPublisher()` returns a publisher for the user's organizations.
    func test_organizationsPublisher() async throws {
        organizationService.organizationsSubject.value = [
            .fixture(id: "ORG_1", name: "ORG_NAME"),
            .fixture(id: "ORG_2", name: "ORG_NAME"),
        ]

        var iterator = try await subject.organizationsPublisher().makeAsyncIterator()
        let organizations = try await iterator.next()

        XCTAssertEqual(
            organizations,
            [
                Organization.fixture(id: "ORG_1", name: "ORG_NAME"),
                Organization.fixture(id: "ORG_2", name: "ORG_NAME"),
            ],
        )
    }

    /// `repromptRequiredForCipher(id:)` returns `true` if reprompt is required for a cipher.
    func test_repromptRequiredForCipher() async throws {
        cipherService.fetchCipherResult = .success(.fixture(reprompt: .password))
        stateService.activeAccount = .fixture()
        let repromptRequired = try await subject.repromptRequiredForCipher(id: "1")
        XCTAssertTrue(repromptRequired)
    }

    /// `repromptRequiredForCipher(id:)` returns `false` if the cipher with the specified ID doesn't exist.
    func test_repromptRequiredForCipher_nilCipher() async throws {
        cipherService.fetchCipherResult = .success(nil)
        stateService.activeAccount = .fixture()

        let repromptRequired = try await subject.repromptRequiredForCipher(id: "1")
        XCTAssertFalse(repromptRequired)
    }

    /// `repromptRequiredForCipher(id:)` returns `false` if reprompt is required for a cipher but
    /// the user doesn't have a master password.
    func test_repromptRequiredForCipher_noMasterPassword() async throws {
        cipherService.fetchCipherResult = .success(.fixture(reprompt: .password))
        stateService.activeAccount = .fixture()
        stateService.userHasMasterPassword["1"] = false
        let repromptRequired = try await subject.repromptRequiredForCipher(id: "1")
        XCTAssertFalse(repromptRequired)
    }

    /// `repromptRequiredForCipher(id:)` returns `false` if reprompt isn't required for a cipher.
    func test_repromptRequiredForCipher_notRequired() async throws {
        cipherService.fetchCipherResult = .success(.fixture())
        stateService.activeAccount = .fixture()
        let repromptRequired = try await subject.repromptRequiredForCipher(id: "1")
        XCTAssertFalse(repromptRequired)
    }

    /// `restoreCipher()` throws on id errors.
    func test_restoreCipher_idError_nil() async throws {
        stateService.accounts = [.fixtureAccountLogin()]
        stateService.activeAccount = .fixtureAccountLogin()
        await assertAsyncThrows(error: CipherAPIServiceError.updateMissingId) {
            try await subject.restoreCipher(.fixture(id: nil))
        }
    }

    /// `restoreCipher()` restores cipher for the back end and in local storage.
    func test_restoreCipher() async throws {
        client.result = .httpSuccess(testData: APITestData(data: Data()))
        stateService.accounts = [.fixtureAccountLogin()]
        stateService.activeAccount = .fixtureAccountLogin()
        let cipherView: CipherView = .fixture(deletedDate: .now, id: "123")
        cipherService.restoreWithServerResult = .success(())

        try await subject.restoreCipher(cipherView)

        XCTAssertNotNil(cipherView.deletedDate)
        XCTAssertNil(cipherService.restoredCipher?.deletedDate)
        XCTAssertEqual(cipherService.restoredCipherId, "123")
        XCTAssertEqual(cipherEncryptionMediator.encryptAndUpdateCipherReceivedCipherView?.id, "123")
    }

    /// `restoreCipher()` restores the cipher with the SDK when the SDK cipher operations feature
    /// flag is enabled.
    func test_restoreCipher_sdkCipherOperations() async throws {
        configService.featureFlagsBool[.sdkCipherOperations] = true
        let cipherView = CipherView.fixture(deletedDate: .now, id: "123")
        clientCiphers.restoreReturnValue = cipherView.update(deletedDate: nil)

        try await subject.restoreCipher(cipherView)

        XCTAssertEqual(clientCiphers.restoreReceivedCipherId, "123")
        XCTAssertFalse(cipherEncryptionMediator.encryptAndUpdateCipherCalled)
        XCTAssertNil(cipherService.restoredCipherId)
    }

    /// `restoreCipher()` throws a `ServerError` if the SDK fails to restore the cipher due to a
    /// server error response.
    func test_restoreCipher_sdkCipherOperations_serverError() async throws {
        configService.featureFlagsBool[.sdkCipherOperations] = true
        let message = #"error in response: status code 400 Bad Request: {"message":"Error!","object":"error"}"#
        clientCiphers.restoreThrowableError = BitwardenSdk.BitwardenError.RestoreCipher(.Api(message: message))

        let serverError = ServerError.error(errorResponse: .init(validationErrors: nil, message: "Error!"))
        await assertAsyncThrows(error: serverError) {
            try await subject.restoreCipher(.fixture(deletedDate: .now, id: "123"))
        }
    }

    /// `saveAttachment(cipherView:fileData:fileName:)` saves the attachment to the cipher.
    func test_saveAttachment() async throws {
        cipherService.saveAttachmentWithServerResult = .success(.fixture(id: "42"))
        clientService.mockVault.clientAttachments.encryptBufferReturnValue = AttachmentEncryptResult(
            attachment: .fixture(),
            contents: Data("encrypted".utf8),
        )

        let cipherView = CipherView.fixture()
        let attachmentData = Data("unencrypted".utf8)
        let updatedCipher = try await subject.saveAttachment(
            cipherView: cipherView,
            fileData: attachmentData,
            fileName: "Pineapple on pizza",
        )

        // Ensure all the steps completed as expected.
        XCTAssertEqual(cipherEncryptionMediator.encryptAndUpdateCipherReceivedCipherView, cipherView)
        let encryptBufferReceivedArguments = clientService.mockVault.clientAttachments.encryptBufferReceivedArguments
        XCTAssertEqual(
            encryptBufferReceivedArguments?.attachment,
            .fixture(fileName: "Pineapple on pizza", id: nil, size: "\(attachmentData.count)"),
        )
        XCTAssertEqual(encryptBufferReceivedArguments?.buffer, attachmentData)
        XCTAssertEqual(cipherService.saveAttachmentWithServerCipher, Cipher(cipherView: cipherView))
        XCTAssertEqual(updatedCipher.id, "42")
    }

    /// `saveAttachment(cipherView:fileData:fileName:)` creates the attachment with the SDK, uploads
    /// the file, and returns the updated cipher when the SDK cipher operations feature flag is
    /// enabled.
    func test_saveAttachment_sdkCipherOperations() async throws {
        configService.featureFlagsBool[.sdkCipherOperations] = true
        let revisionDate = Date(year: 2024, month: 2, day: 3)
        let cipherView = CipherView.fixture(id: "1", revisionDate: revisionDate)
        let encryptedContents = Data("encrypted".utf8)
        clientAttachments.encryptBufferReturnValue = AttachmentEncryptResult(
            attachment: .fixture(size: "9", fileName: "encrypted-name", key: "attachment-key"),
            contents: encryptedContents,
        )
        clientAttachments.createAttachmentReturnValue = CreatedAttachment(
            attachmentId: "attachment-1",
            uploadUrl: "https://example.com/upload",
            fileUploadType: .azure,
            cipher: .fixture(id: "42"),
        )

        let updatedCipher = try await subject.saveAttachment(
            cipherView: cipherView,
            fileData: Data("unencrypted".utf8),
            fileName: "file.txt",
        )

        XCTAssertEqual(updatedCipher, CipherView(cipher: .fixture(id: "42")))
        XCTAssertEqual(cipherEncryptionMediator.encryptAndUpdateCipherReceivedCipherView, cipherView)
        XCTAssertEqual(clientAttachments.createAttachmentReceivedArguments?.cipherId, "1")
        XCTAssertEqual(
            clientAttachments.createAttachmentReceivedArguments?.request,
            CreateAttachmentRequest(
                key: "attachment-key",
                fileName: "encrypted-name",
                fileSize: 9,
                lastKnownRevisionDate: revisionDate,
            ),
        )
        let uploadArguments = try XCTUnwrap(fileAPIService.uploadCipherAttachmentReceivedArguments)
        XCTAssertEqual(uploadArguments.attachmentId, "attachment-1")
        XCTAssertEqual(uploadArguments.cipherId, "1")
        XCTAssertEqual(uploadArguments.data, encryptedContents)
        XCTAssertEqual(uploadArguments.fileName, "encrypted-name")
        XCTAssertEqual(uploadArguments.type, .azure)
        XCTAssertEqual(uploadArguments.url, URL(string: "https://example.com/upload"))
        XCTAssertFalse(clientAttachments.deleteAttachmentCalled)
        XCTAssertNil(cipherService.saveAttachmentWithServerCipher)
    }

    /// `saveAttachment(cipherView:fileData:fileName:)` uploads the file directly to the server when
    /// the SDK returns the direct upload type.
    func test_saveAttachment_sdkCipherOperations_directUpload() async throws {
        configService.featureFlagsBool[.sdkCipherOperations] = true
        clientAttachments.encryptBufferReturnValue = AttachmentEncryptResult(
            attachment: .fixture(size: "9", fileName: "encrypted-name", key: "attachment-key"),
            contents: Data(),
        )
        clientAttachments.createAttachmentReturnValue = CreatedAttachment(
            attachmentId: "attachment-1",
            uploadUrl: "https://example.com/attachment-1",
            fileUploadType: .direct,
            cipher: .fixture(id: "1"),
        )

        _ = try await subject.saveAttachment(cipherView: .fixture(id: "1"), fileData: Data(), fileName: "file.txt")

        XCTAssertEqual(fileAPIService.uploadCipherAttachmentReceivedArguments?.type, .direct)
    }

    /// `saveAttachment(cipherView:fileData:fileName:)` deletes the created attachment and rethrows
    /// the error if uploading the file fails.
    func test_saveAttachment_sdkCipherOperations_uploadError() async throws {
        configService.featureFlagsBool[.sdkCipherOperations] = true
        clientAttachments.encryptBufferReturnValue = AttachmentEncryptResult(
            attachment: .fixture(size: "9", fileName: "encrypted-name", key: "attachment-key"),
            contents: Data(),
        )
        clientAttachments.createAttachmentReturnValue = CreatedAttachment(
            attachmentId: "attachment-1",
            uploadUrl: "https://example.com/upload",
            fileUploadType: .azure,
            cipher: .fixture(id: "1"),
        )
        clientAttachments.deleteAttachmentReturnValue = .fixture(id: "1")
        fileAPIService.uploadCipherAttachmentThrowableError = BitwardenTestError.example

        await assertAsyncThrows(error: BitwardenTestError.example) {
            _ = try await subject.saveAttachment(cipherView: .fixture(id: "1"), fileData: Data(), fileName: "file.txt")
        }

        XCTAssertEqual(clientAttachments.deleteAttachmentReceivedArguments?.cipherId, "1")
        XCTAssertEqual(clientAttachments.deleteAttachmentReceivedArguments?.attachmentId, "attachment-1")
        XCTAssertTrue(errorReporter.errors.isEmpty)
    }

    /// `saveAttachment(cipherView:fileData:fileName:)` logs an error deleting the created attachment
    /// and rethrows the original error if uploading the file fails.
    func test_saveAttachment_sdkCipherOperations_uploadError_cleanupError() async throws {
        configService.featureFlagsBool[.sdkCipherOperations] = true
        clientAttachments.encryptBufferReturnValue = AttachmentEncryptResult(
            attachment: .fixture(size: "9", fileName: "encrypted-name", key: "attachment-key"),
            contents: Data(),
        )
        clientAttachments.createAttachmentReturnValue = CreatedAttachment(
            attachmentId: "attachment-1",
            uploadUrl: "https://example.com/upload",
            fileUploadType: .azure,
            cipher: .fixture(id: "1"),
        )
        let cleanupError = BitwardenSdk.BitwardenError.DeleteAttachment(.Api(message: "error"))
        clientAttachments.deleteAttachmentThrowableError = cleanupError
        fileAPIService.uploadCipherAttachmentThrowableError = BitwardenTestError.example

        await assertAsyncThrows(error: BitwardenTestError.example) {
            _ = try await subject.saveAttachment(cipherView: .fixture(id: "1"), fileData: Data(), fileName: "file.txt")
        }

        XCTAssertEqual(errorReporter.errors as? [BitwardenSdk.BitwardenError], [cleanupError])
    }

    /// `saveAttachment(cipherView:fileData:fileName:)` throws if the encrypted attachment is missing
    /// data needed to create the attachment.
    func test_saveAttachment_sdkCipherOperations_missingEncryptedData() async throws {
        configService.featureFlagsBool[.sdkCipherOperations] = true
        clientAttachments.encryptBufferReturnValue = AttachmentEncryptResult(
            attachment: .fixture(size: nil, fileName: "encrypted-name", key: "attachment-key"),
            contents: Data(),
        )

        await assertAsyncThrows(error: BitwardenError.dataError("Missing encrypted attachment data")) {
            _ = try await subject.saveAttachment(cipherView: .fixture(id: "1"), fileData: Data(), fileName: "file.txt")
        }
        XCTAssertFalse(clientAttachments.createAttachmentCalled)
    }

    /// `saveAttachment(cipherView:fileData:fileName:)` throws a `ServerError` if the SDK fails to
    /// create the attachment due to a server error response.
    func test_saveAttachment_sdkCipherOperations_serverError() async throws {
        configService.featureFlagsBool[.sdkCipherOperations] = true
        clientAttachments.encryptBufferReturnValue = AttachmentEncryptResult(
            attachment: .fixture(size: "9", fileName: "encrypted-name", key: "attachment-key"),
            contents: Data(),
        )
        let message = #"error in response: status code 400 Bad Request: {"message":"Error!","object":"error"}"#
        clientAttachments.createAttachmentThrowableError = BitwardenSdk.BitwardenError.CreateAttachment(
            .Api(message: message),
        )

        let serverError = ServerError.error(errorResponse: .init(validationErrors: nil, message: "Error!"))
        await assertAsyncThrows(error: serverError) {
            _ = try await subject.saveAttachment(cipherView: .fixture(id: "1"), fileData: Data(), fileName: "file.txt")
        }
        XCTAssertFalse(fileAPIService.uploadCipherAttachmentCalled)
    }

    /// `softDeleteCipher()` throws on id errors.
    func test_softDeleteCipher_idError_nil() async throws {
        stateService.accounts = [.fixtureAccountLogin()]
        stateService.activeAccount = .fixtureAccountLogin()
        await assertAsyncThrows(error: CipherAPIServiceError.updateMissingId) {
            try await subject.softDeleteCipher(.fixture(id: nil))
        }
    }

    /// `softDeleteCipher()` deletes cipher from back end and local storage.
    func test_softDeleteCipher() async throws {
        client.result = .httpSuccess(testData: APITestData(data: Data()))
        stateService.accounts = [.fixtureAccountLogin()]
        stateService.activeAccount = .fixtureAccountLogin()
        let cipherView: CipherView = .fixture(id: "123")
        cipherService.softDeleteWithServerResult = .success(())

        try await subject.softDeleteCipher(cipherView)

        XCTAssertNil(cipherView.deletedDate)
        XCTAssertNotNil(cipherService.softDeleteCipher?.deletedDate)
        XCTAssertEqual(cipherService.softDeleteCipherId, "123")
        XCTAssertEqual(cipherEncryptionMediator.encryptAndUpdateCipherReceivedCipherView?.id, "123")
    }

    /// `softDeleteCipher()` soft deletes the cipher with the SDK when the SDK cipher operations
    /// feature flag is enabled.
    func test_softDeleteCipher_sdkCipherOperations() async throws {
        configService.featureFlagsBool[.sdkCipherOperations] = true

        try await subject.softDeleteCipher(.fixture(id: "123"))

        XCTAssertEqual(clientCiphers.softDeleteReceivedCipherId, "123")
        XCTAssertFalse(cipherEncryptionMediator.encryptAndUpdateCipherCalled)
        XCTAssertNil(cipherService.softDeleteCipherId)
    }

    /// `softDeleteCipher()` throws a `ServerError` if the SDK fails to soft delete the cipher due
    /// to a server error response.
    func test_softDeleteCipher_sdkCipherOperations_serverError() async throws {
        configService.featureFlagsBool[.sdkCipherOperations] = true
        let message = #"error in response: status code 400 Bad Request: {"message":"Error!","object":"error"}"#
        clientCiphers.softDeleteThrowableError = BitwardenSdk.BitwardenError.DeleteCipher(.Api(message: message))

        let serverError = ServerError.error(errorResponse: .init(validationErrors: nil, message: "Error!"))
        await assertAsyncThrows(error: serverError) {
            try await subject.softDeleteCipher(.fixture(id: "123"))
        }
    }

    /// `vaultListPublisher(filter:)` makes a strategy and builds the vault list sections.
    func test_vaultListPublisher() async throws {
        let expectedSections = [
            VaultListSection(
                id: "1",
                items: [VaultListItem(cipherListView: .fixture())!],
                name: "TestingSection",
            ),
        ]
        let publisher = Just(VaultListData(sections: expectedSections))
            .setFailureType(to: Error.self)
            .eraseToAnyPublisher()

        vaultListDirectorStrategy.buildReturnValue = AsyncThrowingPublisher(publisher)

        let filter = VaultListFilter(options: [.addTOTPGroup, .addHiddenItemsGroup])
        var iterator = try await subject.vaultListPublisher(filter: filter).makeAsyncIterator()
        let vaultListData = try await iterator.next()
        let sections = try XCTUnwrap(vaultListData?.sections)

        XCTAssertTrue(vaultListDirectorStrategyFactory.makeCalled)
        XCTAssertNotNil(vaultListDirectorStrategyFactory.makeReceivedFilter)
        XCTAssertTrue(vaultListDirectorStrategy.buildCalled)
        XCTAssertEqual(sections.count, 1)
        XCTAssertEqual(sections[safeIndex: 0]?.id, "1")
        XCTAssertEqual(sections[safeIndex: 0]?.name, "TestingSection")
        XCTAssertEqual(sections[safeIndex: 0]?.items.count, 1)
    }

    /// `vaultSearchListPublisher(filterPublisher:)` makes a strategy and builds the vault list sections for search.
    func test_vaultSearchListPublisher() async throws {
        let expectedSections = [
            VaultListSection(
                id: "1",
                items: [VaultListItem(cipherListView: .fixture())!],
                name: "TestingSection",
            ),
        ]
        let publisher = Just(VaultListData(sections: expectedSections))
            .setFailureType(to: Error.self)
            .eraseToAnyPublisher()

        vaultListSearchDirectorStrategy.buildReturnValue = AsyncThrowingPublisher(publisher)

        let filter = VaultListFilter(options: [.addTOTPGroup, .addHiddenItemsGroup])
        var iterator = try await subject.vaultSearchListPublisher(
            mode: .all,
            filterPublisher: filter.asPublisher(),
        ).makeAsyncIterator()
        let vaultListData = try await iterator.next()
        let sections = try XCTUnwrap(vaultListData?.sections)

        XCTAssertTrue(vaultListDirectorStrategyFactory.makeSearchStrategyCalled)
        XCTAssertEqual(vaultListDirectorStrategyFactory.makeSearchStrategyReceivedMode, .all)
        XCTAssertTrue(vaultListSearchDirectorStrategy.buildCalled)
        XCTAssertEqual(sections.count, 1)
        XCTAssertEqual(sections[safeIndex: 0]?.id, "1")
        XCTAssertEqual(sections[safeIndex: 0]?.name, "TestingSection")
        XCTAssertEqual(sections[safeIndex: 0]?.items.count, 1)
    }

    /// `unarchiveCipher()` throws on id errors.
    func test_unarchiveCipher_idError_nil() async throws {
        stateService.accounts = [.fixtureAccountLogin()]
        stateService.activeAccount = .fixtureAccountLogin()
        await assertAsyncThrows(error: CipherAPIServiceError.updateMissingId) {
            try await subject.unarchiveCipher(.fixture(id: nil))
        }
    }

    /// `unarchiveCipher()` unarchives cipher for the back end and in local storage.
    func test_unarchiveCipher() async throws {
        client.result = .httpSuccess(testData: APITestData(data: Data()))
        stateService.accounts = [.fixtureAccountLogin()]
        stateService.activeAccount = .fixtureAccountLogin()
        let cipherView: CipherView = .fixture(archivedDate: .now, id: "123")
        cipherService.unarchiveCipherResult = .success(())

        try await subject.unarchiveCipher(cipherView)

        XCTAssertNotNil(cipherView.archivedDate)
        XCTAssertNil(cipherService.unarchiveCipher?.archivedDate)
        XCTAssertEqual(cipherService.unarchiveCipherId, "123")
        XCTAssertNotNil(cipherEncryptionMediator.updateCipherKeyIfNeededReceivedCipherView?.archivedDate)
        XCTAssertNil(cipherEncryptionMediator.encryptAndUpdateCipherReceivedCipherView?.archivedDate)
    }

    // MARK: Private

    /// Returns a string containing a description of the vault list items.
    func dumpVaultListItems(_ items: [VaultListItem], indent: String = "") -> String {
        guard !items.isEmpty else { return indent + "(empty)" }
        return items.reduce(into: "") { result, item in
            switch item.itemType {
            case let .cipher(cipher, _):
                result.append(indent + "- Cipher: \(cipher.name)")
            case let .group(group, count):
                result.append(indent + "- Group: \(group.name) (\(count))")
            case let .totp(name, model):
                result.append(indent + "- TOTP: \(model.id) \(name) \(model.totpCode.displayCode)")
            }
            if item != items.last {
                result.append("\n")
            }
        }
    }

    /// Returns a string containing a description of the vault list sections.
    func dumpVaultListSections(_ sections: [VaultListSection]) -> String {
        sections.reduce(into: "") { result, section in
            result.append("Section: \(section.name)\n")
            result.append(dumpVaultListItems(section.items, indent: "  "))
            if section != sections.last {
                result.append("\n")
            }
        }
    }

    // MARK: Private

    /// Sets up the cipher service and SDK mocks so that `ciphers` are the active account's ciphers.
    private func prepareExistingLoginCiphers(_ ciphers: [Cipher]) {
        cipherService.fetchAllCiphersResult = .success(ciphers)
        cipherService.fetchCipherByIdResult = { id in .success(ciphers.first { $0.id == id }) }
        // `CipherListView(cipher:)` doesn't carry the login's username, so build the list views explicitly.
        clientCiphers.decryptListWithFailuresClosure = { ciphers in
            let successes = ciphers.map { cipher in
                CipherListView.fixture(
                    id: cipher.id,
                    type: cipher.type == .login
                        ? .login(.fixture(
                            username: cipher.login?.username,
                            uris: cipher.login?.uris?.map { LoginUriView(loginUri: $0) },
                        ))
                        : CipherListViewType(cipher: cipher),
                    deletedDate: cipher.deletedDate,
                )
            }
            return DecryptCipherListResult(successes: successes, failures: [])
        }
    }

    private func setupDefaultDecryptFido2AutofillCredentialsMocker(
        expectedCredentialId: Data,
        cipherIdToReturnEmptyFido2Credentials: String? = nil,
    ) {
        clientService.mockPlatform.mockFido2.getFido2AutofillCredentialsClosure = { cipherView in
            guard let cipherId = cipherView.id,
                  cipherId != cipherIdToReturnEmptyFido2Credentials else {
                return []
            }
            return [
                .fixture(
                    credentialId: expectedCredentialId,
                    cipherId: cipherId,
                    rpId: "myApp.com",
                ),
            ]
        }
    }
} // swiftlint:disable:this file_length
