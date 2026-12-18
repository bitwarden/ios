// swiftlint:disable:this file_name

import BitwardenKit
import BitwardenResources
import XCTest

@testable import BitwardenShared

// MARK: - AlertBillingTests

class AlertBillingTests: BitwardenTestCase {
    // MARK: Tests

    /// `paymentNotReceivedYet(tryAgainHandler:)` builds an `Alert` with the correct title, message, and actions.
    func test_paymentNotReceivedYet() {
        let subject = Alert.paymentNotReceivedYet {}

        XCTAssertEqual(subject.title, Localizations.paymentNotReceivedYet)
        XCTAssertEqual(subject.message, Localizations.returnToStripeInYourBrowserToFinishYourUpgradeDescriptionLong)
        XCTAssertEqual(subject.preferredStyle, .alert)
        XCTAssertEqual(subject.alertActions.count, 2)

        let closeAction = subject.alertActions[0]
        XCTAssertEqual(closeAction.title, Localizations.close)
        XCTAssertEqual(closeAction.style, .cancel)

        let tryAgainAction = subject.alertActions[1]
        XCTAssertEqual(tryAgainAction.title, Localizations.tryAgain)
        XCTAssertEqual(tryAgainAction.style, .default)
    }

    /// `premiumTrialFreePlan(isInAppUpgradeAvailable:gotItHandler:)` builds an `Alert` with the
    /// correct title, message, and action where Premium can be purchased in the app.
    func test_premiumTrialFreePlan_inAppUpgradeAvailable() {
        let subject = Alert.premiumTrialFreePlan(isInAppUpgradeAvailable: true) {}

        XCTAssertEqual(subject.title, Localizations.youreOnAFreePlanNow)
        XCTAssertEqual(
            subject.message,
            "Nothing was deleted. Your Premium data is just paused. Upgrade anytime to pick up where you left off."
                + "\n\nTo upgrade, go to Settings and select Plan.",
        )
        XCTAssertEqual(subject.alertActions.count, 1)
        XCTAssertEqual(subject.alertActions[0].title, Localizations.gotIt)
        XCTAssertEqual(subject.alertActions[0].style, .default)
    }

    /// `premiumTrialFreePlan(isInAppUpgradeAvailable:gotItHandler:)` builds an `Alert` with the
    /// web app message where Premium can't be purchased in the app.
    func test_premiumTrialFreePlan_inAppUpgradeNotAvailable() {
        let subject = Alert.premiumTrialFreePlan(isInAppUpgradeAvailable: false) {}

        XCTAssertEqual(subject.title, Localizations.youreOnAFreePlanNow)
        XCTAssertEqual(subject.message, Localizations.nothingWasDeletedUpgradeInTheBitwardenWebAppDescriptionLong)
        XCTAssertEqual(subject.alertActions.count, 1)
        XCTAssertEqual(subject.alertActions[0].title, Localizations.gotIt)
    }

    /// `premiumTrialLastDay(daysLeft:monthlyPrice:keepPremiumHandler:)` builds an `Alert` with the
    /// correct title, message, and actions.
    func test_premiumTrialLastDay() {
        let subject = Alert.premiumTrialLastDay(daysLeft: 1, monthlyPrice: "$1.65") {}

        XCTAssertEqual(subject.title, "Your Premium trial ends in 1 day")
        XCTAssertEqual(
            subject.message,
            Localizations.upgradeNowToKeepUsingThePremiumFeaturesDescriptionLong
                + "\n\n$1.65 / month, cancel anytime.",
        )
        XCTAssertEqual(subject.alertActions.count, 2)
        XCTAssertEqual(subject.alertActions[0].title, Localizations.notNow)
        XCTAssertEqual(subject.alertActions[0].style, .cancel)
        XCTAssertEqual(subject.alertActions[1].title, Localizations.keepPremium)
        XCTAssertEqual(subject.alertActions[1].style, .default)
    }

    /// `premiumTrialLastDay(daysLeft:monthlyPrice:keepPremiumHandler:)` leaves the price out of
    /// the message when it isn't known.
    func test_premiumTrialLastDay_noPrice() {
        let subject = Alert.premiumTrialLastDay(daysLeft: 1, monthlyPrice: nil) {}

        XCTAssertEqual(subject.message, Localizations.upgradeNowToKeepUsingThePremiumFeaturesDescriptionLong)
    }

    /// `premiumTrialLastDayWebUpgrade(daysLeft:)` builds an `Alert` with the correct title,
    /// message, and action.
    func test_premiumTrialLastDayWebUpgrade() {
        let subject = Alert.premiumTrialLastDayWebUpgrade(daysLeft: 1)

        XCTAssertEqual(subject.title, "Your Premium trial ends in 1 day")
        XCTAssertEqual(subject.message, Localizations.whenYourTrialEndsYoullSwitchToTheFreePlanDescriptionLong)
        XCTAssertEqual(subject.alertActions.count, 1)
        XCTAssertEqual(subject.alertActions[0].title, Localizations.gotIt)
    }

    /// `secureCheckoutDidntLoad(tryAgainHandler:)` builds an `Alert` with the correct title, message, and actions.
    func test_secureCheckoutDidntLoad() {
        let subject = Alert.secureCheckoutDidntLoad {}

        XCTAssertEqual(subject.title, Localizations.secureCheckoutDidntLoad)
        XCTAssertEqual(subject.message, Localizations.weHadTroubleOpeningThePaymentPageDescriptionLong)
        XCTAssertEqual(subject.preferredStyle, .alert)
        XCTAssertEqual(subject.alertActions.count, 2)

        let closeAction = subject.alertActions[0]
        XCTAssertEqual(closeAction.title, Localizations.close)
        XCTAssertEqual(closeAction.style, .cancel)

        let tryAgainAction = subject.alertActions[1]
        XCTAssertEqual(tryAgainAction.title, Localizations.tryAgain)
        XCTAssertEqual(tryAgainAction.style, .default)
    }

    /// `upgradePending(syncNowHandler:)` builds an `Alert` with the correct title, message, and actions.
    func test_upgradePending() {
        let subject = Alert.upgradePending {}

        XCTAssertEqual(subject.title, Localizations.upgradePending)
        XCTAssertEqual(subject.message, Localizations.yourUpgradeIsBeingProcessedDescriptionLong)
        XCTAssertEqual(subject.preferredStyle, .alert)
        XCTAssertEqual(subject.alertActions.count, 2)

        let continueAction = subject.alertActions[0]
        XCTAssertEqual(continueAction.title, Localizations.continue)
        XCTAssertEqual(continueAction.style, .cancel)

        let syncNowAction = subject.alertActions[1]
        XCTAssertEqual(syncNowAction.title, Localizations.syncNow)
        XCTAssertEqual(syncNowAction.style, .default)
    }
}
