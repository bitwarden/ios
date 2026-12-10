// swiftlint:disable:this file_name

import BitwardenKit
import BitwardenKitMocks
import Foundation
import Testing

@testable import BitwardenShared
@testable import BitwardenSharedMocks

// MARK: - StateServiceBillingStateServiceTests

@MainActor
struct StateServiceBillingStateServiceTests { // swiftlint:disable:this type_body_length
    // MARK: Properties

    let appSettingsStore: MockAppSettingsStore
    let errorReporter: MockErrorReporter
    let timeProvider: MockTimeProvider
    let subject: DefaultStateService

    // MARK: Setup

    init() {
        appSettingsStore = MockAppSettingsStore()
        errorReporter = MockErrorReporter()
        timeProvider = MockTimeProvider(.currentTime)

        subject = DefaultStateService(
            appSettingsStore: appSettingsStore,
            dataStore: DataStore(errorReporter: MockErrorReporter(), storeType: .memory),
            errorReporter: errorReporter,
            keychainRepository: MockKeychainRepository(),
            timeProvider: timeProvider,
            userSessionKeychainRepository: MockUserSessionKeychainRepository(),
        )
    }

    // MARK: Plan Badge

    /// `getPlanBadgeDismissed(userId:)` returns whether the Plan badge has been dismissed.
    @Test
    func getPlanBadgeDismissed() async throws {
        await subject.addAccount(.fixture())
        var hasDismissedBadge = try await subject.getPlanBadgeDismissed(userId: nil)
        #expect(!hasDismissedBadge)

        appSettingsStore.planBadgeDismissedByUserId["1"] = true
        hasDismissedBadge = try await subject.getPlanBadgeDismissed(userId: nil)
        #expect(hasDismissedBadge)
    }

    /// `getPlanBadgeDismissed(userId:)` returns the value for the given user instead of the active account.
    @Test
    func getPlanBadgeDismissed_userId() async throws {
        await subject.addAccount(.fixture())
        appSettingsStore.planBadgeDismissedByUserId["2"] = true

        let hasDismissedBadge = try await subject.getPlanBadgeDismissed(userId: "2")

        #expect(hasDismissedBadge)
    }

