import BitwardenKitMocks
import TestHelpers
import Testing

@testable import BitwardenShared
@testable import BitwardenSharedMocks

@MainActor
struct BillingRepositoryTests {
    // MARK: Properties

    let billingStateService: MockBillingStateService
    let errorReporter: MockErrorReporter
    let premiumStatusService: MockPremiumStatusService
    let storefrontService: MockStorefrontService
    let subject: DefaultBillingRepository
    let vaultRepository: MockVaultRepository

    // MARK: Setup

    init() {
        billingStateService = MockBillingStateService()
        errorReporter = MockErrorReporter()
        premiumStatusService = MockPremiumStatusService.withDefaults()
        storefrontService = MockStorefrontService()
        vaultRepository = MockVaultRepository()

        subject = DefaultBillingRepository(
            billingStateService: billingStateService,
            errorReporter: errorReporter,
            premiumStatusService: premiumStatusService,
            storefrontService: storefrontService,
            vaultRepository: vaultRepository,
        )
    }

    // MARK: Tests

    /// `isInAppUpgradeAvailable()` returns `true` only when the storefront is US.
    @Test(arguments: [
        (isUSStorefront: false, expectedResult: false),
        (isUSStorefront: true, expectedResult: true),
    ])
    func isInAppUpgradeAvailable_storefront(isUSStorefront: Bool, expectedResult: Bool) async {
        storefrontService.isUSStorefrontReturnValue = isUSStorefront

        let result = await subject.isInAppUpgradeAvailable()

        #expect(result == expectedResult)
    }

    /// `isPremiumUpgradeBannerAvailable()` returns `false` and logs the error when `hasMinimumCipherCount` throws.
    @Test
    func isPremiumUpgradeBannerAvailable_cipherCountThrows() async {
        storefrontService.isUSStorefrontReturnValue = true
        billingStateService.isAccountOldEnoughForPremiumUpgradeReturnValue = true
        premiumStatusService.doesAccountHavePremiumBeyondTrialReturnValue = false
        vaultRepository.hasMinimumCipherCountResult = .failure(BitwardenTestError.example)

        let result = await subject.isPremiumUpgradeBannerAvailable()

        #expect(!result)
        #expect(errorReporter.errors as? [BitwardenTestError] == [.example])
    }

    /// `isPremiumUpgradeBannerAvailable()` returns `true` only when the vault has the minimum cipher count,
    /// the account is old enough, the user doesn't have Premium, and the storefront is US.
    @Test(arguments: [
        (hasMinimumCipherCount: false, hasPremium: false, isOldEnough: true, isUSStorefront: true, expected: false),
        (hasMinimumCipherCount: true, hasPremium: true, isOldEnough: true, isUSStorefront: true, expected: false),
        (hasMinimumCipherCount: true, hasPremium: false, isOldEnough: false, isUSStorefront: true, expected: false),
        (hasMinimumCipherCount: true, hasPremium: false, isOldEnough: true, isUSStorefront: false, expected: false),
        (hasMinimumCipherCount: true, hasPremium: false, isOldEnough: true, isUSStorefront: true, expected: true),
    ])
    func isPremiumUpgradeBannerAvailable_conditions(
        hasMinimumCipherCount: Bool,
        hasPremium: Bool,
        isOldEnough: Bool,
        isUSStorefront: Bool,
        expected: Bool,
    ) async {
        storefrontService.isUSStorefrontReturnValue = isUSStorefront
        billingStateService.isAccountOldEnoughForPremiumUpgradeReturnValue = isOldEnough
        premiumStatusService.doesAccountHavePremiumBeyondTrialReturnValue = hasPremium
        vaultRepository.hasMinimumCipherCountResult = .success(hasMinimumCipherCount)

        let result = await subject.isPremiumUpgradeBannerAvailable()

        #expect(result == expected)
    }
}
