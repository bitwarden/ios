// swiftlint:disable:this file_name

import BitwardenKit
import BitwardenKitMocks
import BitwardenSdk
import Foundation
import TestHelpers
import Testing

@testable import BitwardenShared
@testable import BitwardenSharedMocks

// MARK: - CipherOwnershipHelperDefaultItemOwnershipTests

@MainActor
struct CipherOwnershipHelperDefaultItemOwnershipTests {
    // MARK: Properties

    let defaultItemOwnershipStateService: MockDefaultItemOwnershipStateService
    let errorReporter: MockErrorReporter
    let policyService: MockPolicyService
    let stateService: MockStateService
    let subject: DefaultCipherOwnershipHelper
    let vaultRepository: MockVaultRepository

    // MARK: Setup

    init() {
        defaultItemOwnershipStateService = MockDefaultItemOwnershipStateService()
        errorReporter = MockErrorReporter()
        policyService = MockPolicyService()
        stateService = MockStateService()
        stateService.activeAccount = .fixture()
        vaultRepository = MockVaultRepository()
        subject = DefaultCipherOwnershipHelper(
            defaultItemOwnershipStateService: defaultItemOwnershipStateService,
            errorReporter: errorReporter,
            policyService: policyService,
            stateService: stateService,
            timeProvider: MockTimeProvider(.mockTime(Date(year: 2024, month: 2, day: 14))),
            vaultRepository: vaultRepository,
        )
    }

    // MARK: Tests

    /// `resolveOwnership()` logs unexpected errors from reading default item preferences instead
    /// of silently swallowing them.
    @Test
    func resolveOwnership_logsUnexpectedPreferenceReadError() async throws {
        defaultItemOwnershipStateService.getDefaultItemOrganizationIdThrowableError = BitwardenTestError.example
        policyService.organizationsApplyingPolicyToUserResult[.personalOwnership] = []

        let ownership = try await subject.resolveOwnership()

        #expect(ownership == ResolvedCipherOwnership(collectionIds: [], organizationId: nil))
        #expect(errorReporter.errors as? [BitwardenTestError] == [.example])
    }

    /// `resolveOwnership()` ignores a saved collection ID when the resolved owner differs from the
    /// saved default organization, without clearing the saved collection preference.
    @Test
    func resolveOwnership_ownerOrgMismatchIgnoresSavedCollection() async throws {
        policyService.organizationsApplyingPolicyToUserResult[.personalOwnership] = ["org-policy"]
        defaultItemOwnershipStateService.getDefaultItemOrganizationIdReturnValue = "org-other"
        defaultItemOwnershipStateService.getDefaultItemCollectionIdReturnValue = "col-shared"
        stateService.hasPerformedSyncAfterLogin["1"] = true
        vaultRepository.fetchCipherOwnershipOptions = [
            .organization(id: "org-other", name: "Other Org"),
            .organization(id: "org-policy", name: "Policy Org"),
        ]
        vaultRepository.fetchCollectionsResult = .success([
            .fixture(
                id: "col-default",
                name: "Default",
                organizationId: "org-policy",
                type: .defaultUserCollection,
            ),
            .fixture(
                id: "col-shared",
                name: "Shared",
                organizationId: "org-policy",
                type: .sharedCollection,
            ),
        ])

        let ownership = try await subject.resolveOwnership()

        #expect(ownership == ResolvedCipherOwnership(collectionIds: ["col-default"], organizationId: "org-policy"))
        #expect(!defaultItemOwnershipStateService.setDefaultItemOrganizationIdCalled)
        #expect(!defaultItemOwnershipStateService.setDefaultItemCollectionIdCalled)
    }

