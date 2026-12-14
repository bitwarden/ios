import BitwardenKit
import BitwardenKitMocks
import Foundation
import Testing

@testable import BitwardenShared
@testable import BitwardenSharedMocks

struct PolicyTests {
    // MARK: Tests

    /// `init(policyData:)` initializes a policy from persisted policy data with a known type.
    @Test
    func init_policyData() throws {
        let dataStore = DataStore(errorReporter: MockErrorReporter(), storeType: .memory)
        let policyData = PolicyData(
            context: dataStore.backgroundContext,
            userId: "1",
            policy: .fixture(id: "policy-1", organizationId: "org-1", type: .disableSend),
        )
        let subject = try Policy(policyData: policyData)
        #expect(subject == .fixture(id: "policy-1", organizationId: "org-1", type: .disableSend))
    }

    /// `init(policyData:)` throws an `UnknownEnumValueError` for persisted policy data with an
    /// unrecognized type.
    @Test
    func init_policyData_unknownType() {
        let dataStore = DataStore(errorReporter: MockErrorReporter(), storeType: .memory)
        var responseModel = PolicyResponseModel.fixture(id: "policy-1")
        responseModel.$type = .unknown(99)
        let policyData = PolicyData(context: dataStore.backgroundContext, userId: "1", policy: responseModel)
        #expect(throws: UnknownEnumValueError(enumName: "PolicyType", rawValue: "99", itemId: "policy-1")) {
            try Policy(policyData: policyData)
        }
    }

    /// `init(responseModel:)` initializes a policy from a response model with a known type.
    @Test
    func init_responseModel() throws {
        let subject = try Policy(responseModel: .fixture(id: "policy-1", organizationId: "org-1", type: .disableSend))
        #expect(subject == .fixture(id: "policy-1", organizationId: "org-1", type: .disableSend))
    }

    /// `init(responseModel:)` throws an `UnknownEnumValueError` for a response model with an
    /// unrecognized type.
    @Test
    func init_responseModel_unknownType() {
        var responseModel = PolicyResponseModel.fixture(id: "policy-1")
        responseModel.$type = .unknown(99)
        #expect(throws: UnknownEnumValueError(enumName: "PolicyType", rawValue: "99", itemId: "policy-1")) {
            try Policy(responseModel: responseModel)
        }
    }

    /// `policyWithEarliestRevisionDate` returns `nil` for an empty list.
    @Test
    func policyWithEarliestRevisionDate_empty() {
        let policies: [Policy] = []
        #expect(policies.policyWithEarliestRevisionDate == nil)
    }

    /// `policyWithEarliestRevisionDate` returns the policy with the earliest revision date.
    @Test
    func policyWithEarliestRevisionDate_multiplePolicies() {
        let earliest = Policy.fixture(id: "policy-2", revisionDate: Date(year: 2024, month: 1, day: 10))
        let policies = [
            Policy.fixture(id: "policy-1", revisionDate: Date(year: 2024, month: 3, day: 15)),
            earliest,
            Policy.fixture(id: "policy-3", revisionDate: Date(year: 2024, month: 2, day: 20)),
        ]

        #expect(policies.policyWithEarliestRevisionDate == earliest)
    }

    /// `policyWithEarliestRevisionDate` treats a `nil` revision date as `.distantFuture`, so a policy with an
    /// actual date is preferred over one with a `nil` date.
    @Test
    func policyWithEarliestRevisionDate_nilRevisionDate() {
        let earliest = Policy.fixture(id: "policy-2", revisionDate: Date(year: 2024, month: 1, day: 10))
        let policies = [
            Policy.fixture(id: "policy-1", revisionDate: nil),
            earliest,
        ]

        #expect(policies.policyWithEarliestRevisionDate == earliest)
    }
}
