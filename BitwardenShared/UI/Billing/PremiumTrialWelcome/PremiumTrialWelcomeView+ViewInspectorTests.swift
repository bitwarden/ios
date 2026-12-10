// swiftlint:disable:this file_name
import BitwardenKit
import BitwardenKitMocks
import BitwardenResources
import SwiftUI
import ViewInspector
import XCTest

@testable import BitwardenShared

// MARK: - PremiumTrialWelcomeViewTests

class PremiumTrialWelcomeViewTests: BitwardenTestCase {
    // MARK: Properties

    var processor: MockProcessor<PremiumTrialWelcomeState, PremiumTrialWelcomeAction, PremiumTrialWelcomeEffect>!
    var subject: PremiumTrialWelcomeView!

    // MARK: Setup & Teardown

    override func setUp() {
        super.setUp()
        processor = MockProcessor(state: PremiumTrialWelcomeState(trialLengthInDays: 30))
        let store = Store(processor: processor)
        subject = PremiumTrialWelcomeView(store: store)
    }

    override func tearDown() {
        super.tearDown()
        processor = nil
        subject = nil
    }

    // MARK: Tests

    /// The Premium features included in the trial are displayed.
    @MainActor
    func test_benefits_displayed() throws {
        XCTAssertNoThrow(try subject.inspect().find(text: Localizations.breezeThrough2faWithBuiltInCodes))
        XCTAssertNoThrow(try subject.inspect().find(text: Localizations.keepDocumentsSafeAndEncrypted))
        XCTAssertNoThrow(try subject.inspect().find(text: Localizations.shareFilesSecurelyWithAnyoneUsingSend))
        XCTAssertNoThrow(try subject.inspect().find(text: Localizations.archiveItemsYouDontNeedWithoutDeletingThem))
    }

    /// Tapping the continue button dispatches the `.continueTapped` action.
    @MainActor
    func test_continueButton_tap() throws {
        let button = try subject.inspect().find(button: Localizations.continue)
        try button.tap()
        XCTAssertEqual(processor.dispatchedActions.last, .continueTapped)
    }

    /// The message is displayed with the length of the trial.
    @MainActor
    func test_message_displayed() throws {
        processor.state.trialLengthInDays = 14
        let message = Localizations.weveUnlockedPremiumForYourFirstXDaysDescriptionLong(14)
        XCTAssertTrue(message.hasPrefix("We’ve unlocked Premium for your first 14 days. No card needed."))
        XCTAssertNoThrow(try subject.inspect().find(text: message))
    }

    /// The title is displayed.
    @MainActor
    func test_title_displayed() throws {
        XCTAssertNoThrow(try subject.inspect().find(text: Localizations.welcomeToYourFreeBitwardenVault))
    }
}