    /// `getPlanBadgeDismissed(userId:)` throws errors if no user exists.
    @Test
    func getPlanBadgeDismissed_error() async {
        await #expect(throws: StateServiceError.noActiveAccount) {
            _ = try await subject.getPlanBadgeDismissed(userId: nil)
        }
    }

    /// `setPlanBadgeDismissed(_:userId:)` sets whether the Plan badge has been dismissed.
    @Test
    func setPlanBadgeDismissed() async throws {
        await subject.addAccount(.fixture())

        try await subject.setPlanBadgeDismissed(true, userId: nil)
        #expect(appSettingsStore.planBadgeDismissedByUserId["1"] == true)

        try await subject.setPlanBadgeDismissed(false, userId: nil)
        #expect(appSettingsStore.planBadgeDismissedByUserId["1"] == false)
    }

    /// `setPlanBadgeDismissed(_:userId:)` sets the value for the given user instead of the active account.
    @Test
    func setPlanBadgeDismissed_userId() async throws {
        await subject.addAccount(.fixture())

        try await subject.setPlanBadgeDismissed(true, userId: "2")

        #expect(appSettingsStore.planBadgeDismissedByUserId == ["2": true])
    }

    /// `setPlanBadgeDismissed(_:userId:)` throws errors if no user exists.
    @Test
    func setPlanBadgeDismissed_error() async {
        await #expect(throws: StateServiceError.noActiveAccount) {
            try await subject.setPlanBadgeDismissed(true, userId: nil)
        }
    }

    // MARK: Premium Trial

    /// `clearPremiumTrialEndDate(userId:)` clears the account's trial end date.
    @Test
    func clearPremiumTrialEndDate() async throws {
        await addPremiumTrialAccount(endDate: Date(year: 2027, month: 1, day: 2))

        await subject.clearPremiumTrialEndDate(userId: "1")

        #expect(appSettingsStore.state?.accounts["1"]?.profile.premiumTrialEndDate == nil)
        #expect(try await subject.getPremiumTrialState(userId: "1") == .noTrial)
    }

    /// `clearPremiumTrialEndDate(userId:)` leaves other accounts' trial end dates in place.
    @Test
    func clearPremiumTrialEndDate_otherAccount() async {
        let endDate = Date(year: 2027, month: 1, day: 2)
        await addPremiumTrialAccount(endDate: endDate, userId: "1")
        await addPremiumTrialAccount(endDate: endDate, userId: "2")

        await subject.clearPremiumTrialEndDate(userId: "1")

        #expect(appSettingsStore.state?.accounts["2"]?.profile.premiumTrialEndDate == endDate)
    }

    /// `doesAccountHavePremium(userId:)` returns `true` while the reverse Premium trial is running
    /// and `false` once it ends.
    @Test
    func doesAccountHavePremium_premiumTrial() async {
        let endDate = Date(year: 2027, month: 1, day: 2)
        await addPremiumTrialAccount(endDate: endDate)

        timeProvider.timeConfig = .mockTime(endDate.addingTimeInterval(-1))
        #expect(await subject.doesAccountHavePremium(userId: "1"))
        #expect(await subject.doesActiveAccountHavePremium())

        timeProvider.timeConfig = .mockTime(endDate)
        #expect(await !subject.doesAccountHavePremium(userId: "1"))
        #expect(await !subject.doesActiveAccountHavePremium())
    }

    /// `doesAccountHavePremiumBeyondTrial(userId:)` returns `false` for an account whose only
    /// Premium access is a running reverse Premium trial.
    @Test
    func doesAccountHavePremiumBeyondTrial_premiumTrial() async {
        let endDate = Date(year: 2027, month: 1, day: 2)
        await addPremiumTrialAccount(endDate: endDate)
        timeProvider.timeConfig = .mockTime(endDate.addingTimeInterval(-1))

        #expect(await !subject.doesAccountHavePremiumBeyondTrial(userId: "1"))
        #expect(await !subject.doesActiveAccountHavePremiumBeyondTrial())
    }

    /// `doesAccountHavePremiumBeyondTrial(userId:)` returns `true` for an account with Premium
    /// personally.
    @Test
    func doesAccountHavePremiumBeyondTrial_premiumPersonally() async {
        await subject.addAccount(.fixture(profile: .fixture(hasPremiumPersonally: true)))

        #expect(await subject.doesAccountHavePremiumBeyondTrial(userId: "1"))
        #expect(await subject.doesActiveAccountHavePremiumBeyondTrial())
    }

    /// `doesAccountHavePremiumBeyondTrial(userId:)` logs an error and returns `false` if the
    /// account doesn't exist.
    @Test
    func doesAccountHavePremiumBeyondTrial_error() async {
        #expect(await !subject.doesAccountHavePremiumBeyondTrial(userId: nil))
        #expect(errorReporter.errors as? [StateServiceError] == [.noActiveAccount])
    }

    /// `getPremiumTrialState(userId:)` returns the running trial with the days left rounded up.
    @Test
    func getPremiumTrialState_active() async throws {
        let endDate = Date(year: 2027, month: 1, day: 2)
        await addPremiumTrialAccount(endDate: endDate)
        timeProvider.timeConfig = .mockTime(Date(year: 2026, month: 12, day: 3, hour: 12))

        let state = try await subject.getPremiumTrialState(userId: nil)

        #expect(state == .active(daysLeft: 30, endDate: endDate))
    }

    /// `getPremiumTrialState(userId:)` returns the ended trial once the end date passes.
    @Test
    func getPremiumTrialState_ended() async throws {
        let endDate = Date(year: 2027, month: 1, day: 2)
        await addPremiumTrialAccount(endDate: endDate)
        timeProvider.timeConfig = .mockTime(endDate)

        let state = try await subject.getPremiumTrialState(userId: nil)

        #expect(state == .ended(endDate: endDate))
    }

    /// `getPremiumTrialState(userId:)` throws errors if no user exists.
    @Test
    func getPremiumTrialState_error() async {
        await #expect(throws: StateServiceError.noActiveAccount) {
            _ = try await subject.getPremiumTrialState(userId: nil)
        }
    }

    /// `getPremiumTrialState(userId:)` returns no trial for an account without a trial end date.
    @Test
    func getPremiumTrialState_noTrial() async throws {
        await addPremiumTrialAccount(endDate: nil)

        let state = try await subject.getPremiumTrialState(userId: nil)

        #expect(state == .noTrial)
    }

    /// `getPremiumTrialState(userId:)` returns no trial for an account with Premium personally.
    @Test
    func getPremiumTrialState_premiumPersonally() async throws {
        let endDate = Date(year: 2027, month: 1, day: 2)
        await addPremiumTrialAccount(endDate: endDate, hasPremiumPersonally: true)
        timeProvider.timeConfig = .mockTime(endDate.addingTimeInterval(-1))

        let state = try await subject.getPremiumTrialState(userId: nil)

        #expect(state == .noTrial)
    }

    /// `getPremiumTrialState(userId:)` returns the trial of the given user instead of the active
    /// account.
    @Test
    func getPremiumTrialState_userId() async throws {
        let endDate = Date(year: 2027, month: 1, day: 2)
        await addPremiumTrialAccount(endDate: endDate, userId: "2")
        await addPremiumTrialAccount(endDate: nil, userId: "1")
        timeProvider.timeConfig = .mockTime(endDate.addingTimeInterval(-1))

        #expect(try await subject.getPremiumTrialState(userId: nil) == .noTrial)
        #expect(try await subject.getPremiumTrialState(userId: "2") == .active(daysLeft: 1, endDate: endDate))
    }

    /// `getPremiumTrialEndAcknowledged(userId:)` returns whether the end of the trial has been acknowledged.
    @Test
    func getPremiumTrialEndAcknowledged() async throws {
        await subject.addAccount(.fixture())
        var acknowledged = try await subject.getPremiumTrialEndAcknowledged(userId: nil)
        #expect(!acknowledged)

        appSettingsStore.premiumTrialEndAcknowledgedByUserId["1"] = true
        acknowledged = try await subject.getPremiumTrialEndAcknowledged(userId: nil)
        #expect(acknowledged)
    }

    /// `getPremiumTrialEndAcknowledged(userId:)` throws errors if no user exists.
    @Test
    func getPremiumTrialEndAcknowledged_error() async {
        await #expect(throws: StateServiceError.noActiveAccount) {
            _ = try await subject.getPremiumTrialEndAcknowledged(userId: nil)
        }
    }

    /// `getPremiumTrialEndAcknowledged(userId:)` returns the value for the given user instead of the
    /// active account.
    @Test
    func getPremiumTrialEndAcknowledged_userId() async throws {
        await subject.addAccount(.fixture())
        appSettingsStore.premiumTrialEndAcknowledgedByUserId["2"] = true

        let acknowledged = try await subject.getPremiumTrialEndAcknowledged(userId: "2")

        #expect(acknowledged)
    }

    /// `setPremiumTrialEndAcknowledged(_:userId:)` sets whether the end of the trial has been acknowledged.
    @Test
    func setPremiumTrialEndAcknowledged() async throws {
        await subject.addAccount(.fixture())

        try await subject.setPremiumTrialEndAcknowledged(true, userId: nil)

        #expect(appSettingsStore.premiumTrialEndAcknowledgedByUserId == ["1": true])
    }

    /// `setPremiumTrialEndAcknowledged(_:userId:)` throws errors if no user exists.
    @Test
    func setPremiumTrialEndAcknowledged_error() async {
        await #expect(throws: StateServiceError.noActiveAccount) {
            try await subject.setPremiumTrialEndAcknowledged(true, userId: nil)
        }
    }

    /// `getPremiumTrialLastDayAlertShown(userId:)` returns whether the last day alert has been shown.
    @Test
    func getPremiumTrialLastDayAlertShown() async throws {
        await subject.addAccount(.fixture())
        var shown = try await subject.getPremiumTrialLastDayAlertShown(userId: nil)
        #expect(!shown)

        appSettingsStore.premiumTrialLastDayAlertShownByUserId["1"] = true
        shown = try await subject.getPremiumTrialLastDayAlertShown(userId: nil)
        #expect(shown)
    }

    /// `getPremiumTrialLastDayAlertShown(userId:)` throws errors if no user exists.
    @Test
    func getPremiumTrialLastDayAlertShown_error() async {
        await #expect(throws: StateServiceError.noActiveAccount) {
            _ = try await subject.getPremiumTrialLastDayAlertShown(userId: nil)
        }
    }

    /// `getPremiumTrialLastDayAlertShown(userId:)` returns the value for the given user instead of the
    /// active account.
    @Test
    func getPremiumTrialLastDayAlertShown_userId() async throws {
        await subject.addAccount(.fixture())
        appSettingsStore.premiumTrialLastDayAlertShownByUserId["2"] = true

        let shown = try await subject.getPremiumTrialLastDayAlertShown(userId: "2")

        #expect(shown)
    }

    /// `setPremiumTrialLastDayAlertShown(_:userId:)` sets whether the last day alert has been shown.
    @Test
    func setPremiumTrialLastDayAlertShown() async throws {
        await subject.addAccount(.fixture())

        try await subject.setPremiumTrialLastDayAlertShown(true, userId: nil)

        #expect(appSettingsStore.premiumTrialLastDayAlertShownByUserId == ["1": true])
    }

    /// `setPremiumTrialLastDayAlertShown(_:userId:)` throws errors if no user exists.
    @Test
    func setPremiumTrialLastDayAlertShown_error() async {
        await #expect(throws: StateServiceError.noActiveAccount) {
            try await subject.setPremiumTrialLastDayAlertShown(true, userId: nil)
        }
    }

    /// `getPremiumTrialWelcomeShown(userId:)` returns whether the welcome has been shown.
    @Test
    func getPremiumTrialWelcomeShown() async throws {
        await subject.addAccount(.fixture())
        var shown = try await subject.getPremiumTrialWelcomeShown(userId: nil)
        #expect(!shown)

        appSettingsStore.premiumTrialWelcomeShownByUserId["1"] = true
        shown = try await subject.getPremiumTrialWelcomeShown(userId: nil)
        #expect(shown)
    }

    /// `getPremiumTrialWelcomeShown(userId:)` throws errors if no user exists.
    @Test
    func getPremiumTrialWelcomeShown_error() async {
        await #expect(throws: StateServiceError.noActiveAccount) {
            _ = try await subject.getPremiumTrialWelcomeShown(userId: nil)
        }
    }

    /// `getPremiumTrialWelcomeShown(userId:)` returns the value for the given user instead of the
    /// active account.
    @Test
    func getPremiumTrialWelcomeShown_userId() async throws {
        await subject.addAccount(.fixture())
        appSettingsStore.premiumTrialWelcomeShownByUserId["2"] = true

        let shown = try await subject.getPremiumTrialWelcomeShown(userId: "2")

        #expect(shown)
    }

    /// `setPremiumTrialWelcomeShown(_:userId:)` sets whether the welcome has been shown.
    @Test
    func setPremiumTrialWelcomeShown() async throws {
        await subject.addAccount(.fixture())

        try await subject.setPremiumTrialWelcomeShown(true, userId: nil)

        #expect(appSettingsStore.premiumTrialWelcomeShownByUserId == ["1": true])
    }

    /// `setPremiumTrialWelcomeShown(_:userId:)` throws errors if no user exists.
    @Test
    func setPremiumTrialWelcomeShown_error() async {
        await #expect(throws: StateServiceError.noActiveAccount) {
            try await subject.setPremiumTrialWelcomeShown(true, userId: nil)
        }
    }

    // MARK: Premium Upgrade Banner

    /// `getPremiumUpgradeBannerDismissed(userId:)` returns whether the Premium upgrade banner has
    /// been dismissed.
    @Test
    func getPremiumUpgradeBannerDismissed() async throws {
        await subject.addAccount(.fixture())
        var hasDismissedBanner = try await subject.getPremiumUpgradeBannerDismissed(userId: nil)
        #expect(!hasDismissedBanner)

        appSettingsStore.premiumUpgradeBannerDismissedByUserId["1"] = true
        hasDismissedBanner = try await subject.getPremiumUpgradeBannerDismissed(userId: nil)
        #expect(hasDismissedBanner)
    }

    /// `getPremiumUpgradeBannerDismissed(userId:)` throws errors if no user exists.
    @Test
    func getPremiumUpgradeBannerDismissed_error() async {
        await #expect(throws: StateServiceError.noActiveAccount) {
            _ = try await subject.getPremiumUpgradeBannerDismissed(userId: nil)
        }
    }

    /// `setPremiumUpgradeBannerDismissed(_:userId:)` sets whether the Premium upgrade banner has
    /// been dismissed.
    @Test
    func setPremiumUpgradeBannerDismissed() async throws {
        await subject.addAccount(.fixture())

        try await subject.setPremiumUpgradeBannerDismissed(true, userId: nil)
        #expect(appSettingsStore.premiumUpgradeBannerDismissedByUserId["1"] == true)

        try await subject.setPremiumUpgradeBannerDismissed(false, userId: nil)
        #expect(appSettingsStore.premiumUpgradeBannerDismissedByUserId["1"] == false)
    }

    /// `setPremiumUpgradeBannerDismissed(_:userId:)` throws errors if no user exists.
    @Test
    func setPremiumUpgradeBannerDismissed_error() async {
        await #expect(throws: StateServiceError.noActiveAccount) {
            try await subject.setPremiumUpgradeBannerDismissed(true, userId: nil)
        }
    }

    // MARK: Premium Upgrade Eligibility

    /// `isPremiumUpgradeEligible()` returns `true` when user is free and account is 7+ days old.
    @Test
    func isPremiumUpgradeEligible_true() async {
        let fixedDate = Date(timeIntervalSince1970: 1_000_000_000)
        timeProvider.timeConfig = .mockTime(fixedDate)
        let creationDate = fixedDate.addingTimeInterval(-Constants.premiumUpgradeBannerAccountAge - 1)
        await subject.addAccount(.fixture(profile: .fixture(
            creationDate: creationDate,
            hasPremiumPersonally: false,
        )))

        let isEligible = await subject.isPremiumUpgradeEligible()
        #expect(isEligible)
    }

    /// `isPremiumUpgradeEligible()` returns `false` when user has Premium.
    @Test
    func isPremiumUpgradeEligible_hasPremium() async {
        let fixedDate = Date(timeIntervalSince1970: 1_000_000_000)
        timeProvider.timeConfig = .mockTime(fixedDate)
        let creationDate = fixedDate.addingTimeInterval(-Constants.premiumUpgradeBannerAccountAge - 1)
        await subject.addAccount(.fixture(profile: .fixture(
            creationDate: creationDate,
            hasPremiumPersonally: true,
        )))

        let isEligible = await subject.isPremiumUpgradeEligible()
        #expect(!isEligible)
    }

    /// `isPremiumUpgradeEligible()` returns `true` for a reverse Premium trial user.
    @Test
    func isPremiumUpgradeEligible_premiumTrial() async {
        let fixedDate = Date(timeIntervalSince1970: 1_000_000_000)
        timeProvider.timeConfig = .mockTime(fixedDate)
        await addPremiumTrialAccount(
            creationDate: fixedDate.addingTimeInterval(-Constants.premiumUpgradeBannerAccountAge - 1),
            endDate: fixedDate.addingTimeInterval(1),
        )

        let isEligible = await subject.isPremiumUpgradeEligible()
        #expect(isEligible)
    }

    /// `isPremiumUpgradeEligible()` returns `true` even when the banner has been dismissed,
    /// since dismissal is a separate concern checked via `getPremiumUpgradeBannerDismissed(userId:)`.
    @Test
    func isPremiumUpgradeEligible_bannerDismissedDoesNotAffectEligibility() async {
        let fixedDate = Date(timeIntervalSince1970: 1_000_000_000)
        timeProvider.timeConfig = .mockTime(fixedDate)
        let creationDate = fixedDate.addingTimeInterval(-Constants.premiumUpgradeBannerAccountAge - 1)
        await subject.addAccount(.fixture(profile: .fixture(
            creationDate: creationDate,
            hasPremiumPersonally: false,
        )))
        appSettingsStore.premiumUpgradeBannerDismissedByUserId["1"] = true

        let isEligible = await subject.isPremiumUpgradeEligible()
        #expect(isEligible)
    }

    /// `isPremiumUpgradeEligible()` returns `false` when account is less than 7 days old.
    @Test
    func isPremiumUpgradeEligible_accountTooNew() async {
        let fixedDate = Date(timeIntervalSince1970: 1_000_000_000)
        timeProvider.timeConfig = .mockTime(fixedDate)
        let creationDate = fixedDate.addingTimeInterval(-Constants.premiumUpgradeBannerAccountAge + 1)
        await subject.addAccount(.fixture(profile: .fixture(
            creationDate: creationDate,
            hasPremiumPersonally: false,
        )))

        let isEligible = await subject.isPremiumUpgradeEligible()
        #expect(!isEligible)
    }

    /// `isPremiumUpgradeEligible()` returns `false` when account has no creation date.
    @Test
    func isPremiumUpgradeEligible_noCreationDate() async {
        await subject.addAccount(.fixture(profile: .fixture(
            creationDate: nil,
            hasPremiumPersonally: false,
        )))

        let isEligible = await subject.isPremiumUpgradeEligible()
        #expect(!isEligible)
    }

    // MARK: Premium Upgrade Pending

    /// `getPremiumUpgradePending()` returns `false` when no value has been set.
    @Test
    func getPremiumUpgradePending_defaultsFalse() async throws {
        await subject.addAccount(.fixture())

        let result = try await subject.getPremiumUpgradePending()
        #expect(!result)
    }

    /// `getPremiumUpgradePending()` returns the stored value for the active account.
    @Test
    func getPremiumUpgradePending_storedValue() async throws {
        await subject.addAccount(.fixture())
        appSettingsStore.premiumUpgradePendingByUserId["1"] = true

        let result = try await subject.getPremiumUpgradePending()
        #expect(result)
    }

    /// `getPremiumUpgradePending()` throws when there is no active account.
    @Test
    func getPremiumUpgradePending_noActiveAccount() async {
        await #expect(throws: StateServiceError.noActiveAccount) {
            _ = try await subject.getPremiumUpgradePending()
        }
    }

    /// `setPremiumUpgradePending(_:)` persists the value for the active account.
    @Test
    func setPremiumUpgradePending() async throws {
        await subject.addAccount(.fixture())

        try await subject.setPremiumUpgradePending(true)
        #expect(appSettingsStore.premiumUpgradePendingByUserId["1"] == true)

        try await subject.setPremiumUpgradePending(false)
        #expect(appSettingsStore.premiumUpgradePendingByUserId["1"] == false)
    }

    /// `setPremiumUpgradePending(_:)` throws errors if no user exists.
    @Test
    func setPremiumUpgradePending_error() async {
        await #expect(throws: StateServiceError.noActiveAccount) {
            try await subject.setPremiumUpgradePending(true)
        }
    }

    /// `getPremiumUpgradePending(userId:)` and `setPremiumUpgradePending(_:userId:)` operate on the
    /// given account regardless of which account is currently active.
    @Test
    func premiumUpgradePending_explicitUserId_notActiveAccount() async throws {
        await subject.addAccount(.fixture(profile: .fixture(userId: "1")))
        await subject.addAccount(.fixture(profile: .fixture(userId: "2")))
        try await subject.setActiveAccount(userId: "1")

        try await subject.setPremiumUpgradePending(true, userId: "2")

        let activeAccountPending = try await subject.getPremiumUpgradePending()
        let otherAccountPending = try await subject.getPremiumUpgradePending(userId: "2")
        #expect(!activeAccountPending)
        #expect(otherAccountPending)
    }

    // MARK: Previous Personal Premium

    /// `getPreviousPersonalPremium(userId:)` returns the stored value for the active account.
    @Test(arguments: [nil, false, true] as [Bool?])
    func getPreviousPersonalPremium(storedValue: Bool?) async throws {
        await subject.addAccount(.fixture())
        appSettingsStore.previousPersonalPremiumByUserId["1"] = storedValue

        let result = try await subject.getPreviousPersonalPremium(userId: nil)

        #expect(result == storedValue)
    }

    /// `getPreviousPersonalPremium(userId:)` throws when there is no active account.
    @Test
    func getPreviousPersonalPremium_noActiveAccount() async {
        await #expect(throws: StateServiceError.noActiveAccount) {
            _ = try await subject.getPreviousPersonalPremium(userId: nil)
        }
    }

    /// `setPreviousPersonalPremium(_:userId:)` persists the value for the active account, and
    /// clears it when given `nil`.
    @Test
    func setPreviousPersonalPremium() async throws {
        await subject.addAccount(.fixture())

        try await subject.setPreviousPersonalPremium(true, userId: nil)
        #expect(appSettingsStore.previousPersonalPremiumByUserId["1"] == true)

        try await subject.setPreviousPersonalPremium(false, userId: nil)
        #expect(appSettingsStore.previousPersonalPremiumByUserId["1"] == false)

        try await subject.setPreviousPersonalPremium(nil, userId: nil)
        #expect(appSettingsStore.previousPersonalPremiumByUserId["1"] == nil)
    }

    // MARK: Subscription

    /// `getHasPersonalSubscription(userId:)` returns the stored value for the active account,
    /// which is `nil` when no value has been stored.
    @Test(arguments: [nil, false, true] as [Bool?])
    func getHasPersonalSubscription(storedValue: Bool?) async throws {
        await subject.addAccount(.fixture())
        appSettingsStore.hasPersonalSubscriptionByUserId["1"] = storedValue

        let result = try await subject.getHasPersonalSubscription(userId: nil)

        #expect(result == storedValue)
    }

    /// `getHasPersonalSubscription(userId:)` throws when there is no active account.
    @Test
    func getHasPersonalSubscription_noActiveAccount() async {
        await #expect(throws: StateServiceError.noActiveAccount) {
            _ = try await subject.getHasPersonalSubscription(userId: nil)
        }
    }

    /// `getHasPersonalSubscription(userId:)` and `setHasPersonalSubscription(_:userId:)` operate on
    /// the given account regardless of which account is currently active.
    @Test
    func hasPersonalSubscription_explicitUserId_notActiveAccount() async throws {
        await subject.addAccount(.fixture(profile: .fixture(userId: "1")))
        await subject.addAccount(.fixture(profile: .fixture(userId: "2")))
        try await subject.setActiveAccount(userId: "1")

        try await subject.setHasPersonalSubscription(true, userId: "2")

        let activeAccountValue = try await subject.getHasPersonalSubscription()
        let otherAccountValue = try await subject.getHasPersonalSubscription(userId: "2")
        #expect(activeAccountValue == nil)
        #expect(otherAccountValue == true)
    }

    /// `setHasPersonalSubscription(_:userId:)` persists the value for the active account.
    @Test
    func setHasPersonalSubscription() async throws {
        await subject.addAccount(.fixture())

        try await subject.setHasPersonalSubscription(true, userId: nil)
        #expect(appSettingsStore.hasPersonalSubscriptionByUserId["1"] == true)

        try await subject.setHasPersonalSubscription(false, userId: nil)
        #expect(appSettingsStore.hasPersonalSubscriptionByUserId["1"] == false)
    }

    /// `setHasPersonalSubscription(_:userId:)` throws errors if no user exists.
    @Test
    func setHasPersonalSubscription_error() async {
        await #expect(throws: StateServiceError.noActiveAccount) {
            try await subject.setHasPersonalSubscription(true, userId: nil)
        }
    }

    // MARK: Subscription Attention Card

    /// `getSubscriptionAttentionCardVisible()` returns `false` when no value has been set.
    @Test
    func getSubscriptionAttentionCardVisible_defaultsFalse() async throws {
        await subject.addAccount(.fixture())

        let result = try await subject.getSubscriptionAttentionCardVisible()
        #expect(!result)
    }

    /// `getSubscriptionAttentionCardVisible()` returns `true` after `setSubscriptionAttentionCardVisible(true)`.
    @Test
    func getSubscriptionAttentionCardVisible_true() async throws {
        await subject.addAccount(.fixture())
        try await subject.setSubscriptionAttentionCardVisible(true)

        let result = try await subject.getSubscriptionAttentionCardVisible()
        #expect(result)
    }

    /// `getSubscriptionAttentionCardVisible()` returns `false` after `setSubscriptionAttentionCardVisible(false)`.
    @Test
    func getSubscriptionAttentionCardVisible_false() async throws {
        await subject.addAccount(.fixture())
        try await subject.setSubscriptionAttentionCardVisible(false)

        let result = try await subject.getSubscriptionAttentionCardVisible()
        #expect(!result)
    }

    // MARK: Upgraded to Premium Card

    /// `getUpgradedToPremiumActionCardVisible()` returns `false` when no value has been set.
    @Test
    func getUpgradedToPremiumActionCardVisible_defaultsFalse() async throws {
        await subject.addAccount(.fixture())
        let result = try await subject.getUpgradedToPremiumActionCardVisible()
        #expect(!result)
    }

    /// `getUpgradedToPremiumActionCardVisible()` returns the stored value for the active account.
    @Test
    func getUpgradedToPremiumActionCardVisible_storedValue() async throws {
        await subject.addAccount(.fixture())
        appSettingsStore.upgradedToPremiumCardVisibleByUserId["1"] = true

        let result = try await subject.getUpgradedToPremiumActionCardVisible()
        #expect(result)
    }

    /// `getUpgradedToPremiumActionCardVisible()` throws when there is no active account.
    @Test
    func getUpgradedToPremiumActionCardVisible_noActiveAccount() async {
        await #expect(throws: StateServiceError.noActiveAccount) {
            _ = try await subject.getUpgradedToPremiumActionCardVisible()
        }
    }

    /// `setUpgradedToPremiumActionCardVisible(_:)` persists the value for the active account.
    @Test
    func setUpgradedToPremiumActionCardVisible() async throws {
        await subject.addAccount(.fixture())

        try await subject.setUpgradedToPremiumActionCardVisible(true)
        #expect(appSettingsStore.upgradedToPremiumCardVisibleByUserId["1"] == true)

        try await subject.setUpgradedToPremiumActionCardVisible(false)
        #expect(appSettingsStore.upgradedToPremiumCardVisibleByUserId["1"] == false)
    }

    /// `setUpgradedToPremiumActionCardVisible(_:)` throws errors if no user exists.
    @Test
    func setUpgradedToPremiumActionCardVisible_error() async {
        await #expect(throws: StateServiceError.noActiveAccount) {
            try await subject.setUpgradedToPremiumActionCardVisible(true)
        }
    }

    /// `getUpgradedToPremiumActionCardVisible(userId:)` and
    /// `setUpgradedToPremiumActionCardVisible(_:userId:)` operate on the given account regardless
    /// of which account is currently active.
    @Test
    func upgradedToPremiumActionCardVisible_explicitUserId_notActiveAccount() async throws {
        await subject.addAccount(.fixture(profile: .fixture(userId: "1")))
        await subject.addAccount(.fixture(profile: .fixture(userId: "2")))
        try await subject.setActiveAccount(userId: "1")

        try await subject.setUpgradedToPremiumActionCardVisible(true, userId: "2")

        let activeAccountVisible = try await subject.getUpgradedToPremiumActionCardVisible()
        let otherAccountVisible = try await subject.getUpgradedToPremiumActionCardVisible(userId: "2")
        #expect(!activeAccountVisible)
        #expect(otherAccountVisible)
    }

    // MARK: Private

    /// Adds an account with a reverse Premium trial.
    ///
    /// - Parameters:
    ///   - creationDate: The date the account was created.
    ///   - endDate: The date the trial ends, or `nil` for an account without a trial.
    ///   - hasPremiumPersonally: Whether the account has Premium personally.
    ///   - userId: The account's user ID.
    ///
    private func addPremiumTrialAccount(
        creationDate: Date? = nil,
        endDate: Date?,
        hasPremiumPersonally: Bool = false,
        userId: String = "1",
    ) async {
        await subject.addAccount(.fixture(profile: .fixture(
            creationDate: creationDate,
            hasPremiumPersonally: hasPremiumPersonally,
            premiumTrialEndDate: endDate,
            userId: userId,
        )))
    }
} // swiftlint:disable:this file_length
