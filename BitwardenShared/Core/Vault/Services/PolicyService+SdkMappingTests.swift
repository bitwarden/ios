// swiftlint:disable:this file_name

import BitwardenSdk
import Testing

@testable import BitwardenShared
@testable import BitwardenSharedMocks

// MARK: - PolicyServiceSdkMappingTests

struct PolicyServiceSdkMappingTests {
    // MARK: Properties

    /// Every iOS `PolicyType` paired with its SDK equivalent.
    static let policyTypePairs: [(BitwardenShared.PolicyType, BitwardenSdk.PolicyType)] = [
        (.twoFactorAuthentication, .twoFactorAuthentication),
        (.masterPassword, .masterPassword),
        (.passwordGenerator, .passwordGenerator),
        (.onlyOrg, .singleOrg),
        (.requireSSO, .requireSso),
        (.personalOwnership, .organizationDataOwnership),
        (.disableSend, .disableSend),
        (.sendOptions, .sendOptions),
        (.resetPassword, .resetPassword),
        (.maximumVaultTimeout, .maximumVaultTimeout),
        (.disablePersonalVaultExport, .disablePersonalVaultExport),
        (.activateAutofill, .activateAutofill),
        (.automaticAppLogIn, .automaticAppLogIn),
        (.freeFamiliesSponsorship, .freeFamiliesSponsorship),
        (.removeUnlockWithPin, .removeUnlockWithPin),
        (.restrictItemTypes, .restrictedItemTypes),
        (.uriMatchDefaults, .uriMatchDefaults),
        (.autotypeDefaultSetting, .autotypeDefaultSetting),
        (.automaticUserConfirmation, .automaticUserConfirmation),
        (.blockClaimedDomainAccountCreation, .blockClaimedDomainAccountCreation),
        (.organizationUserNotification, .organizationUserNotification),
        (.sendControls, .sendControls),
        (.fillAssist, .fillAssist),
        (.autotypeGaPolicy, .autotypeGaPolicy),
    ]

    // MARK: Tests - PolicyType

    /// `BitwardenSdk.PolicyType.init(_:)` maps each iOS policy type to its SDK equivalent, with
    /// matching raw values.
    @Test(arguments: policyTypePairs)
    func sdkPolicyType_init(iosType: BitwardenShared.PolicyType, sdkType: BitwardenSdk.PolicyType) {
        let convertedType = BitwardenSdk.PolicyType(iosType)
        #expect(convertedType == sdkType)
        #expect(iosType.rawValue == Int(sdkType.rawValue))
    }

    /// `PolicyType.init(_:)` maps each SDK policy type to its iOS equivalent.
    @Test(arguments: policyTypePairs)
    func policyType_init(iosType: BitwardenShared.PolicyType, sdkType: BitwardenSdk.PolicyType) {
        let convertedType = BitwardenShared.PolicyType(sdkType)
        #expect(convertedType == iosType)
    }

    /// Every iOS policy type round-trips through its SDK equivalent.
    @Test(arguments: BitwardenShared.PolicyType.allCases)
    func policyType_roundTrip(iosType: BitwardenShared.PolicyType) {
        #expect(BitwardenShared.PolicyType(BitwardenSdk.PolicyType(iosType)) == iosType)
    }

    /// `policyTypePairs` covers every iOS policy type exactly once.
    @Test
    func policyTypePairs_coverAllCases() {
        let iosTypes = Self.policyTypePairs.map(\.0)
        #expect(Set(iosTypes) == Set(BitwardenShared.PolicyType.allCases))
        #expect(iosTypes.count == BitwardenShared.PolicyType.allCases.count)
    }

    // MARK: Tests - Policy

    /// `BitwardenSdk.Policy.init(_:)` converts a policy of every type, preserving its properties.
    @Test(arguments: policyTypePairs)
    func sdkPolicy_init(iosType: BitwardenShared.PolicyType, sdkType: BitwardenSdk.PolicyType) {
        let policy = BitwardenShared.Policy.fixture(
            enabled: false,
            id: "policy-1",
            organizationId: "org-1",
            type: iosType,
        )

        let sdkPolicy = BitwardenSdk.Policy(policy)

        #expect(sdkPolicy.id == "policy-1")
        #expect(sdkPolicy.organizationId == "org-1")
        #expect(sdkPolicy.type == sdkType)
        #expect(sdkPolicy.enabled == false)
        #expect(BitwardenShared.Policy(sdkPolicy) == policy)
    }
}
