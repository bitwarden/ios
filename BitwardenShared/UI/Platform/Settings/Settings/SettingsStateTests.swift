import XCTest

@testable import BitwardenShared

class SettingsStateTests: BitwardenTestCase {
    /// `accountSecurityBadgeValue` returns `nil` if no badge should be shown for the account security row.
    func test_accountSecurityBadgeValue_nil() {
        var subject = SettingsState(badgeState: .fixture())
        XCTAssertNil(subject.accountSecurityBadgeValue)

        subject = SettingsState(badgeState: .fixture(autofillSetupProgress: .complete))
        XCTAssertNil(subject.accountSecurityBadgeValue)

        subject = SettingsState(badgeState: .fixture(vaultUnlockSetupProgress: .complete))
        XCTAssertNil(subject.accountSecurityBadgeValue)
    }

    /// `accountSecurityBadgeValue` returns the badge value for the account security row if the
    /// vault unlock setup isn't complete.
    func test_accountSecurityBadgeValue_value() {
        var subject = SettingsState(badgeState: .fixture(vaultUnlockSetupProgress: .incomplete))
        XCTAssertEqual(subject.accountSecurityBadgeValue, "1")

        subject = SettingsState(badgeState: .fixture(badgeValue: "2", vaultUnlockSetupProgress: .setUpLater))
        XCTAssertEqual(subject.accountSecurityBadgeValue, "1")
    }

    /// `autofillBadgeValue` returns `nil` if no badge should be shown for the autofill row.
    func test_autofillBadgeValue_nil() {
        var subject = SettingsState(badgeState: .fixture())
        XCTAssertNil(subject.autofillBadgeValue)

        subject = SettingsState(badgeState: .fixture(autofillSetupProgress: .complete))
        XCTAssertNil(subject.autofillBadgeValue)

        subject = SettingsState(badgeState: .fixture(vaultUnlockSetupProgress: .complete))
        XCTAssertNil(subject.autofillBadgeValue)
    }

    /// `autofillBadgeValue` returns `nil` when the autofill off action card is enabled, even if the
    /// autofill setup isn't complete.
    func test_autofillBadgeValue_autofillOffActionCardEnabled() {
        var subject = SettingsState(badgeState: .fixture(autofillSetupProgress: .incomplete))
        subject.isAutofillOffActionCardEnabled = true
        XCTAssertNil(subject.autofillBadgeValue)
    }

    /// `autofillBadgeValue` returns the badge value for the autofill row if the autofill setup
    /// isn't complete.
    func test_autofillBadgeValue_value() {
        var subject = SettingsState(badgeState: .fixture(autofillSetupProgress: .incomplete))
        XCTAssertEqual(subject.autofillBadgeValue, "1")

        subject = SettingsState(badgeState: .fixture(autofillSetupProgress: .setUpLater, badgeValue: "2"))
        XCTAssertEqual(subject.autofillBadgeValue, "1")
    }

    /// `planBadgeValue` returns `nil` if the plan badge should not be shown.
    func test_planBadgeValue_nil() {
        let subject = SettingsState(showPlanBadge: false)
        XCTAssertNil(subject.planBadgeValue)
    }

    /// `planBadgeValue` returns the badge value for the plan row if the plan badge should be shown.
    func test_planBadgeValue_value() {
        let subject = SettingsState(showPlanBadge: true)
        XCTAssertEqual(subject.planBadgeValue, "1")
    }

    /// `vaultBadgeValue` returns `nil` if no badge should be shown for the vault row.
    func test_vaultBadgeValue_nil() {
        var subject = SettingsState(badgeState: .fixture())
        XCTAssertNil(subject.vaultBadgeValue)

        subject = SettingsState(badgeState: .fixture(importLoginsSetupProgress: .incomplete))
        XCTAssertNil(subject.vaultBadgeValue)

        subject = SettingsState(badgeState: .fixture(importLoginsSetupProgress: .complete))
        XCTAssertNil(subject.vaultBadgeValue)
    }

    /// `vaultBadgeValue` returns the badge value for the vault row if the user wants to import logins later.
    func test_vaultBadgeValue_value() {
        let subject = SettingsState(badgeState: .fixture(importLoginsSetupProgress: .setUpLater))
        XCTAssertEqual(subject.vaultBadgeValue, "1")
    }

    /// `planRowSubtitle` returns `nil` when no reverse Premium trial is running.
    func test_planRowSubtitle_nil() {
        XCTAssertNil(SettingsState().planRowSubtitle)
        XCTAssertNil(SettingsState(isInAppUpgradeAvailable: true).planRowSubtitle)
    }

    /// `planRowSubtitle` returns the days left in the reverse Premium trial, named as the trial
    /// where the row is titled for the plan.
    func test_planRowSubtitle_premiumTrial() {
        XCTAssertEqual(
            SettingsState(isInAppUpgradeAvailable: true, premiumTrialDaysLeft: 30).planRowSubtitle,
            "Premium trial · 30 days left",
        )
        XCTAssertEqual(
            SettingsState(isInAppUpgradeAvailable: true, premiumTrialDaysLeft: 1).planRowSubtitle,
            "Premium trial · 1 day left",
        )
        XCTAssertEqual(SettingsState(premiumTrialDaysLeft: 30).planRowSubtitle, "30 days left")
        XCTAssertEqual(SettingsState(premiumTrialDaysLeft: 1).planRowSubtitle, "1 day left")
    }

    /// `planRowSubtitle` returns that the trial ended while the user is being told so.
    func test_planRowSubtitle_premiumTrialEnded() {
        XCTAssertEqual(
            SettingsState(isInAppUpgradeAvailable: true, isPremiumTrialEnded: true).planRowSubtitle,
            "Trial ended · Free plan",
        )
        XCTAssertEqual(SettingsState(isPremiumTrialEnded: true).planRowSubtitle, "Trial ended · Free plan")
    }

    /// `planRowTitle` returns the trial title only while a reverse Premium trial is running, or the
    /// user is being told it ended, where Premium can't be purchased in the app.
    func test_planRowTitle() {
        XCTAssertEqual(SettingsState().planRowTitle, "Plan")
        XCTAssertEqual(SettingsState(isInAppUpgradeAvailable: true, premiumTrialDaysLeft: 30).planRowTitle, "Plan")
        XCTAssertEqual(SettingsState(premiumTrialDaysLeft: 30).planRowTitle, "Premium trial")
        XCTAssertEqual(SettingsState(isInAppUpgradeAvailable: true, isPremiumTrialEnded: true).planRowTitle, "Plan")
        XCTAssertEqual(SettingsState(isPremiumTrialEnded: true).planRowTitle, "Premium trial")
    }
}
