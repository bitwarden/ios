import BitwardenKit
import BitwardenResources
import Foundation

// MARK: - PremiumTrialPlanState

/// An object that defines the current state of a `PremiumTrialPlanView`.
///
struct PremiumTrialPlanState: Equatable {
    // MARK: Properties

    /// The number of days left in the trial.
    var daysLeft = 0

    /// The date the trial ends.
    var endDate: Date?

    /// Whether the trial has ended.
    var isEnded = false

    /// Whether Premium can be purchased in the app.
    var isInAppUpgradeAvailable = false

    /// The yearly Premium price. `nil` until successfully fetched from the API.
    var premiumSeatPrice: Decimal?

    /// The date the trial started.
    var startDate: Date?

    // MARK: Computed Properties

    /// The text of the badge showing the days left in the trial.
    var daysLeftBadge: String {
        Localizations.xDays(daysLeft)
    }

    /// The date the trial ends, formatted for display.
    var endDateText: String {
        endDate?.formatted(date: .long, time: .omitted) ?? ""
    }

    /// The message describing the trial's end.
    var message: String {
        if isEnded {
            return isInAppUpgradeAvailable
                ? Localizations.youCanStillUpgradeToKeepUsingThePremiumFeaturesDescriptionLong
                : Localizations.youCanUpgradeInTheBitwardenWebAppDescriptionLong
        }
        return isInAppUpgradeAvailable
            ? Localizations.yourFreeTrialEndsOnXDescriptionLong(endDateText)
            : Localizations.yourFreeTrialEndsOnXAndYourItemsStayDescriptionLong(endDateText)
    }

    /// The navigation title of the view.
    var navigationTitle: String {
        isInAppUpgradeAvailable ? Localizations.plan : Localizations.premiumTrial
    }

    /// The yearly Premium price formatted for display, or `nil` if it isn't shown.
    var premiumPrice: String? {
        guard isInAppUpgradeAvailable, let premiumSeatPrice else { return nil }
        return formattedPrice(premiumSeatPrice, cadence: Localizations.perYear)
    }

    /// The VoiceOver-friendly version of `premiumPrice`.
    var premiumPriceAccessibilityLabel: String? {
        guard isInAppUpgradeAvailable, let premiumSeatPrice else { return nil }
        return formattedPrice(premiumSeatPrice, cadence: Localizations.perYearVoiceOver)
    }

    /// The date the trial started formatted for display, or `nil` if it isn't known.
    var startDateText: String? {
        startDate?.formatted(date: .long, time: .omitted)
    }

    /// The title of the view's header.
    var title: String {
        isEnded ? Localizations.premiumTrialHasEnded : Localizations.premium
    }

    // MARK: Private Methods

    /// Formats a price with its billing cadence.
    ///
    /// - Parameters:
    ///   - price: The price to format.
    ///   - cadence: The billing cadence to show after the price.
    /// - Returns: The formatted price, or `nil` if the price can't be formatted.
    ///
    private func formattedPrice(_ price: Decimal, cadence: String) -> String? {
        NumberFormatter.usdCurrency.string(from: NSDecimalNumber(decimal: price)).map { price in
            Localizations.xAmountPerCadence(price, cadence)
        }
    }
}
