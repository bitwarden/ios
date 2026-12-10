import BitwardenKit
import Foundation
import Testing

@testable import BitwardenShared

// MARK: - PremiumTrialStateTests

struct PremiumTrialStateTests {
    // MARK: Type Properties

    /// A calendar in a time zone that observes daylight saving time.
    static let newYorkCalendar: Calendar = {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "America/New_York")!
        return calendar
    }()

    /// The time left in a trial, as days, hours and seconds, paired with the days left it rounds
    /// up to.
    static let roundingCases: [(DateComponents, Int)] = [
        (DateComponents(second: 1), 1),
        (DateComponents(hour: 23, second: 3599), 1),
        (DateComponents(day: 1), 1),
        (DateComponents(day: 1, second: 1), 2),
        (DateComponents(day: 5), 5),
        (DateComponents(day: 29, second: 1), 30),
        (DateComponents(day: 30), 30),
    ]

    // MARK: Instance Properties

    let now = Date(year: 2026, month: 12, day: 3)

    // MARK: Tests

    /// `init(endDate:now:calendar:)` rounds the time left up to whole days.
    @Test(arguments: roundingCases)
    func init_active_roundsDaysLeftUp(timeLeft: DateComponents, daysLeft: Int) throws {
        let calendar = Self.newYorkCalendar
        let endDate = try #require(calendar.date(byAdding: timeLeft, to: now))

        let subject = PremiumTrialState(endDate: endDate, now: now, calendar: calendar)

        #expect(subject == .active(daysLeft: daysLeft, endDate: endDate))
    }

    /// `init(endDate:now:calendar:)` counts a day that is 25 hours long, when daylight saving time
    /// ends, as one day.
    @Test
    func init_active_daylightSavingTimeEnds() {
        let calendar = Self.newYorkCalendar
        let timeZone = calendar.timeZone
        let now = Date(year: 2027, month: 11, day: 6, hour: 12, timeZone: timeZone)
        let endDate = Date(year: 2027, month: 11, day: 7, hour: 12, timeZone: timeZone)

        let subject = PremiumTrialState(endDate: endDate, now: now, calendar: calendar)

        #expect(endDate.timeIntervalSince(now) == 25 * 60 * 60)
        #expect(subject == .active(daysLeft: 1, endDate: endDate))
    }

    /// `init(endDate:now:calendar:)` counts a day that is 23 hours long, when daylight saving time
    /// starts, as one day, and any time past it as a second day.
    @Test
    func init_active_daylightSavingTimeStarts() {
        let calendar = Self.newYorkCalendar
        let timeZone = calendar.timeZone
        let now = Date(year: 2027, month: 3, day: 13, hour: 12, timeZone: timeZone)
        let endDate = Date(year: 2027, month: 3, day: 14, hour: 12, timeZone: timeZone)

        let subject = PremiumTrialState(endDate: endDate, now: now, calendar: calendar)
        let subjectPastOneDay = PremiumTrialState(
            endDate: endDate.addingTimeInterval(1),
            now: now,
            calendar: calendar,
        )

        #expect(endDate.timeIntervalSince(now) == 23 * 60 * 60)
        #expect(subject == .active(daysLeft: 1, endDate: endDate))
        #expect(subjectPastOneDay == .active(daysLeft: 2, endDate: endDate.addingTimeInterval(1)))
    }

    /// `init(endDate:now:calendar:)` is ended at exactly the end date.
    @Test
    func init_ended_atEndDate() {
        let subject = PremiumTrialState(endDate: now, now: now)

        #expect(subject == .ended(endDate: now))
    }

    /// `init(endDate:now:calendar:)` is ended once the end date has passed.
    @Test
    func init_ended_afterEndDate() {
        let endDate = now.addingTimeInterval(-1)

        let subject = PremiumTrialState(endDate: endDate, now: now)

        #expect(subject == .ended(endDate: endDate))
    }

    /// `init(endDate:now:calendar:)` is no trial without an end date.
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
