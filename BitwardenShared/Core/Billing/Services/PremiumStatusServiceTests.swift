import BitwardenKit
import BitwardenKitMocks
import Foundation
import TestHelpers
import Testing

@testable import BitwardenShared
@testable import BitwardenSharedMocks

// MARK: - PremiumStatusServiceTests

@MainActor
struct PremiumStatusServiceTests {
    // MARK: Properties

    let configService: MockConfigService
    let errorReporter: MockErrorReporter
    let organizationService: MockOrganizationService
    let premiumStatusStateService: MockPremiumStatusStateService
    let subject: DefaultPremiumStatusService
    let timeProvider: MockTimeProvider

    /// The date the reverse Premium trial ends in these tests.
    let trialEndDate = Date(year: 2027, month: 1, day: 2)

    // MARK: Setup

    init() {
        configService = MockConfigService()
        configService.featureFlagsBool[.reversePremiumTrial] = true
        errorReporter = MockErrorReporter()
        organizationService = MockOrganizationService()
        premiumStatusStateService = MockPremiumStatusStateService()
        premiumStatusStateService.getHasPremiumPersonallyReturnValue = false
        premiumStatusStateService.getPremiumTrialEndDateReturnValue = nil
        timeProvider = MockTimeProvider(.mockTime(Date(year: 2026, month: 12, day: 3, hour: 12)))

        subject = DefaultPremiumStatusService(
            configService: configService,
            errorReporter: errorReporter,
            organizationService: organizationService,
            premiumStatusStateService: premiumStatusStateService,
            timeProvider: timeProvider,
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

    /// `doesAccountHavePremium(userId:)` returns `true` while the account's reverse Premium trial
    /// is running and `false` once it ends.
    @Test
    func doesAccountHavePremium_premiumTrial() async {
        premiumStatusStateService.getPremiumTrialEndDateReturnValue = trialEndDate

        timeProvider.timeConfig = .mockTime(trialEndDate.addingTimeInterval(-1))
        #expect(await subject.doesAccountHavePremium(userId: "1"))
        #expect(await subject.doesActiveAccountHavePremium())

        timeProvider.timeConfig = .mockTime(trialEndDate)
        #expect(await !subject.doesAccountHavePremium(userId: "1"))
        #expect(await !subject.doesActiveAccountHavePremium())
    }

    /// `doesAccountHavePremium(userId:)` returns `false` for an account with a running reverse
    /// Premium trial as soon as the trial's feature flag is off.
    @Test
    func doesAccountHavePremium_premiumTrial_flagOff() async {
        premiumStatusStateService.getPremiumTrialEndDateReturnValue = trialEndDate
        #expect(await subject.doesAccountHavePremium(userId: "1"))

        configService.featureFlagsBool[.reversePremiumTrial] = false

        #expect(await !subject.doesAccountHavePremium(userId: "1"))
    }

    /// `doesAccountHavePremiumBeyondTrial(userId:)` returns `false` for an account whose only
    /// Premium access is a running reverse Premium trial.
    @Test
    func doesAccountHavePremiumBeyondTrial_premiumTrial() async {
        premiumStatusStateService.getPremiumTrialEndDateReturnValue = trialEndDate

        #expect(await !subject.doesAccountHavePremiumBeyondTrial(userId: "1"))
        #expect(await !subject.doesActiveAccountHavePremiumBeyondTrial())
    }

    /// `doesAccountHavePremiumBeyondTrial(userId:)` returns `true` for an account with Premium
    /// personally or from an organization.
    @Test(arguments: [(true, false), (false, true)])
    func doesAccountHavePremiumBeyondTrial_premium(personal: Bool, organization: Bool) async {
        premiumStatusStateService.getHasPremiumPersonallyReturnValue = personal
        organizationService.fetchAllOrganizationsUserIdResult = .success(
            [.fixture(enabled: true, usersGetPremium: organization)],
        )

        #expect(await subject.doesAccountHavePremiumBeyondTrial(userId: "1"))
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

    /// `premiumTrialState(userId:)` returns the running trial with the days left rounded up.
    @Test
    func premiumTrialState_active() async {
        premiumStatusStateService.getPremiumTrialEndDateReturnValue = trialEndDate

        let state = await subject.premiumTrialState(userId: "1")

        #expect(state == .active(daysLeft: 30, endDate: trialEndDate))
        #expect(premiumStatusStateService.getPremiumTrialEndDateReceivedUserId == "1")
    }

    /// `premiumTrialState(userId:)` returns the ended trial once the end date passes.
    @Test
    func premiumTrialState_ended() async {
        premiumStatusStateService.getPremiumTrialEndDateReturnValue = trialEndDate
        timeProvider.timeConfig = .mockTime(trialEndDate)

        let state = await subject.premiumTrialState(userId: nil)

        #expect(state == .ended(endDate: trialEndDate))
    }

    /// `premiumTrialState(userId:)` logs the error and returns no trial when the account's stored
    /// trial end date can't be read.
    @Test
    func premiumTrialState_error() async {
        premiumStatusStateService.getPremiumTrialEndDateThrowableError = StateServiceError.noActiveAccount

        let state = await subject.premiumTrialState(userId: nil)

        #expect(state == .noTrial)
        #expect(errorReporter.errors as? [StateServiceError] == [.noActiveAccount])
    }

    /// `premiumTrialState(userId:)` returns no trial while the trial's feature flag is off, without
    /// reading the account's stored trial end date.
    @Test
    func premiumTrialState_flagOff() async {
        configService.featureFlagsBool[.reversePremiumTrial] = false
        premiumStatusStateService.getPremiumTrialEndDateReturnValue = trialEndDate

        let state = await subject.premiumTrialState(userId: "1")

        #expect(state == .noTrial)
        #expect(!premiumStatusStateService.getPremiumTrialEndDateCalled)
    }

    /// `premiumTrialState(userId:)` returns no trial for an account without a trial end date.
    @Test
    func premiumTrialState_noTrial() async {
        let state = await subject.premiumTrialState(userId: "1")

        #expect(state == .noTrial)
    }

    /// `premiumTrialState(userId:)` returns no trial for an account with Premium personally.
    @Test
    func premiumTrialState_premiumPersonally() async {
        premiumStatusStateService.getHasPremiumPersonallyReturnValue = true
        premiumStatusStateService.getPremiumTrialEndDateReturnValue = trialEndDate

        let state = await subject.premiumTrialState(userId: "1")

        #expect(state == .noTrial)
    }
}