    /// `resolveOwnership()` falls back to a policy organization without clearing a valid saved
    /// organization that isn't subject to the personal ownership policy.
    @Test
    func resolveOwnership_personalOwnershipDisabled_nonPolicySavedOrgNotReset() async throws {
        policyService.organizationsApplyingPolicyToUserResult[.personalOwnership] = ["org-policy"]
        defaultItemOwnershipStateService.getDefaultItemOrganizationIdReturnValue = "org-other"
        defaultItemOwnershipStateService.getDefaultItemCollectionIdReturnValue = "col-other"
        stateService.hasPerformedSyncAfterLogin["1"] = true
        vaultRepository.fetchCipherOwnershipOptions = [
            .organization(id: "org-other", name: "Other Org"),
            .organization(id: "org-policy", name: "Policy Org"),
        ]
        vaultRepository.fetchCollectionsResult = .success([
            .fixture(
                id: "col-policy",
                name: "Policy Default",
                organizationId: "org-policy",
                type: .defaultUserCollection,
            ),
        ])

        let ownership = try await subject.resolveOwnership()

        #expect(ownership == ResolvedCipherOwnership(collectionIds: ["col-policy"], organizationId: "org-policy"))
        #expect(!defaultItemOwnershipStateService.setDefaultItemOrganizationIdCalled)
        #expect(!defaultItemOwnershipStateService.setDefaultItemCollectionIdCalled)
    }

    /// `resolveOwnership()` prefers an eligible saved default organization and collection over the
    /// first policy organization and its default user collection when personal ownership is disabled.
    @Test
    func resolveOwnership_personalOwnershipDisabled_savedOrgAndCollection() async throws {
        policyService.organizationsApplyingPolicyToUserResult[.personalOwnership] = ["org-1", "org-2"]
        defaultItemOwnershipStateService.getDefaultItemOrganizationIdReturnValue = "org-2"
        defaultItemOwnershipStateService.getDefaultItemCollectionIdReturnValue = "col-shared"
        vaultRepository.fetchCipherOwnershipOptions = [
            .organization(id: "org-1", name: "Org 1"),
            .organization(id: "org-2", name: "Org 2"),
        ]
        vaultRepository.fetchCollectionsResult = .success([
            .fixture(id: "col-default", name: "Default", organizationId: "org-2", type: .defaultUserCollection),
            .fixture(id: "col-shared", name: "Shared", organizationId: "org-2", type: .sharedCollection),
        ])

        let ownership = try await subject.resolveOwnership()

        #expect(ownership == ResolvedCipherOwnership(collectionIds: ["col-shared"], organizationId: "org-2"))
    }

    /// `resolveOwnership()` uses a valid saved non-policy organization and its default user
    /// collection when no policy organization is present in the available ownership options.
    @Test
    func resolveOwnership_personalOwnershipDisabled_savedNonPolicyWhenNoPolicyOrg() async throws {
        policyService.organizationsApplyingPolicyToUserResult[.personalOwnership] = ["org-missing"]
        defaultItemOwnershipStateService.getDefaultItemOrganizationIdReturnValue = "org-other"
        vaultRepository.fetchCipherOwnershipOptions = [
            .organization(id: "org-other", name: "Other Org"),
        ]
        vaultRepository.fetchCollectionsResult = .success([
            .fixture(id: "col-only", name: "Only", organizationId: "org-other", type: .defaultUserCollection),
        ])

        let ownership = try await subject.resolveOwnership()

        #expect(ownership == ResolvedCipherOwnership(collectionIds: ["col-only"], organizationId: "org-other"))
    }

    /// `resolveOwnership()` selects an explicitly saved single writable shared collection when
    /// personal ownership is disabled.
    @Test
    func resolveOwnership_personalOwnershipDisabled_savedSingleSharedCollection() async throws {
        policyService.organizationsApplyingPolicyToUserResult[.personalOwnership] = ["org-1"]
        defaultItemOwnershipStateService.getDefaultItemOrganizationIdReturnValue = "org-1"
        defaultItemOwnershipStateService.getDefaultItemCollectionIdReturnValue = "col-shared"
        vaultRepository.fetchCipherOwnershipOptions = [
            .organization(id: "org-1", name: "Org 1"),
        ]
        vaultRepository.fetchCollectionsResult = .success([
            .fixture(id: "col-shared", name: "Shared", organizationId: "org-1", type: .sharedCollection),
        ])

        let ownership = try await subject.resolveOwnership()

        #expect(ownership == ResolvedCipherOwnership(collectionIds: ["col-shared"], organizationId: "org-1"))
    }

