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
