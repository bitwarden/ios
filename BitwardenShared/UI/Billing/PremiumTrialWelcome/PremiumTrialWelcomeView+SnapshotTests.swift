// swiftlint:disable:this file_name
import BitwardenKit
import BitwardenKitMocks
import SnapshotTesting
import SwiftUI
import XCTest

@testable import BitwardenShared

// MARK: - PremiumTrialWelcomeViewSnapshotTests

class PremiumTrialWelcomeViewSnapshotTests: BitwardenTestCase {
    // MARK: Properties

    var processor: MockProcessor<PremiumTrialWelcomeState, PremiumTrialWelcomeAction, PremiumTrialWelcomeEffect>!
    var subject: PremiumTrialWelcomeView!

    // MARK: Setup & Teardown

    override func setUp() {
        super.setUp()
        processor = MockProcessor(state: PremiumTrialWelcomeState(trialLengthInDays: 30))
        subject = PremiumTrialWelcomeView(store: Store(processor: processor))
    }

    override func tearDown() {
        super.tearDown()
        processor = nil
        subject = nil
    }

    // MARK: Snapshots

    /// The welcome view renders correctly.
    @MainActor
    func disabletest_snapshot_premiumTrialWelcome() {
        assertSnapshots(
            of: subject,
            as: [.defaultPortrait, .defaultPortraitDark, .defaultPortraitAX5],
        )
    }
}
