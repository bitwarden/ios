import BitwardenResources
import Foundation
import Testing

@testable import BitwardenShared

// MARK: - PremiumTrialPlanStateTests

struct PremiumTrialPlanStateTests {
    // MARK: Properties

    let endDate = Date(year: 2027, month: 1, day: 2)

    // MARK: Tests

    /// `daysLeftBadge` returns the days left in the trial.
    @Test
    func daysLeftBadge() {
        #expect(PremiumTrialPlanState(daysLeft: 30).daysLeftBadge == "30 days")
        #expect(PremiumTrialPlanState(daysLeft: 1).daysLeftBadge == "1 day")
    }

    /// `message` describes the end of the trial where Premium can be purchased in the app.
    @Test
    func message_inAppUpgradeAvailable() {
        let subject = PremiumTrialPlanState(endDate: endDate, isInAppUpgradeAvailable: true)

        #expect(subject.message == Localizations.yourFreeTrialEndsOnXDescriptionLong(subject.endDateText))
        #expect(subject.message.hasSuffix("Then you’ll switch to the Free plan."))
    }

    /// `message` adds that the user's items stay in their vault where Premium can't be purchased
    /// in the app.
    @Test
    func message_inAppUpgradeNotAvailable() {
        let subject = PremiumTrialPlanState(endDate: endDate)

        #expect(
            subject.message == Localizations.yourFreeTrialEndsOnXAndYourItemsStayDescriptionLong(subject.endDateText),
        )
        #expect(subject.message.hasSuffix("and your items stay in your vault."))
    }

    /// `message` and `title` describe the ended trial where Premium can be purchased in the app.
    @Test
    func message_ended_inAppUpgradeAvailable() {
        let subject = PremiumTrialPlanState(endDate: endDate, isEnded: true, isInAppUpgradeAvailable: true)

        #expect(subject.message == Localizations.youCanStillUpgradeToKeepUsingThePremiumFeaturesDescriptionLong)
        #expect(subject.title == "Premium trial has ended")
    }

    /// `message` describes the ended trial where Premium can't be purchased in the app.
    @Test
    func message_ended_inAppUpgradeNotAvailable() {
        let subject = PremiumTrialPlanState(endDate: endDate, isEnded: true)

        #expect(subject.message == Localizations.youCanUpgradeInTheBitwardenWebAppDescriptionLong)
    }

    /// `title` is the Premium title while the trial is running.
    @Test
    func title_active() {
        #expect(PremiumTrialPlanState().title == Localizations.premium)
    }

    /// `navigationTitle` is the plan title where Premium can be purchased in the app and the trial
    /// title otherwise.
    @Test
    func navigationTitle() {
        #expect(PremiumTrialPlanState(isInAppUpgradeAvailable: true).navigationTitle == Localizations.plan)
        #expect(PremiumTrialPlanState().navigationTitle == Localizations.premiumTrial)
    }

    /// `premiumPrice` returns the yearly price where Premium can be purchased in the app.
    @Test
    func premiumPrice() {
        let subject = PremiumTrialPlanState(isInAppUpgradeAvailable: true, premiumSeatPrice: 19.80)

        #expect(subject.premiumPrice == "$19.80 / year")
        #expect(subject.premiumPriceAccessibilityLabel == "$19.80 per year")
    }

    /// `premiumPrice` returns `nil` where Premium can't be purchased in the app or the price hasn't
    /// been fetched.
    @Test
    func premiumPrice_nil() {
        #expect(PremiumTrialPlanState(premiumSeatPrice: 19.80).premiumPrice == nil)
        #expect(PremiumTrialPlanState(premiumSeatPrice: 19.80).premiumPriceAccessibilityLabel == nil)
        #expect(PremiumTrialPlanState(isInAppUpgradeAvailable: true).premiumPrice == nil)
    }

    /// `startDateText` returns the formatted start date, or `nil` if it isn't known.
    @Test
    func startDateText() {
        let startDate = Date(year: 2026, month: 12, day: 3)

        #expect(
            PremiumTrialPlanState(startDate: startDate).startDateText
                == startDate.formatted(date: .long, time: .omitted),
        )
        #expect(PremiumTrialPlanState().startDateText == nil)
    }
}
