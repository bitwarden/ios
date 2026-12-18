import BitwardenKit
import BitwardenKitMocks
import Foundation
import TestHelpers
import Testing

@testable import BitwardenShared
@testable import BitwardenSharedMocks

@MainActor
struct BillingRepositoryTests {
    // MARK: Properties

    let activeAccountStateProvider: MockActiveAccountStateProvider
    let billingService: MockBillingService
    let billingStateService: MockBillingStateService
    let errorReporter: MockErrorReporter
    let now = Date(timeIntervalSince1970: 1_000_000_000)
    let premiumStatusService: MockPremiumStatusService
    let storefrontService: MockStorefrontService
    let subject: DefaultBillingRepository
    let timeProvider: MockTimeProvider
    let vaultRepository: MockVaultRepository

    // MARK: Setup

    init() {
        activeAccountStateProvider = MockActiveAccountStateProvider()
        billingService = MockBillingService()
        billingStateService = MockBillingStateService()
        errorReporter = MockErrorReporter()
        premiumStatusService = MockPremiumStatusService.withDefaults()
        storefrontService = MockStorefrontService()
        timeProvider = MockTimeProvider(.mockTime(now))
        vaultRepository = MockVaultRepository()

        subject = DefaultBillingRepository(
            activeAccountStateProvider: activeAccountStateProvider,
            billingService: billingService,
            billingStateService: billingStateService,
            errorReporter: errorReporter,
            premiumStatusService: premiumStatusService,
            storefrontService: storefrontService,
            timeProvider: timeProvider,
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

    /// `isInAppUpgradeAvailableOutsideSelfHosted()` returns `true` only when the storefront is US and the
    /// server isn't self-hosted.
    @Test(arguments: [
        (isSelfHosted: false, isUSStorefront: false, expectedResult: false),
        (isSelfHosted: false, isUSStorefront: true, expectedResult: true),
        (isSelfHosted: true, isUSStorefront: false, expectedResult: false),
        (isSelfHosted: true, isUSStorefront: true, expectedResult: false),
    ])
    func isInAppUpgradeAvailableOutsideSelfHosted(
        isSelfHosted: Bool,
        isUSStorefront: Bool,
        expectedResult: Bool,
    ) async {
        billingService.isSelfHostedReturnValue = isSelfHosted
        storefrontService.isUSStorefrontReturnValue = isUSStorefront

        let result = await subject.isInAppUpgradeAvailableOutsideSelfHosted()

        #expect(result == expectedResult)
    }

    /// `isPremiumUpgradeBannerAvailable()` returns `true` when the account is at least 7 days old.
    @Test
    func isPremiumUpgradeBannerAvailable_accountOldEnough() async {
        setUpAvailableBanner(accountAge: Constants.premiumUpgradeBannerAccountAge + 1)

        let result = await subject.isPremiumUpgradeBannerAvailable()

        #expect(result)
    }

    /// `isPremiumUpgradeBannerAvailable()` returns `false` when the account is less than 7 days old.
    @Test
    func isPremiumUpgradeBannerAvailable_accountTooNew() async {
        setUpAvailableBanner(accountAge: Constants.premiumUpgradeBannerAccountAge - 1)

        let result = await subject.isPremiumUpgradeBannerAvailable()

        #expect(!result)
    }

    /// `isPremiumUpgradeBannerAvailable()` returns `false` and logs the error when `hasMinimumCipherCount` throws.
    @Test
    func isPremiumUpgradeBannerAvailable_cipherCountThrows() async {
        setUpAvailableBanner()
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
        setUpAvailableBanner(accountAge: isOldEnough ? Constants.premiumUpgradeBannerAccountAge : 0)
        storefrontService.isUSStorefrontReturnValue = isUSStorefront
        premiumStatusService.doesAccountHavePremiumReturnValue = hasPremium
        vaultRepository.hasMinimumCipherCountResult = .success(hasMinimumCipherCount)

        let result = await subject.isPremiumUpgradeBannerAvailable()

        #expect(result == expected)
    }

    /// `isPremiumUpgradeBannerAvailable()` returns `false` when the only Premium the account has is a
    /// running reverse Premium trial.
    @Test
    func isPremiumUpgradeBannerAvailable_inTrial() async {
        setUpAvailableBanner()
        premiumStatusService.doesAccountHavePremiumReturnValue = true
        premiumStatusService.doesAccountHavePremiumBeyondTrialReturnValue = false

        let result = await subject.isPremiumUpgradeBannerAvailable()

        #expect(!result)
    }

    /// `isPremiumUpgradeBannerAvailable()` returns `false` when the active account has no creation date.
    @Test
    func isPremiumUpgradeBannerAvailable_noCreationDate() async {
        setUpAvailableBanner()
        activeAccountStateProvider.getActiveAccountCreationDateReturnValue = nil

        let result = await subject.isPremiumUpgradeBannerAvailable()

        #expect(!result)
    }

    // MARK: Private

    /// Sets up the mocks so the Upgrade to Premium banner is available.
    ///
    /// - Parameter accountAge: The age of the active account.
    ///
    private func setUpAvailableBanner(accountAge: TimeInterval = Constants.premiumUpgradeBannerAccountAge) {
        activeAccountStateProvider.getActiveAccountCreationDateReturnValue = now.addingTimeInterval(-accountAge)
        premiumStatusService.doesAccountHavePremiumReturnValue = false
        storefrontService.isUSStorefrontReturnValue = true
        vaultRepository.hasMinimumCipherCountResult = .success(true)
    }
}
