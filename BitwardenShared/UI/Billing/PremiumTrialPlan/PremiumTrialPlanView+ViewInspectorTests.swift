// swiftlint:disable:this file_name
import BitwardenKit
import BitwardenKitMocks
import BitwardenResources
import SwiftUI
import ViewInspector
import XCTest

@testable import BitwardenShared

// MARK: - PremiumTrialPlanViewTests

class PremiumTrialPlanViewTests: BitwardenTestCase {
    // MARK: Properties

    var processor: MockProcessor<PremiumTrialPlanState, PremiumTrialPlanAction, PremiumTrialPlanEffect>!
    var subject: PremiumTrialPlanView!

    // MARK: Setup & Teardown

    override func setUp() {
        super.setUp()
        processor = MockProcessor(state: PremiumTrialPlanState(
            daysLeft: 30,
            endDate: Date(year: 2027, month: 1, day: 2),
            isInAppUpgradeAvailable: true,
            premiumSeatPrice: 19.80,
            startDate: Date(year: 2026, month: 12, day: 3),
        ))
        subject = PremiumTrialPlanView(store: Store(processor: processor))
    }

    override func tearDown() {
        super.tearDown()
        processor = nil
        subject = nil
    }

    // MARK: Tests

    /// The details are displayed where Premium can be purchased in the app.
    @MainActor
    func test_details_inAppUpgradeAvailable() throws {
        XCTAssertNoThrow(try subject.inspect().find(text: "30 days"))
        XCTAssertNoThrow(try subject.inspect().find(text: processor.state.message))
        XCTAssertNoThrow(try subject.inspect().find(text: Localizations.trialStarted))
        XCTAssertNoThrow(try subject.inspect().find(text: Localizations.premiumPrice))
        XCTAssertNoThrow(try subject.inspect().find(text: "$19.80 / year"))
        XCTAssertNoThrow(try subject.inspect().find(text: Localizations.afterTheTrial))
        XCTAssertNoThrow(try subject.inspect().find(text: Localizations.freePlan))
        XCTAssertThrowsError(
            try subject.inspect().find(text: Localizations.toKeepPremiumAfterYourTrialDescriptionLong),
        )
    }

    /// The price and the buttons aren't displayed, and the web app message is, where Premium can't
    /// be purchased in the app.
    @MainActor
    func test_details_inAppUpgradeNotAvailable() throws {
        processor.state.isInAppUpgradeAvailable = false

        XCTAssertNoThrow(try subject.inspect().find(text: processor.state.message))
        XCTAssertNoThrow(
            try subject.inspect().find(text: Localizations.toKeepPremiumAfterYourTrialDescriptionLong),
        )
        XCTAssertNoThrow(try subject.inspect().find(text: Localizations.trialStarted))
        XCTAssertNoThrow(try subject.inspect().find(text: Localizations.afterTheTrial))
        XCTAssertThrowsError(try subject.inspect().find(text: Localizations.premiumPrice))
        XCTAssertThrowsError(try subject.inspect().find(asyncButton: Localizations.keepPremium))
        XCTAssertThrowsError(try subject.inspect().find(button: Localizations.seeWhatsIncluded))
    }

    /// The ended trial is displayed with its price and both buttons where Premium can be purchased
    /// in the app.
    @MainActor
    func test_ended_inAppUpgradeAvailable() async throws {
        processor.state.isEnded = true

        XCTAssertNoThrow(try subject.inspect().find(text: Localizations.premiumTrialHasEnded))
        XCTAssertNoThrow(try subject.inspect().find(text: processor.state.message))
        XCTAssertNoThrow(try subject.inspect().find(text: Localizations.trialEnded))
        XCTAssertNoThrow(try subject.inspect().find(text: "$19.80 / year"))
        XCTAssertThrowsError(try subject.inspect().find(text: Localizations.trialStarted))
        XCTAssertThrowsError(try subject.inspect().find(text: Localizations.afterTheTrial))
        XCTAssertThrowsError(try subject.inspect().find(text: "30 days"))
        XCTAssertThrowsError(try subject.inspect().find(asyncButton: Localizations.keepPremium))

        try subject.inspect().find(button: Localizations.upgradeToPremium).tap()
        XCTAssertEqual(processor.dispatchedActions.last, .upgradeToPremiumTapped)

        try await subject.inspect().find(asyncButton: Localizations.downgradeToFree).tap()
        XCTAssertEqual(processor.effects.last, .continueWithFreePlanTapped)
    }

    /// The ended trial is displayed with only the continue button where Premium can't be
    /// purchased in the app.
    @MainActor
    func test_ended_inAppUpgradeNotAvailable() async throws {
        processor.state.isEnded = true
        processor.state.isInAppUpgradeAvailable = false

        XCTAssertNoThrow(try subject.inspect().find(text: processor.state.message))
        XCTAssertNoThrow(try subject.inspect().find(text: Localizations.trialEnded))
        XCTAssertThrowsError(try subject.inspect().find(text: Localizations.premiumPrice))
        XCTAssertThrowsError(try subject.inspect().find(button: Localizations.upgradeToPremium))
        XCTAssertThrowsError(
            try subject.inspect().find(text: Localizations.toKeepPremiumAfterYourTrialDescriptionLong),
        )

        try await subject.inspect().find(asyncButton: Localizations.continueWithFreePlan).tap()
        XCTAssertEqual(processor.effects.last, .continueWithFreePlanTapped)
    }

    /// The trial started row isn't displayed when the start date isn't known.
    @MainActor
    func test_details_unknownStartDate() throws {
        processor.state.startDate = nil

        XCTAssertThrowsError(try subject.inspect().find(text: Localizations.trialStarted))
    }

    /// Tapping the keep Premium button performs the `.keepPremiumTapped` effect.
    @MainActor
    func test_keepPremiumButton_tap() async throws {
        let button = try subject.inspect().find(asyncButton: Localizations.keepPremium)
        try await button.tap()
        XCTAssertEqual(processor.effects.last, .keepPremiumTapped)
    }

    /// Tapping the see what's included button dispatches the `.seeWhatsIncludedTapped` action.
    @MainActor
    func test_seeWhatsIncludedButton_tap() throws {
        let button = try subject.inspect().find(button: Localizations.seeWhatsIncluded)
        try button.tap()
        XCTAssertEqual(processor.dispatchedActions.last, .seeWhatsIncludedTapped)
    }
}