    /// `resolveOwnership()` throws `noDefaultCollection` instead of auto-selecting a single
    /// writable shared collection when personal ownership is disabled and no default collection is
    /// saved.
    @Test
    func resolveOwnership_personalOwnershipDisabled_singleSharedCollectionThrows() async throws {
        policyService.organizationsApplyingPolicyToUserResult[.personalOwnership] = ["org-1"]
        defaultItemOwnershipStateService.getDefaultItemOrganizationIdReturnValue = "org-1"
        vaultRepository.fetchCipherOwnershipOptions = [
            .organization(id: "org-1", name: "Org 1"),
        ]
        vaultRepository.fetchCollectionsResult = .success([
            .fixture(id: "col-shared", name: "Shared", organizationId: "org-1", type: .sharedCollection),
        ])

        await #expect(throws: CipherOwnershipHelperError.noDefaultCollection) {
            try await subject.resolveOwnership()
        }
    }

    /// `resolveOwnership()` uses the saved default organization and collection when personal
    /// ownership is allowed.
    @Test
    func resolveOwnership_personalOwnershipEnabled_defaultOrgAndCollection() async throws {
        policyService.organizationsApplyingPolicyToUserResult[.personalOwnership] = []
        defaultItemOwnershipStateService.getDefaultItemOrganizationIdReturnValue = "org-1"
        defaultItemOwnershipStateService.getDefaultItemCollectionIdReturnValue = "col-2"
        vaultRepository.fetchCipherOwnershipOptions = [
            .organization(id: "org-1", name: "Org 1"),
        ]
        vaultRepository.fetchCollectionsResult = .success([
            .fixture(id: "col-1", name: "One", organizationId: "org-1"),
            .fixture(id: "col-2", name: "Two", organizationId: "org-1"),
        ])

        let ownership = try await subject.resolveOwnership()

        #expect(ownership == ResolvedCipherOwnership(collectionIds: ["col-2"], organizationId: "org-1"))
    }

    /// `resolveOwnership()` falls back gracefully to the personal vault when personal ownership is
    /// allowed and no single or saved writable collection can be resolved.
    @Test
    func resolveOwnership_personalOwnershipEnabled_fallbackToPersonal() async throws {
        policyService.organizationsApplyingPolicyToUserResult[.personalOwnership] = []
        defaultItemOwnershipStateService.getDefaultItemOrganizationIdReturnValue = "org-1"
        vaultRepository.fetchCipherOwnershipOptions = [
            .organization(id: "org-1", name: "Org 1"),
        ]
        vaultRepository.fetchCollectionsResult = .success([
            .fixture(id: "col-default", name: "Default", organizationId: "org-1", type: .defaultUserCollection),
            .fixture(id: "col-shared", name: "Shared", organizationId: "org-1", type: .sharedCollection),
        ])

        let ownership = try await subject.resolveOwnership()

        #expect(ownership == ResolvedCipherOwnership(collectionIds: [], organizationId: nil))
    }

    /// `resolveOwnership()` selects an explicitly saved single writable shared collection when
    /// personal ownership is allowed.
    @Test
    func resolveOwnership_personalOwnershipEnabled_savedSingleSharedCollection() async throws {
        policyService.organizationsApplyingPolicyToUserResult[.personalOwnership] = []
        defaultItemOwnershipStateService.getDefaultItemOrganizationIdReturnValue = "org-1"
        defaultItemOwnershipStateService.getDefaultItemCollectionIdReturnValue = "col-shared"
        vaultRepository.fetchCipherOwnershipOptions = [
            .organization(id: "org-1", name: "Org 1"),
        ]
        vaultRepository.fetchCollectionsResult = .success([
            .fixture(id: "col-shared", name: "Shared", organizationId: "org-1", type: .sharedCollection),
        ])

        let ownership = try await subject.resolveOwnership()

        #expect(ownership == ResolvedCipherOwnership(collectionIds: ["col-shared"], organizationId: "org-1"))
    }

    /// `resolveOwnership()` falls back to the personal vault instead of auto-selecting a single
    /// writable shared collection when personal ownership is allowed and no default collection is
    /// saved.
    @Test
    func resolveOwnership_personalOwnershipEnabled_singleSharedCollection() async throws {
        policyService.organizationsApplyingPolicyToUserResult[.personalOwnership] = []
        defaultItemOwnershipStateService.getDefaultItemOrganizationIdReturnValue = "org-1"
        vaultRepository.fetchCipherOwnershipOptions = [
            .organization(id: "org-1", name: "Org 1"),
        ]
        vaultRepository.fetchCollectionsResult = .success([
            .fixture(id: "col-only", name: "Only", organizationId: "org-1", type: .sharedCollection),
        ])

        let ownership = try await subject.resolveOwnership()

        #expect(ownership == ResolvedCipherOwnership(collectionIds: [], organizationId: nil))
    }

    /// `resolveOwnership()` falls back to the personal vault when personal ownership is allowed
    /// and the saved default organization has zero writable collections.
    @Test
    func resolveOwnership_personalOwnershipEnabled_zeroWritableCollections() async throws {
        policyService.organizationsApplyingPolicyToUserResult[.personalOwnership] = []
        defaultItemOwnershipStateService.getDefaultItemOrganizationIdReturnValue = "org-1"
        defaultItemOwnershipStateService.getDefaultItemCollectionIdReturnValue = "col-1"
        vaultRepository.fetchCipherOwnershipOptions = [
            .organization(id: "org-1", name: "Org 1"),
        ]
        vaultRepository.fetchCollectionsResult = .success([])

        let ownership = try await subject.resolveOwnership()

        #expect(ownership == ResolvedCipherOwnership(collectionIds: [], organizationId: nil))
    }

    /// `resolveOwnership()` auto-resets a stale saved collection only after sync has occurred and
    /// falls back to the default user collection when personal ownership is disabled.
    @Test
    func resolveOwnership_staleCollection_resetGuard() async throws {
        policyService.organizationsApplyingPolicyToUserResult[.personalOwnership] = ["org-1"]
        defaultItemOwnershipStateService.getDefaultItemOrganizationIdReturnValue = "org-1"
        defaultItemOwnershipStateService.getDefaultItemCollectionIdReturnValue = "col-stale"
        stateService.hasPerformedSyncAfterLogin["1"] = false
        vaultRepository.fetchCipherOwnershipOptions = [
            .organization(id: "org-1", name: "Org 1"),
        ]
        vaultRepository.fetchCollectionsResult = .success([
            .fixture(id: "col-default", name: "Default", organizationId: "org-1", type: .defaultUserCollection),
            .fixture(id: "col-other", name: "Other", organizationId: "org-1", type: .sharedCollection),
        ])

        let beforeSync = try await subject.resolveOwnership()
        #expect(beforeSync == ResolvedCipherOwnership(collectionIds: ["col-default"], organizationId: "org-1"))
        #expect(!defaultItemOwnershipStateService.setDefaultItemCollectionIdCalled)

        stateService.hasPerformedSyncAfterLogin["1"] = true
        let afterSync = try await subject.resolveOwnership()
        #expect(afterSync == ResolvedCipherOwnership(collectionIds: ["col-default"], organizationId: "org-1"))
        #expect(!defaultItemOwnershipStateService.setDefaultItemOrganizationIdCalled)
        #expect(defaultItemOwnershipStateService.setDefaultItemCollectionIdReceivedArguments?.collectionId == nil)
        #expect(defaultItemOwnershipStateService.setDefaultItemCollectionIdCalled)
    }

    /// `resolveOwnership()` auto-resets a stale saved organization only after sync has occurred.
    @Test
    func resolveOwnership_staleOrg_resetGuard() async throws {
        policyService.organizationsApplyingPolicyToUserResult[.personalOwnership] = []
        defaultItemOwnershipStateService.getDefaultItemOrganizationIdReturnValue = "org-stale"
        defaultItemOwnershipStateService.getDefaultItemCollectionIdReturnValue = "col-stale"
        stateService.hasPerformedSyncAfterLogin["1"] = false
        vaultRepository.fetchCipherOwnershipOptions = []

        let beforeSync = try await subject.resolveOwnership()
        #expect(beforeSync == ResolvedCipherOwnership(collectionIds: [], organizationId: nil))
        #expect(!defaultItemOwnershipStateService.setDefaultItemOrganizationIdCalled)

        stateService.hasPerformedSyncAfterLogin["1"] = true
        let afterSync = try await subject.resolveOwnership()
        #expect(afterSync == ResolvedCipherOwnership(collectionIds: [], organizationId: nil))
        #expect(defaultItemOwnershipStateService.setDefaultItemOrganizationIdCalled)
        #expect(defaultItemOwnershipStateService.setDefaultItemOrganizationIdReceivedArguments?.organizationId == nil)
    }
}
