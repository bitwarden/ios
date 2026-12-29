// swiftlint:disable:this file_name
import BitwardenKit
import BitwardenKitMocks
import SnapshotTesting
import SwiftUI
import XCTest

@testable import BitwardenShared

// MARK: - PremiumTrialPlanViewSnapshotTests

class PremiumTrialPlanViewSnapshotTests: BitwardenTestCase {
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

    // MARK: Snapshots

    /// The view renders correctly where Premium can be purchased in the app.
    @MainActor
    func disabletest_snapshot_inAppUpgradeAvailable() {
        assertSnapshots(of: subject, as: [.defaultPortrait, .defaultPortraitDark, .defaultPortraitAX5])
    }

    /// The view renders correctly where Premium can't be purchased in the app.
    @MainActor
    func disabletest_snapshot_inAppUpgradeNotAvailable() {
        processor.state.isInAppUpgradeAvailable = false
        assertSnapshots(of: subject, as: [.defaultPortrait, .defaultPortraitDark, .defaultPortraitAX5])
    }
}
