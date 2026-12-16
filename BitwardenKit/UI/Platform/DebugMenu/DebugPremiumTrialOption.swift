import Foundation

// MARK: - DebugPremiumTrialOption

/// A point in a reverse Premium trial that the debug menu can move the active account's trial to.
///
enum DebugPremiumTrialOption: CaseIterable, Equatable {
    /// The trial has 30 days left.
    case thirtyDaysLeft

    /// The trial has 5 days left.
    case fiveDaysLeft

    /// The trial ends later today.
    case lastDay

    /// The trial ended an hour ago.
    case ended

    // MARK: Properties

    /// The title shown for the option in the debug menu.
    var title: String {
        switch self {
        case .thirtyDaysLeft:
            "Trial: 30 days left"
        case .fiveDaysLeft:
            "Trial: 5 days left"
        case .lastDay:
            "Trial: last day"
        case .ended:
            "Trial: ended"
        }
    }

    // MARK: Methods

    /// The date the trial ends for this option.
    ///
    /// - Parameters:
    ///   - now: The present time.
    ///   - calendar: The calendar used to add the days and hours.
    /// - Returns: The date the trial ends.
    ///
    func endDate(from now: Date, calendar: Calendar = .current) -> Date {
        let (component, value): (Calendar.Component, Int) = switch self {
        case .thirtyDaysLeft:
            (.day, 30)
        case .fiveDaysLeft:
            (.day, 5)
        case .lastDay:
            (.hour, 12)
        case .ended:
            (.hour, -1)
        }
        return calendar.date(byAdding: component, value: value, to: now) ?? now
    }
}
