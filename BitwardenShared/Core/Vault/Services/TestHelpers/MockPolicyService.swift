import BitwardenKit
import BitwardenSdk
@testable import BitwardenShared

class MockPolicyService: PolicyService {
    var applyPasswordGenerationOptionsCalled = false
    var applyPasswordGenerationOptionsError: Error?
    var applyPasswordGenerationOptionsResult = false
    var applyPasswordGenerationOptionsTransform = { (_: inout PasswordGenerationOptions) in }

    var fetchTimeoutPolicyValuesResult: Result<SessionTimeoutPolicy?, Error> = .success(nil)

    var getEarliestOrganizationRequiringItemTransferResult: String? // swiftlint:disable:this identifier_name

    var getMasterPasswordPolicyOptionsResult: Result<MasterPasswordPolicyOptions?, Error> = .success(
        MasterPasswordPolicyOptions(
            minComplexity: 2,
            minLength: 8,
            requireUpper: true,
            requireLower: false,
            requireNumbers: true,
            requireSpecial: false,
            enforceOnLogin: true,
        ),
    )

    // swiftlint:disable:next identifier_name
    var getOrganizationUserNotificationBannerDataResult: OrganizationUserNotificationBannerData?

    var getRestrictedItemCipherTypesResult: [BitwardenShared.CipherType] = []

    var getSendPolicyOptionsResult = SendPolicyOptions()

    var organizationsApplyingPolicyToUserResult: [BitwardenShared.PolicyType: [String]] = [:]

    var policyAppliesToUserResult = [BitwardenShared.PolicyType: Bool]()
    var policyAppliesToUserPoliciesType = [BitwardenShared.PolicyType]()
    var policyAppliesToUserPolicies = [BitwardenShared.Policy]()
    var policyAppliesToUserUserIds = [String]()

    var replacePoliciesPolicies = [PolicyResponseModel]()
    var replacePoliciesUserId: String?
    var replacePoliciesResult: Result<Void, Error> = .success(())

    func applyPasswordGenerationPolicy(options: inout PasswordGenerationOptions) async throws -> Bool {
        applyPasswordGenerationOptionsCalled = true
        if let applyPasswordGenerationOptionsError {
            throw applyPasswordGenerationOptionsError
        }
        applyPasswordGenerationOptionsTransform(&options)
        return applyPasswordGenerationOptionsResult
    }

    func fetchTimeoutPolicyValues() async throws -> SessionTimeoutPolicy? {
        try fetchTimeoutPolicyValuesResult.get()
    }

    func getEarliestOrganizationRequiringItemTransfer() async -> String? {
        getEarliestOrganizationRequiringItemTransferResult
    }

    func getOrganizationIdsForRestricItemTypesPolicy() async -> [String] {
        policyAppliesToUserPolicies.map(\.organizationId)
    }

    func getOrganizationUserNotificationBannerData() async -> OrganizationUserNotificationBannerData? {
        getOrganizationUserNotificationBannerDataResult
    }

    func getRestrictedItemCipherTypes() async -> [BitwardenShared.CipherType] {
        getRestrictedItemCipherTypesResult
    }

    func getMasterPasswordPolicyOptions() async throws -> MasterPasswordPolicyOptions? {
        try getMasterPasswordPolicyOptionsResult.get()
    }

    func getSendPolicyOptions() async -> SendPolicyOptions {
        getSendPolicyOptionsResult
    }

    func organizationsApplyingPolicyToUser(_ policyType: BitwardenShared.PolicyType) async -> [String] {
        organizationsApplyingPolicyToUserResult[policyType] ?? []
    }

    func policyAppliesToUser(_ policyType: BitwardenShared.PolicyType) async -> Bool {
        policyAppliesToUserPoliciesType.append(policyType)
        return policyAppliesToUserResult[policyType] ?? false
    }

    func policyAppliesToUser(_ policyType: BitwardenShared.PolicyType, userId: String) async -> Bool {
        policyAppliesToUserPoliciesType.append(policyType)
        policyAppliesToUserUserIds.append(userId)
        return policyAppliesToUserResult[policyType] ?? false
    }

    func replacePolicies(_ policies: [PolicyResponseModel], userId: String) async throws {
        replacePoliciesPolicies = policies
        replacePoliciesUserId = userId
        try replacePoliciesResult.get()
    }
}
