import BitwardenKit
import Foundation

// MARK: - PremiumTrialState

/// The state of an account's reverse Premium trial, which gives a new Free account Premium
/// features until the trial end date sent by the server.
///
enum PremiumTrialState: Equatable {
    /// The trial is running.
    ///
    /// - Parameters:
    ///   - daysLeft: The time left in the trial, rounded up to whole days. Always at least 1.
    ///   - endDate: The date the trial ends.
    ///
    case active(daysLeft: Int, endDate: Date)

    /// The trial has ended and the account hasn't purchased Premium.
    ///
    /// - Parameter endDate: The date the trial ended.
    ///
    case ended(endDate: Date)

    /// The account has no trial.
    case noTrial

    // MARK: Properties

    /// Whether the trial is running.
    var isActive: Bool {
        guard case .active = self else { return false }
        return true
    }

    // MARK: Initialization

    /// Initializes a `PremiumTrialState` from the date the trial ends.
    ///
    /// - Parameters:
    ///   - endDate: The date the trial ends, or `nil` if the account has no trial.
    ///   - now: The present time.
    ///
    init(endDate: Date?, now: Date) {
        guard let endDate else {
            self = .noTrial
            return
        }
        let timeLeft = endDate.timeIntervalSince(now)
        guard timeLeft > 0 else {
            self = .ended(endDate: endDate)
            return
        }
        let daysLeft = Int((timeLeft / Constants.secondsPerDay).rounded(.up))
        self = .active(daysLeft: max(daysLeft, 1), endDate: endDate)
    }
}
