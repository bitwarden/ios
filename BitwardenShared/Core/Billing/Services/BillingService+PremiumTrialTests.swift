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
    let environmentService: MockEnvironmentService
    let errorReporter: MockErrorReporter
    let stateService: MockStateService
    let subject: DefaultBillingService
    let timeProvider: MockTimeProvider

    // MARK: Initialization

    init() {
        billingStateService = MockBillingStateService()
        billingStateService.getPremiumTrialStateReturnValue = .active(daysLeft: 30, endDate: endDate)
        billingStateService.getPremiumTrialEndAcknowledgedReturnValue = false
        billingStateService.getPremiumTrialLastDayAlertShownReturnValue = false
        billingStateService.getPremiumTrialWelcomeShownReturnValue = false
        configService = MockConfigService()
        configService.featureFlagsBool[.reversePremiumTrial] = true
        environmentService = MockEnvironmentService.withDefaults()
        environmentService.region = .unitedStates
        errorReporter = MockErrorReporter()
        stateService = MockStateService()
        stateService.doesActiveAccountHavePremiumBeyondTrialResult = false
        timeProvider = MockTimeProvider(.currentTime)
        subject = DefaultBillingService(
            billingAPIService: MockBillingAPIService(),
            billingStateService: billingStateService,
            configService: configService,
            environmentService: environmentService,
            errorReporter: errorReporter,
            stateService: stateService,
            syncService: MockSyncService(),
            timeProvider: timeProvider,
            debounceInterval: .milliseconds(100),
        )
    }

    // MARK: isPremiumTrialEndAcknowledged

    /// `isPremiumTrialEndAcknowledged()` returns whether the end of the trial has been acknowledged.
    @Test(arguments: [true, false])
    func isPremiumTrialEndAcknowledged(acknowledged: Bool) async {
        billingStateService.getPremiumTrialEndAcknowledgedReturnValue = acknowledged

        let result = await subject.isPremiumTrialEndAcknowledged()

        #expect(result == acknowledged)
    }

    /// `isPremiumTrialEndAcknowledged()` logs the error and returns `false` when the value can't
    /// be read.
    @Test
    func isPremiumTrialEndAcknowledged_error() async {
        billingStateService.getPremiumTrialEndAcknowledgedThrowableError = StateServiceError.noActiveAccount

        let result = await subject.isPremiumTrialEndAcknowledged()

        #expect(result == false)
        #expect(errorReporter.errors as? [StateServiceError] == [.noActiveAccount])
    }

    // MARK: isPremiumTrialEndedNoticeVisible

    /// `isPremiumTrialEndedNoticeVisible()` returns `true` for seven days after the trial ends.
    @Test
    func isPremiumTrialEndedNoticeVisible() async {
        billingStateService.getPremiumTrialStateReturnValue = .ended(endDate: endDate)
        timeProvider.timeConfig = .mockTime(Date(year: 2027, month: 1, day: 8, hour: 23))

        #expect(await subject.isPremiumTrialEndedNoticeVisible())
    }

    /// `isPremiumTrialEndedNoticeVisible()` returns `false` once the user has acknowledged that
    /// the trial has ended.
    @Test
    func isPremiumTrialEndedNoticeVisible_acknowledged() async {
        billingStateService.getPremiumTrialEndAcknowledgedReturnValue = true
        billingStateService.getPremiumTrialStateReturnValue = .ended(endDate: endDate)
        timeProvider.timeConfig = .mockTime(endDate)

        #expect(await !subject.isPremiumTrialEndedNoticeVisible())
    }

    /// `isPremiumTrialEndedNoticeVisible()` returns `false` seven days after the trial ends.
    @Test
    func isPremiumTrialEndedNoticeVisible_afterSevenDays() async {
        billingStateService.getPremiumTrialStateReturnValue = .ended(endDate: endDate)
        timeProvider.timeConfig = .mockTime(Date(year: 2027, month: 1, day: 9))

        #expect(await !subject.isPremiumTrialEndedNoticeVisible())
    }

    /// `isPremiumTrialEndedNoticeVisible()` returns `false` while the trial is running or when
    /// there is no trial.
    @Test(arguments: [PremiumTrialState.active(daysLeft: 1, endDate: Date(year: 2027, month: 1, day: 2)), .noTrial])
    func isPremiumTrialEndedNoticeVisible_notEnded(trialState: PremiumTrialState) async {
        billingStateService.getPremiumTrialStateReturnValue = trialState

        #expect(await !subject.isPremiumTrialEndedNoticeVisible())
    }

    /// `isPremiumTrialEndedNoticeVisible()` returns `false` on a self-hosted server.
    @Test
    func isPremiumTrialEndedNoticeVisible_selfHosted() async {
        billingStateService.getPremiumTrialStateReturnValue = .ended(endDate: endDate)
        environmentService.region = .selfHosted
        timeProvider.timeConfig = .mockTime(endDate)

        #expect(await !subject.isPremiumTrialEndedNoticeVisible())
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

    // MARK: setPremiumTrialEndAcknowledged

    /// `setPremiumTrialEndAcknowledged()` records that the active account acknowledged the end of
    /// the trial.
    @Test
    func setPremiumTrialEndAcknowledged() async {
        await subject.setPremiumTrialEndAcknowledged()

        #expect(billingStateService.setPremiumTrialEndAcknowledgedReceivedArguments?.acknowledged == true)
        #expect(billingStateService.setPremiumTrialEndAcknowledgedReceivedArguments?.userId == nil)
    }

    /// `setPremiumTrialEndAcknowledged()` logs the error when the value can't be stored.
    @Test
    func setPremiumTrialEndAcknowledged_error() async {
        billingStateService.setPremiumTrialEndAcknowledgedThrowableError = StateServiceError.noActiveAccount

        await subject.setPremiumTrialEndAcknowledged()

        #expect(errorReporter.errors as? [StateServiceError] == [.noActiveAccount])
    }

    // MARK: setPremiumTrialLastDayAlertShown

    /// `setPremiumTrialLastDayAlertShown()` records that the last day alert has been shown to the
    /// active account.
    @Test
    func setPremiumTrialLastDayAlertShown() async {
        await subject.setPremiumTrialLastDayAlertShown()

        #expect(billingStateService.setPremiumTrialLastDayAlertShownReceivedArguments?.shown == true)
        #expect(billingStateService.setPremiumTrialLastDayAlertShownReceivedArguments?.userId == nil)
    }

    /// `setPremiumTrialLastDayAlertShown()` logs the error when the value can't be stored.
    @Test
    func setPremiumTrialLastDayAlertShown_error() async {
        billingStateService.setPremiumTrialLastDayAlertShownThrowableError = StateServiceError.noActiveAccount

        await subject.setPremiumTrialLastDayAlertShown()

        #expect(errorReporter.errors as? [StateServiceError] == [.noActiveAccount])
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

    // MARK: shouldShowPremiumTrialLastDayAlert

    /// `shouldShowPremiumTrialLastDayAlert()` returns `true` only while the trial has one day left.
    @Test(arguments: [(1, true), (2, false), (30, false)])
    func shouldShowPremiumTrialLastDayAlert_daysLeft(daysLeft: Int, expected: Bool) async {
        billingStateService.getPremiumTrialStateReturnValue = .active(daysLeft: daysLeft, endDate: endDate)

        let result = await subject.shouldShowPremiumTrialLastDayAlert()

        #expect(result == expected)
    }

    /// `shouldShowPremiumTrialLastDayAlert()` returns `false` once the trial has ended.
    @Test
    func shouldShowPremiumTrialLastDayAlert_ended() async {
        billingStateService.getPremiumTrialStateReturnValue = .ended(endDate: endDate)

        let result = await subject.shouldShowPremiumTrialLastDayAlert()

        #expect(result == false)
    }

    /// `shouldShowPremiumTrialLastDayAlert()` logs the error and returns `false` when the shown
    /// value can't be read.
    @Test
    func shouldShowPremiumTrialLastDayAlert_error() async {
        billingStateService.getPremiumTrialStateReturnValue = .active(daysLeft: 1, endDate: endDate)
        billingStateService.getPremiumTrialLastDayAlertShownThrowableError = StateServiceError.noActiveAccount

        let result = await subject.shouldShowPremiumTrialLastDayAlert()

        #expect(result == false)
        #expect(errorReporter.errors as? [StateServiceError] == [.noActiveAccount])
    }

    /// `shouldShowPremiumTrialLastDayAlert()` returns `false` on a self-hosted server.
    @Test
    func shouldShowPremiumTrialLastDayAlert_selfHosted() async {
        billingStateService.getPremiumTrialStateReturnValue = .active(daysLeft: 1, endDate: endDate)
        environmentService.region = .selfHosted

        let result = await subject.shouldShowPremiumTrialLastDayAlert()

        #expect(result == false)
    }

    /// `shouldShowPremiumTrialLastDayAlert()` returns `false` once the alert has been shown.
    @Test
    func shouldShowPremiumTrialLastDayAlert_shown() async {
        billingStateService.getPremiumTrialStateReturnValue = .active(daysLeft: 1, endDate: endDate)
        billingStateService.getPremiumTrialLastDayAlertShownReturnValue = true

        let result = await subject.shouldShowPremiumTrialLastDayAlert()

        #expect(result == false)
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
