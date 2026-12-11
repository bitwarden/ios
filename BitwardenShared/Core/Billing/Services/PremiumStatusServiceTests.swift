import BitwardenKitMocks
import TestHelpers
import Testing

@testable import BitwardenShared
@testable import BitwardenSharedMocks

// MARK: - PremiumStatusServiceTests

@MainActor
struct PremiumStatusServiceTests {
    // MARK: Properties

    let errorReporter: MockErrorReporter
    let organizationService: MockOrganizationService
    let premiumStatusStateService: MockPremiumStatusStateService
    let subject: DefaultPremiumStatusService

    // MARK: Setup

    init() {
        errorReporter = MockErrorReporter()
        organizationService = MockOrganizationService()
        premiumStatusStateService = MockPremiumStatusStateService()
        premiumStatusStateService.getHasPremiumPersonallyReturnValue = false

        subject = DefaultPremiumStatusService(
            errorReporter: errorReporter,
            organizationService: organizationService,
            premiumStatusStateService: premiumStatusStateService,
        )
    }

    // MARK: Tests

    /// `doesAccountHavePremium(userId:)` returns `true` when the account has Premium personally,
    /// without looking at its organizations.
    @Test
    func doesAccountHavePremium_personal() async {
        premiumStatusStateService.getHasPremiumPersonallyReturnValue = true

        let hasPremium = await subject.doesAccountHavePremium(userId: "1")

        #expect(hasPremium)
        #expect(premiumStatusStateService.getHasPremiumPersonallyReceivedUserId == "1")
        #expect(!organizationService.fetchAllOrganizationsCalled)
    }

    /// `doesAccountHavePremium(userId:)` returns whether one of the given account's organizations
    /// is enabled and grants Premium when the account has no Premium personally.
    @Test(arguments: [
        (organizations: [Organization](), expected: false),
        (organizations: [.fixture(enabled: true, usersGetPremium: false)], expected: false),
        (organizations: [.fixture(enabled: false, usersGetPremium: true)], expected: false),
        (organizations: [.fixture(enabled: true, usersGetPremium: true)], expected: true),
        (
            organizations: [
                .fixture(enabled: true, id: "1", usersGetPremium: false),
                .fixture(enabled: true, id: "2", usersGetPremium: true),
            ],
            expected: true,
        ),
    ])
    func doesAccountHavePremium_organization(organizations: [Organization], expected: Bool) async {
        organizationService.fetchAllOrganizationsUserIdResult = .success(organizations)

        let hasPremium = await subject.doesAccountHavePremium(userId: "2")

        #expect(hasPremium == expected)
        #expect(organizationService.fetchAllOrganizationsUserId == "2")
    }

    /// `doesAccountHavePremium(userId:)` logs the error and returns `false` when the account's
    /// stored Premium status can't be read.
    @Test
    func doesAccountHavePremium_stateError() async {
        premiumStatusStateService.getHasPremiumPersonallyThrowableError = StateServiceError.noActiveAccount

        let hasPremium = await subject.doesAccountHavePremium(userId: nil)

        #expect(!hasPremium)
        #expect(errorReporter.errors as? [StateServiceError] == [.noActiveAccount])
    }

    /// `doesAccountHavePremium(userId:)` logs the error and returns `false` when the account's
    /// organizations can't be fetched.
    @Test
    func doesAccountHavePremium_organizationError() async {
        organizationService.fetchAllOrganizationsUserIdResult = .failure(BitwardenTestError.example)

        let hasPremium = await subject.doesAccountHavePremium(userId: "1")

        #expect(!hasPremium)
        #expect(errorReporter.errors as? [BitwardenTestError] == [.example])
    }

    /// `doesAccountHavePremiumPersonally(userId:)` returns the personal Premium value stored with
    /// the given account, even when an organization grants Premium.
    @Test(arguments: [true, false])
    func doesAccountHavePremiumPersonally(stored: Bool) async {
        premiumStatusStateService.getHasPremiumPersonallyReturnValue = stored
        organizationService.fetchAllOrganizationsUserIdResult = .success(
            [.fixture(enabled: true, usersGetPremium: true)],
        )

        let hasPremiumPersonally = await subject.doesAccountHavePremiumPersonally(userId: "1")

        #expect(hasPremiumPersonally == stored)
        #expect(premiumStatusStateService.getHasPremiumPersonallyReceivedUserId == "1")
    }

    /// `doesAccountHavePremiumPersonally(userId:)` logs the error and returns `false` when the
    /// account's stored Premium status can't be read.
    @Test
    func doesAccountHavePremiumPersonally_stateError() async {
        premiumStatusStateService.getHasPremiumPersonallyThrowableError = StateServiceError.noAccounts

        let hasPremiumPersonally = await subject.doesAccountHavePremiumPersonally(userId: "1")

        #expect(!hasPremiumPersonally)
        #expect(errorReporter.errors as? [StateServiceError] == [.noAccounts])
    }

    /// `doesActiveAccountHavePremium()` checks the active account's organizations when the active
    /// account has no Premium personally.
    @Test
    func doesActiveAccountHavePremium_organization() async {
        organizationService.fetchAllOrganizationsResult = .success(
            [.fixture(enabled: true, usersGetPremium: true)],
        )

        let hasPremium = await subject.doesActiveAccountHavePremium()

        #expect(hasPremium)
        #expect(premiumStatusStateService.getHasPremiumPersonallyReceivedUserId == nil)
        #expect(organizationService.fetchAllOrganizationsUserId == nil)
    }

    /// `doesActiveAccountHavePremiumPersonally()` returns the personal Premium value stored with
    /// the active account.
    @Test
    func doesActiveAccountHavePremiumPersonally() async {
        premiumStatusStateService.getHasPremiumPersonallyReturnValue = true

        let hasPremiumPersonally = await subject.doesActiveAccountHavePremiumPersonally()

        #expect(hasPremiumPersonally)
        #expect(premiumStatusStateService.getHasPremiumPersonallyReceivedUserId == nil)
    }
}
