import BitwardenKit
import Foundation
import Testing

@testable import BitwardenShared

// MARK: - PremiumTrialStateTests

struct PremiumTrialStateTests {
    // MARK: Type Properties

    /// The time left in a trial paired with the days left it rounds up to.
    static let roundingCases: [(TimeInterval, Int)] = {
        let day = Constants.secondsPerDay
        return [
            (1, 1),
            (day - 1, 1),
            (day, 1),
            (day + 1, 2),
            (5 * day, 5),
            (29 * day + 1, 30),
            (30 * day, 30),
        ]
    }()

    // MARK: Instance Properties

    let now = Date(year: 2026, month: 12, day: 3)

    // MARK: Tests

    /// `init(endDate:now:)` rounds the time left up to whole days.
    @Test(arguments: roundingCases)
    func init_active_roundsDaysLeftUp(timeLeft: TimeInterval, daysLeft: Int) {
        let endDate = now.addingTimeInterval(timeLeft)

        let subject = PremiumTrialState(endDate: endDate, now: now)

        #expect(subject == .active(daysLeft: daysLeft, endDate: endDate))
    }

    /// `init(endDate:now:)` is ended at exactly the end date.
    @Test
    func init_ended_atEndDate() {
        let subject = PremiumTrialState(endDate: now, now: now)

        #expect(subject == .ended(endDate: now))
    }

    /// `init(endDate:now:)` is ended once the end date has passed.
    @Test
    func init_ended_afterEndDate() {
        let endDate = now.addingTimeInterval(-30 * Constants.secondsPerDay)

        let subject = PremiumTrialState(endDate: endDate, now: now)

        #expect(subject == .ended(endDate: endDate))
    }

    /// `init(endDate:now:)` is no trial without an end date.
    @Test
    func init_noTrial() {
        let subject = PremiumTrialState(endDate: nil, now: now)

        #expect(subject == .noTrial)
    }

    /// `isActive` is `true` only while the trial is running.
    @Test
    func isActive() {
        #expect(PremiumTrialState.active(daysLeft: 1, endDate: now).isActive)
        #expect(!PremiumTrialState.ended(endDate: now).isActive)
        #expect(!PremiumTrialState.noTrial.isActive)
    }
}
