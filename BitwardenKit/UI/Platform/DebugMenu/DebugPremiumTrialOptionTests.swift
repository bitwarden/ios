import XCTest

@testable import BitwardenKit

class DebugPremiumTrialOptionTests: BitwardenTestCase {
    // MARK: Tests

    /// `endDate(from:calendar:)` returns the date the trial ends for each option, relative to the
    /// present time.
    func test_endDate() {
        let now = Date(year: 2026, month: 12, day: 16, hour: 12)
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(secondsFromGMT: 0)!

        XCTAssertEqual(
            DebugPremiumTrialOption.thirtyDaysLeft.endDate(from: now, calendar: calendar),
            Date(year: 2027, month: 1, day: 15, hour: 12),
        )
        XCTAssertEqual(
            DebugPremiumTrialOption.fiveDaysLeft.endDate(from: now, calendar: calendar),
            Date(year: 2026, month: 12, day: 21, hour: 12),
        )
        XCTAssertEqual(
            DebugPremiumTrialOption.lastDay.endDate(from: now, calendar: calendar),
            Date(year: 2026, month: 12, day: 17, hour: 0),
        )
        XCTAssertEqual(
            DebugPremiumTrialOption.ended.endDate(from: now, calendar: calendar),
            Date(year: 2026, month: 12, day: 16, hour: 11),
        )
    }

    /// `endDate(from:calendar:)` adds whole calendar days across a daylight saving time change,
    /// so the trial still ends at the same wall-clock time.
    func test_endDate_daylightSavingTime() {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "America/New_York")!
        let now = calendar.date(from: DateComponents(year: 2027, month: 3, day: 11, hour: 12))!

        let endDate = DebugPremiumTrialOption.fiveDaysLeft.endDate(from: now, calendar: calendar)

        XCTAssertEqual(
            calendar.dateComponents([.year, .month, .day, .hour], from: endDate),
            DateComponents(year: 2027, month: 3, day: 16, hour: 12),
        )
    }
}
