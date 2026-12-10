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
    let stateService: MockStateService
    let subject: DefaultBillingService

    // MARK: Initialization

    init() {
        billingStateService = MockBillingStateService()
        billingStateService.getPremiumTrialStateReturnValue = .active(daysLeft: 30, endDate: endDate)
        billingStateService.getPremiumTrialWelcomeShownReturnValue = false
        configService = MockConfigService()
        configService.featureFlagsBool[.reversePremiumTrial] = true
        errorReporter = MockErrorReporter()
        stateService = MockStateService()
        stateService.doesActiveAccountHavePremiumBeyondTrialResult = false
        subject = DefaultBillingService(
            billingAPIService: MockBillingAPIService(),
            billingStateService: billingStateService,
            configService: configService,
            environmentService: MockEnvironmentService.withDefaults(),
            errorReporter: errorReporter,
            stateService: stateService,
            syncService: MockSyncService(),
            debounceInterval: .milliseconds(100),
        )
    }

    // MARK: premiumTrialLengthInDays

    /// `premiumTrialLengthInDays()` returns the days from the account's creation date to the
    /// trial's end date.
    @Test
    func premiumTrialLengthInDays() async {
        stateService.activeAccount = .fixture(profile: .fixture(creationDate: Date(year: 2026, month: 12, day: 19)))

        let result = await subject.premiumTrialLengthInDays()

        #expect(result == 14)
    }

    /// `premiumTrialLengthInDays()` returns the default length when the account's creation date
    /// isn't known.
    @Test
    func premiumTrialLengthInDays_noCreationDate() async {
        stateService.activeAccount = .fixture(profile: .fixture(creationDate: nil))

        let result = await subject.premiumTrialLengthInDays()

        #expect(result == 30)
    }

    /// `premiumTrialLengthInDays()` returns the default length when the trial isn't running.
    @Test
    func premiumTrialLengthInDays_noTrial() async {
        billingStateService.getPremiumTrialStateReturnValue = .noTrial
        stateService.activeAccount = .fixture(profile: .fixture(creationDate: Date(year: 2026, month: 12, day: 19)))

        let result = await subject.premiumTrialLengthInDays()

        #expect(result == 30)
    }

    // MARK: premiumTrialState

    /// `premiumTrialState()` returns the active account's trial state when the reverse Premium trial
    /// feature flag is on.
    @Test
    func premiumTrialState() async {
        let result = await subject.premiumTrialState()

        #expect(result == .active(daysLeft: 30, endDate: endDate))
        #expect(billingStateService.getPremiumTrialStateReceivedUserId == .some(nil))
    }

    /// `premiumTrialState()` logs the error and returns `.noTrial` when the state can't be read.
    @Test
    func premiumTrialState_error() async {
        billingStateService.getPremiumTrialStateThrowableError = StateServiceError.noActiveAccount

        let result = await subject.premiumTrialState()

        #expect(result == .noTrial)
        #expect(errorReporter.errors as? [StateServiceError] == [.noActiveAccount])
    }

    /// `premiumTrialState()` returns `.noTrial` when the reverse Premium trial feature flag is off.
    @Test
    func premiumTrialState_featureFlagOff() async {
        configService.featureFlagsBool[.reversePremiumTrial] = false

        let result = await subject.premiumTrialState()

        #expect(result == .noTrial)
        #expect(billingStateService.getPremiumTrialStateCallsCount == 0)
    }

    /// `premiumTrialState()` returns `.noTrial` for an account with Premium personally or from an
    /// organization.
    @Test
    func premiumTrialState_premiumBeyondTrial() async {
        stateService.doesActiveAccountHavePremiumBeyondTrialResult = true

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
        billingStateService.getPremiumTrialStateReturnValue = .active(daysLeft: daysLeft, endDate: endDate)

        let result = await subject.shouldShowPremiumTrialWelcome()

        #expect(result == expected)
    }

    /// `shouldShowPremiumTrialWelcome()` returns `false` once the trial has ended.
    @Test
    func shouldShowPremiumTrialWelcome_ended() async {
        billingStateService.getPremiumTrialStateReturnValue = .ended(endDate: endDate)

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
        billingStateService.getPremiumTrialStateReturnValue = .noTrial

        let result = await subject.shouldShowPremiumTrialWelcome()

        #expect(result == false)
    }

    /// `shouldShowPremiumTrialWelcome()` returns `false` for an account with Premium personally or
    /// from an organization.
    @Test
    func shouldShowPremiumTrialWelcome_premiumBeyondTrial() async {
        stateService.doesActiveAccountHavePremiumBeyondTrialResult = true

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
