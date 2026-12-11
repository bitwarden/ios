import BitwardenKitMocks
import CoreData
import XCTest

@testable import BitwardenShared
@testable import BitwardenSharedMocks

class PolicyDataStoreTests: BitwardenTestCase {
    // MARK: Properties

    var subject: DataStore!

    let policies: [PolicyResponseModel] = [
        PolicyResponseModel(
            data: nil,
            enabled: true,
            id: "1",
            organizationId: "org-1",
            revisionDate: Date(year: 2025, month: 12, day: 1),
            type: .twoFactorAuthentication,
        ),
        PolicyResponseModel(
            data: nil,
            enabled: true,
            id: "2",
            organizationId: "org-1",
            revisionDate: Date(year: 2025, month: 12, day: 1),
            type: .masterPassword,
        ),
    ]

    // MARK: Setup & Teardown

    override func setUp() {
        super.setUp()

        subject = DataStore(errorReporter: MockErrorReporter(), storeType: .memory)
    }

    override func tearDown() {
        super.tearDown()

        subject = nil
    }

    // MARK: Tests

    /// `deleteAllPolicies(user:)` removes all objects for the user.
    func test_deleteAllPolicies() async throws {
        try await insertPolicies(policies, userId: "1")
        try await insertPolicies(policies, userId: "2")

        try await subject.deleteAllPolicies(userId: "1")

        try XCTAssertTrue(fetchPolicies(userId: "1").isEmpty)
        try XCTAssertEqual(fetchPolicies(userId: "2").count, 2)
    }

    /// `fetchAllPolicies(userId:)` fetches all policies for a user.
    func test_fetchAllPolicies() async throws {
        try await insertPolicies(policies, userId: "1")

        let fetchedPolicies = try await subject.fetchAllPolicies(userId: "1")
        try XCTAssertEqual(fetchedPolicies, policies.map(Policy.init(responseModel:)))

        let emptyPolicies = try await subject.fetchAllPolicies(userId: "-1")
        XCTAssertEqual(emptyPolicies, [])
    }

    /// `fetchAllPolicies(userId:)` throws `DataMappingError.invalidData` for a persisted policy
    /// whose model can't be decoded, rather than skipping it like a policy with an unknown type.
    func test_fetchAllPolicies_invalidModelThrows() async throws {
        try await insertPolicies(policies, userId: "1")
        try await subject.backgroundContext.performAndSave {
            let policyData = PolicyData(context: self.subject.backgroundContext)
            policyData.id = "3"
            policyData.userId = "1"
            // A persisted policy that is missing its type fails decoding.
            policyData.modelData = Data(#"{"enabled": true, "id": "3", "organizationId": "org-1"}"#.utf8)
        }

        await assertAsyncThrows(error: DataMappingError.invalidData) {
            _ = try await subject.fetchAllPolicies(userId: "1")
        }
    }

    /// `fetchAllPolicies(userId:)` resolves a policy that was persisted with a raw type the app
    /// didn't recognize at the time, once the app recognizes that raw value.
    func test_fetchAllPolicies_previouslyUnknownTypeResolves() async throws {
        // Simulate a policy stored by an older app version that didn't recognize raw type 6.
        var storedPolicy = PolicyResponseModel.fixture(id: "3", organizationId: "org-1")
        storedPolicy.$type = .unknown(PolicyType.disableSend.rawValue)
        try await insertPolicies([storedPolicy], userId: "1")

        let fetchedPolicies = try await subject.fetchAllPolicies(userId: "1")
        XCTAssertEqual(fetchedPolicies.map(\.type), [.disableSend])

        let persistedData = try subject.backgroundContext.fetch(PolicyData.fetchByUserIdRequest(userId: "1"))
        XCTAssertEqual(persistedData.first?.model?.type, .disableSend)
    }

    /// `replacePolicies(_:userId:)` replaces the list of policies for the user.
    func test_replacePolicies() async throws {
        try await subject.replacePolicies(policies, userId: "1")

        let fetchedPolicies = try await subject.fetchAllPolicies(userId: "1")
        try XCTAssertEqual(fetchedPolicies, policies.map(Policy.init(responseModel:)))
    }

    /// `replacePolicies(_:userId:)` persists the policies in the `PolicyNewData` entity, which was
    /// retained when the legacy `PolicyData` entity was removed.
    func test_replacePolicies_persistsInPolicyNewDataEntity() async throws {
        try await subject.replacePolicies(policies, userId: "1")

        let fetchRequest = NSFetchRequest<PolicyData>(entityName: "PolicyNewData")
        let count = try subject.backgroundContext.count(for: fetchRequest)
        XCTAssertEqual(count, 2)
    }

    /// `replacePolicies(_:userId:)` persists a policy with an unrecognized type with its original
    /// raw value, and `fetchAllPolicies(userId:)` silently excludes it without throwing.
    func test_replacePolicies_unknownType() async throws {
        var unknownPolicy = PolicyResponseModel.fixture(id: "3", organizationId: "org-1")
        unknownPolicy.$type = .unknown(99)
        try await subject.replacePolicies(policies + [unknownPolicy], userId: "1")

        let fetchRequest = PolicyData.fetchByUserIdRequest(userId: "1")
        fetchRequest.sortDescriptors = [NSSortDescriptor(keyPath: \PolicyData.id, ascending: true)]
        let persistedData = try subject.backgroundContext.fetch(fetchRequest)
        XCTAssertEqual(persistedData.count, 3)
        let unknownPolicyData = try XCTUnwrap(persistedData.last)
        XCTAssertEqual(unknownPolicyData.model?.$type, .unknown(99))
        let modelJSON = try XCTUnwrap(
            JSONSerialization.jsonObject(with: XCTUnwrap(unknownPolicyData.modelData)) as? [String: Any],
        )
        XCTAssertEqual(modelJSON["type"] as? Int, 99)

        let fetchedPolicies = try await subject.fetchAllPolicies(userId: "1")
        XCTAssertEqual(fetchedPolicies.map(\.id), ["1", "2"])
    }

    // MARK: Test Helpers

    /// A test helper to fetch all policies for a user.
    private func fetchPolicies(userId: String) throws -> [Policy] {
        let fetchRequest = PolicyData.fetchByUserIdRequest(userId: userId)
        fetchRequest.sortDescriptors = [NSSortDescriptor(keyPath: \PolicyData.id, ascending: true)]
        return try subject.backgroundContext.fetch(fetchRequest).map(Policy.init(policyData:))
    }

    /// A test helper for inserting a list of policies for a user.
    private func insertPolicies(_ policies: [PolicyResponseModel], userId: String) async throws {
        try await subject.backgroundContext.performAndSave {
            for policy in policies {
                _ = PolicyData(context: self.subject.backgroundContext, userId: userId, policy: policy)
            }
        }
    }
}
