import BitwardenKit
import BitwardenResources

// MARK: - Alert+Billing

extension Alert {
    // MARK: Static Methods

    /// An alert shown when the user returns from Stripe without completing payment.
    ///
    /// - Parameters:
    ///   - tryAgainHandler: A closure called when the user taps "Try again".
    /// - Returns: An `Alert` with "Close" and "Try again" actions.
    ///
    static func paymentNotReceivedYet(
        tryAgainHandler: @escaping () async -> Void,
    ) -> Alert {
        Alert(
            title: Localizations.paymentNotReceivedYet,
            message: Localizations.returnToStripeInYourBrowserToFinishYourUpgradeDescriptionLong,
            alertActions: [
                AlertAction(
                    title: Localizations.close,
                    style: .cancel,
                ),
                AlertAction(
                    title: Localizations.tryAgain,
                    style: .default,
                    handler: { _, _ in
                        await tryAgainHandler()
                    },
                ),
            ],
        )
    }

    /// An alert shown after the user chooses to stay on the Free plan when their reverse Premium
    /// trial has ended.
    ///
    /// - Parameters:
    ///   - isInAppUpgradeAvailable: Whether Premium can be purchased in the app.
    ///   - gotItHandler: A closure called when the user taps "Got it".
    /// - Returns: An `Alert` with a "Got it" action.
    ///
    static func premiumTrialFreePlan(
        isInAppUpgradeAvailable: Bool,
        gotItHandler: @escaping () async -> Void,
    ) -> Alert {
        let message = if isInAppUpgradeAvailable {
            Localizations.nothingWasDeletedYourPremiumDataIsJustPausedDescriptionLong
                + .newLine
                + Localizations.toUpgradeGoToSettingsAndSelectPlan
        } else {
            Localizations.nothingWasDeletedUpgradeInTheBitwardenWebAppDescriptionLong
        }
        return Alert(
            title: Localizations.youreOnAFreePlanNow,
            message: message,
            alertActions: [
                AlertAction(
                    title: Localizations.gotIt,
                    style: .default,
                    handler: { _, _ in
                        await gotItHandler()
                    },
                ),
            ],
        )
    }

    /// An alert shown on the last day of the user's reverse Premium trial, where Premium can be
    /// purchased in the app.
    ///
    /// - Parameters:
    ///   - daysLeft: The number of days left in the trial.
    ///   - monthlyPrice: The formatted monthly price of Premium, or `nil` if it isn't known.
    ///   - keepPremiumHandler: A closure called when the user taps "Keep Premium".
    /// - Returns: An `Alert` with "Not now" and "Keep Premium" actions.
    ///
    static func premiumTrialLastDay(
        daysLeft: Int,
        monthlyPrice: String?,
        keepPremiumHandler: @escaping () async -> Void,
    ) -> Alert {
        var message = Localizations.upgradeNowToKeepUsingThePremiumFeaturesDescriptionLong
        if let monthlyPrice {
            message += .newLine + Localizations.xPerMonthCancelAnytime(monthlyPrice)
        }
        return Alert(
            title: Localizations.yourPremiumTrialEndsInXDays(daysLeft),
            message: message,
            alertActions: [
                AlertAction(
                    title: Localizations.notNow,
                    style: .cancel,
                ),
                AlertAction(
                    title: Localizations.keepPremium,
                    style: .default,
                    handler: { _, _ in
                        await keepPremiumHandler()
                    },
                ),
            ],
        )
    }

    /// An alert shown on the last day of the user's reverse Premium trial, where Premium can't be
    /// purchased in the app.
    ///
    /// - Parameter daysLeft: The number of days left in the trial.
    /// - Returns: An `Alert` with a "Got it" action.
    ///
    static func premiumTrialLastDayWebUpgrade(daysLeft: Int) -> Alert {
        Alert(
            title: Localizations.yourPremiumTrialEndsInXDays(daysLeft),
            message: Localizations.whenYourTrialEndsYoullSwitchToTheFreePlanDescriptionLong,
            alertActions: [
                AlertAction(
                    title: Localizations.gotIt,
                    style: .default,
                ),
            ],
        )
    }

    /// An alert shown when the Stripe checkout session fails to load.
    ///
    /// - Parameter tryAgainHandler: A closure called when the user taps "Try again".
    /// - Returns: An `Alert` with "Close" and "Try again" actions.
    ///
    static func secureCheckoutDidntLoad(
        tryAgainHandler: @escaping () async -> Void,
    ) -> Alert {
        Alert(
            title: Localizations.secureCheckoutDidntLoad,
            message: Localizations.weHadTroubleOpeningThePaymentPageDescriptionLong,
            alertActions: [
                AlertAction(
                    title: Localizations.close,
                    style: .cancel,
                ),
                AlertAction(
                    title: Localizations.tryAgain,
                    style: .default,
                    handler: { _, _ in
                        await tryAgainHandler()
                    },
                ),
            ],
        )
    }

    /// An alert shown when a Premium upgrade is still being processed.
    ///
    /// - Parameter syncNowHandler: A closure called when the user taps "Sync now".
    /// - Returns: An `Alert` with "Continue" and "Sync now" actions.
    ///
    static func upgradePending(
        syncNowHandler: @escaping () async -> Void,
    ) -> Alert {
        Alert(
            title: Localizations.upgradePending,
            message: Localizations.yourUpgradeIsBeingProcessedDescriptionLong,
            alertActions: [
                AlertAction(
                    title: Localizations.continue,
                    style: .cancel,
                ),
                AlertAction(
                    title: Localizations.syncNow,
                    style: .default,
                    handler: { _, _ in
                        await syncNowHandler()
                    },
                ),
            ],
        )
    }
}
