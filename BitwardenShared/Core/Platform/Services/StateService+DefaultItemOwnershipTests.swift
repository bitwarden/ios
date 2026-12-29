// swiftlint:disable:this file_name

import BitwardenKit
import BitwardenKitMocks
import Foundation
import Testing

@testable import BitwardenShared
@testable import BitwardenSharedMocks

// MARK: - StateServiceDefaultItemOwnershipTests

@MainActor
struct StateServiceDefaultItemOwnershipTests {
    // MARK: Properties

    let appSettingsStore: MockAppSettingsStore
    let subject: DefaultStateService

    // MARK: Setup

    init() {
        appSettingsStore = MockAppSettingsStore()
        subject = DefaultStateService(
            appSettingsStore: appSettingsStore,
            dataStore: DataStore(errorReporter: MockErrorReporter(), storeType: .memory),
            errorReporter: MockErrorReporter(),
            keychainRepository: MockKeychainRepository(),
            userSessionKeychainRepository: MockUserSessionKeychainRepository(),
        )
    }

    // MARK: Tests

    /// `deleteAccount()` clears default item organization and collection IDs for the active user
    /// without affecting other accounts.
    @Test
    func deleteAccount_clearsDefaults() async throws {
        await subject.addAccount(.fixture(profile: .fixture(userId: "1")))
        await subject.addAccount(.fixture(profile: .fixture(userId: "2")))
        try await subject.setDefaultItemOrganizationId("org-1", userId: "1")
        try await subject.setDefaultItemCollectionId("col-1", userId: "1")
        try await subject.setDefaultItemOrganizationId("org-2", userId: "2")
        try await subject.setDefaultItemCollectionId("col-2", userId: "2")

        try await subject.deleteAccount()

        #expect(appSettingsStore.defaultItemOrganizationIdByUserId["1"] == "org-1")
        #expect(appSettingsStore.defaultItemCollectionIdByUserId["1"] == "col-1")
        #expect(appSettingsStore.defaultItemOrganizationIdByUserId["2"] == nil)
        #expect(appSettingsStore.defaultItemCollectionIdByUserId["2"] == nil)
    }

    /// `getDefaultItemCollectionId()` returns the default item collection ID for the active or
    /// specified account.
    @Test
    func getDefaultItemCollectionId() async throws {
        await subject.addAccount(.fixture(profile: .fixture(userId: "1")))
        await subject.addAccount(.fixture(profile: .fixture(userId: "2")))

        let initialValue = try await subject.getDefaultItemCollectionId()
        #expect(initialValue == nil)

        appSettingsStore.defaultItemCollectionIdByUserId["1"] = "col-1"
        appSettingsStore.defaultItemCollectionIdByUserId["2"] = "col-2"

        #expect(try await subject.getDefaultItemCollectionId() == "col-2")
        #expect(try await subject.getDefaultItemCollectionId(userId: "1") == "col-1")
    }

    /// `getDefaultItemOrganizationId()` returns the default item organization ID for the active or
    /// specified account.
    @Test
    func getDefaultItemOrganizationId() async throws {
        await subject.addAccount(.fixture(profile: .fixture(userId: "1")))
        await subject.addAccount(.fixture(profile: .fixture(userId: "2")))

        let initialValue = try await subject.getDefaultItemOrganizationId()
        #expect(initialValue == nil)

        appSettingsStore.defaultItemOrganizationIdByUserId["1"] = "org-1"
        appSettingsStore.defaultItemOrganizationIdByUserId["2"] = "org-2"

        #expect(try await subject.getDefaultItemOrganizationId() == "org-2")
        #expect(try await subject.getDefaultItemOrganizationId(userId: "1") == "org-1")
    }

    /// `logoutAccount(userId:userInitiated:)` clears default item organization and collection IDs
    /// for the logged-out user on a hard (`userInitiated: true`) logout without affecting other
    /// accounts.
    @Test
    func logoutAccount_hardLogoutClearsDefaults() async throws {
        await subject.addAccount(.fixture(profile: .fixture(userId: "1")))
        await subject.addAccount(.fixture(profile: .fixture(userId: "2")))
        try await subject.setDefaultItemOrganizationId("org-1", userId: "1")
        try await subject.setDefaultItemCollectionId("col-1", userId: "1")
        try await subject.setDefaultItemOrganizationId("org-2", userId: "2")
        try await subject.setDefaultItemCollectionId("col-2", userId: "2")

        try await subject.logoutAccount(userId: "1", userInitiated: true)

        #expect(appSettingsStore.defaultItemOrganizationIdByUserId["1"] == nil)
        #expect(appSettingsStore.defaultItemCollectionIdByUserId["1"] == nil)
        #expect(appSettingsStore.defaultItemOrganizationIdByUserId["2"] == "org-2")
        #expect(appSettingsStore.defaultItemCollectionIdByUserId["2"] == "col-2")
    }

