// swiftlint:disable:this file_name

import BitwardenKitMocks
import Foundation
import TestHelpers
import Testing

@testable import BitwardenShared
@testable import BitwardenSharedMocks

// MARK: - BillingServicePremiumTrialTests

/// Tests for the `BillingService` methods for showing the reverse Premium trial to the user.
///
@MainActor
struct BillingServicePremiumTrialTests {
    // MARK: Properties

    let billingStateService: MockBillingStateService
    let configService: MockConfigService
    let endDate = Date(year: 2027, month: 1, day: 2)
    let errorReporter: MockErrorReporter
    let premiumStatusService: MockPremiumStatusService
    let stateService: MockStateService
    let subject: DefaultBillingService

    // MARK: Initialization

    init() {
        billingStateService = MockBillingStateService()
        billingStateService.getPremiumTrialWelcomeShownReturnValue = false
        configService = MockConfigService()
        configService.featureFlagsBool[.reversePremiumTrial] = true
        errorReporter = MockErrorReporter()
        premiumStatusService = MockPremiumStatusService.withDefaults()
        premiumStatusService.premiumTrialStateReturnValue = .active(daysLeft: 30, endDate: endDate)
        stateService = MockStateService()
        premiumStatusService.doesAccountHavePremiumBeyondTrialReturnValue = false
        subject = DefaultBillingService(
            billingAPIService: MockBillingAPIService(),
            billingStateService: billingStateService,
            configService: configService,
            environmentService: MockEnvironmentService.withDefaults(),
            errorReporter: errorReporter,
            premiumStatusService: premiumStatusService,
            stateService: stateService,
            syncService: MockSyncService(),
            debounceInterval: .milliseconds(100),
        )
    }

    // MARK: premiumTrialLengthDays

    /// `premiumTrialLengthDays()` returns the days from the account's creation date to the
    /// trial's end date.
    @Test
    func premiumTrialLengthDays() async {
        stateService.activeAccount = .fixture(profile: .fixture(creationDate: Date(year: 2026, month: 12, day: 19)))

        let result = await subject.premiumTrialLengthDays()

        #expect(result == 14)
    }

    /// `premiumTrialLengthDays()` returns `nil` when the account's creation date isn't known.
    @Test
    func premiumTrialLengthDays_noCreationDate() async {
        stateService.activeAccount = .fixture(profile: .fixture(creationDate: nil))

        let result = await subject.premiumTrialLengthDays()

        #expect(result == nil)
    }

    /// `premiumTrialLengthDays()` returns `nil` when the trial isn't running.
    @Test
    func premiumTrialLengthDays_noTrial() async {
        premiumStatusService.premiumTrialStateReturnValue = .noTrial
        stateService.activeAccount = .fixture(profile: .fixture(creationDate: Date(year: 2026, month: 12, day: 19)))

        let result = await subject.premiumTrialLengthDays()

        #expect(result == nil)
    }

    // MARK: premiumTrialState

    /// `premiumTrialState()` returns the active account's trial state when the reverse Premium trial
    /// feature flag is on.
    @Test
    func premiumTrialState() async {
        let result = await subject.premiumTrialState()

        #expect(result == .active(daysLeft: 30, endDate: endDate))
    }

    /// `premiumTrialState()` returns `.noTrial` for an account with Premium personally or from an
    /// organization.
    @Test
    func premiumTrialState_premiumBeyondTrial() async {
        premiumStatusService.doesAccountHavePremiumBeyondTrialReturnValue = true

        let result = await subject.premiumTrialState()

        #expect(result == .noTrial)
    }

    // MARK: setPremiumTrialWelcomeShown

    /// `setPremiumTrialWelcomeShown()` records that the welcome has been shown to the active account.
    @Test
    func setPremiumTrialWelcomeShown() async {
        await subject.setPremiumTrialWelcomeShown()

        #expect(billingStateService.setPremiumTrialWelcomeShownReceivedArguments?.shown == true)
        #expect(billingStateService.setPremiumTrialWelcomeShownReceivedArguments?.userId == nil)
    }

    /// `setPremiumTrialWelcomeShown()` logs the error when the value can't be stored.
    @Test
    func setPremiumTrialWelcomeShown_error() async {
        billingStateService.setPremiumTrialWelcomeShownThrowableError = StateServiceError.noActiveAccount

        await subject.setPremiumTrialWelcomeShown()

        #expect(errorReporter.errors as? [StateServiceError] == [.noActiveAccount])
    }

    // MARK: shouldShowPremiumTrialWelcome

    /// `shouldShowPremiumTrialWelcome()` returns `true` only while the trial is running with more
    /// than five days left.
    @Test(arguments: [(30, true), (6, true), (5, false), (1, false)])
    func shouldShowPremiumTrialWelcome_daysLeft(daysLeft: Int, expected: Bool) async {
        premiumStatusService.premiumTrialStateReturnValue = .active(daysLeft: daysLeft, endDate: endDate)

        let result = await subject.shouldShowPremiumTrialWelcome()

        #expect(result == expected)
    }

    /// `shouldShowPremiumTrialWelcome()` returns `false` once the trial has ended.
    @Test
    func shouldShowPremiumTrialWelcome_ended() async {
        premiumStatusService.premiumTrialStateReturnValue = .ended(endDate: endDate)

        let result = await subject.shouldShowPremiumTrialWelcome()

        #expect(result == false)
    }

    /// `shouldShowPremiumTrialWelcome()` logs the error and returns `false` when the shown value
    /// can't be read.
    @Test
    func shouldShowPremiumTrialWelcome_error() async {
        billingStateService.getPremiumTrialWelcomeShownThrowableError = StateServiceError.noActiveAccount

        let result = await subject.shouldShowPremiumTrialWelcome()

        #expect(result == false)
        #expect(errorReporter.errors as? [StateServiceError] == [.noActiveAccount])
    }

    /// `shouldShowPremiumTrialWelcome()` returns `false` for an account without a trial.
    @Test
    func shouldShowPremiumTrialWelcome_noTrial() async {
        premiumStatusService.premiumTrialStateReturnValue = .noTrial

        let result = await subject.shouldShowPremiumTrialWelcome()

        #expect(result == false)
    }

    /// `shouldShowPremiumTrialWelcome()` returns `false` for an account with Premium personally or
    /// from an organization.
    @Test
    func shouldShowPremiumTrialWelcome_premiumBeyondTrial() async {
        premiumStatusService.doesAccountHavePremiumBeyondTrialReturnValue = true

        let result = await subject.shouldShowPremiumTrialWelcome()

        #expect(result == false)
    }

    /// `shouldShowPremiumTrialWelcome()` returns `false` once the welcome has been shown.
    @Test
    func shouldShowPremiumTrialWelcome_shown() async {
        billingStateService.getPremiumTrialWelcomeShownReturnValue = true

        let result = await subject.shouldShowPremiumTrialWelcome()

        #expect(result == false)
    }
}