    /// `logoutAccount(userId:userInitiated:)` preserves default item organization and collection
    /// IDs on a soft (`userInitiated: false`) timeout logout.
    @Test
    func logoutAccount_softLogoutPreservesDefaults() async throws {
        await subject.addAccount(.fixture(profile: .fixture(userId: "1")))
        try await subject.setDefaultItemOrganizationId("org-1", userId: "1")
        try await subject.setDefaultItemCollectionId("col-1", userId: "1")

        try await subject.logoutAccount(userId: "1", userInitiated: false)

        #expect(appSettingsStore.defaultItemOrganizationIdByUserId["1"] == "org-1")
        #expect(appSettingsStore.defaultItemCollectionIdByUserId["1"] == "col-1")
    }

    /// `setDefaultItemCollectionId(_:userId:)` sets and clears the default item collection ID for a
    /// user without affecting other users.
    @Test
    func setDefaultItemCollectionId() async throws {
        await subject.addAccount(.fixture(profile: .fixture(userId: "1")))
        try await subject.setDefaultItemOrganizationId("org-1")
        try await subject.setDefaultItemOrganizationId("org-other", userId: "2")
        try await subject.setDefaultItemCollectionId("col-other", userId: "2")

        try await subject.setDefaultItemCollectionId("col-1")
        #expect(appSettingsStore.defaultItemCollectionIdByUserId["1"] == "col-1")
        #expect(appSettingsStore.defaultItemCollectionIdByUserId["2"] == "col-other")

        try await subject.setDefaultItemCollectionId(nil)
        #expect(appSettingsStore.defaultItemCollectionIdByUserId["1"] == nil)
        #expect(appSettingsStore.defaultItemCollectionIdByUserId["2"] == "col-other")
    }

    /// `setDefaultItemCollectionId(_:userId:)` ignores non-nil values and clears any stale
    /// orphaned collection ID when no default organization is stored.
    @Test
    func setDefaultItemCollectionId_ignoresNonNilWhenOrgIsNil() async throws {
        await subject.addAccount(.fixture(profile: .fixture(userId: "1")))
        appSettingsStore.defaultItemCollectionIdByUserId["1"] = "col-orphan"

        try await subject.setDefaultItemCollectionId("col-1")

        #expect(appSettingsStore.defaultItemOrganizationIdByUserId["1"] == nil)
        #expect(appSettingsStore.defaultItemCollectionIdByUserId["1"] == nil)
    }

    /// `setDefaultItemOrganizationId(_:userId:)` preserves the collection ID when re-setting the
    /// same organization, and clears it when changing or clearing the organization.
    @Test
    func setDefaultItemOrganizationId_clearsCollectionOnChangeAndNil() async throws {
        await subject.addAccount(.fixture(profile: .fixture(userId: "1")))
        try await subject.setDefaultItemOrganizationId("org-other", userId: "2")
        try await subject.setDefaultItemCollectionId("col-other", userId: "2")

        try await subject.setDefaultItemOrganizationId("org-1")
        try await subject.setDefaultItemCollectionId("col-1")

        // Setting the same org keeps the default collection.
        try await subject.setDefaultItemOrganizationId("org-1")
        #expect(appSettingsStore.defaultItemOrganizationIdByUserId["1"] == "org-1")
        #expect(appSettingsStore.defaultItemCollectionIdByUserId["1"] == "col-1")

        // Changing to a different org clears the default collection.
        try await subject.setDefaultItemOrganizationId("org-2")
        #expect(appSettingsStore.defaultItemOrganizationIdByUserId["1"] == "org-2")
        #expect(appSettingsStore.defaultItemCollectionIdByUserId["1"] == nil)
        #expect(appSettingsStore.defaultItemOrganizationIdByUserId["2"] == "org-other")
        #expect(appSettingsStore.defaultItemCollectionIdByUserId["2"] == "col-other")

        // Clearing the org also clears any stored default collection.
        try await subject.setDefaultItemCollectionId("col-2")
        try await subject.setDefaultItemOrganizationId(nil)
        #expect(appSettingsStore.defaultItemOrganizationIdByUserId["1"] == nil)
        #expect(appSettingsStore.defaultItemCollectionIdByUserId["1"] == nil)
        #expect(appSettingsStore.defaultItemOrganizationIdByUserId["2"] == "org-other")
        #expect(appSettingsStore.defaultItemCollectionIdByUserId["2"] == "col-other")
    }

    /// `setDefaultItemOrganizationId(_:userId:)` throws when there is no active account and no user
    /// ID is supplied.
    @Test
    func setDefaultItemOrganizationId_noActiveAccount() async {
        await #expect(throws: StateServiceError.noActiveAccount) {
            try await subject.setDefaultItemOrganizationId("org-1")
        }
    }
}
