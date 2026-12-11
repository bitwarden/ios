import BitwardenKit
import BitwardenResources
import SwiftUI

// MARK: - PremiumTrialPlanView

/// A view that displays the details of the user's reverse Premium trial.
///
struct PremiumTrialPlanView: View {
    // MARK: Properties

    /// The `Store` for this view.
    @ObservedObject var store: Store<PremiumTrialPlanState, PremiumTrialPlanAction, PremiumTrialPlanEffect>

    // MARK: View

    var body: some View {
        VStack(spacing: 16) {
            ContentBlock {
                headerSection
                    .padding(16)

                detailsSection
                    .padding(.horizontal, 16)
            }

            buttons
        }
        .scrollView()
        .background(SharedAsset.Colors.backgroundPrimary.swiftUIColor.ignoresSafeArea())
        .navigationBar(title: store.state.navigationTitle, titleDisplayMode: .inline)
        .task {
            await store.perform(.appeared)
        }
    }

    // MARK: Private Views

    /// The buttons for the trial's current state.
    @ViewBuilder private var buttons: some View {
        if store.state.isEnded {
            if store.state.isInAppUpgradeAvailable {
                upgradeToPremiumButton

                AsyncButton(Localizations.downgradeToFree) {
                    await store.perform(.continueWithFreePlanTapped)
                }
                .buttonStyle(.secondary())
                .accessibilityIdentifier("DowngradeToFreeButton")
            } else {
                AsyncButton(Localizations.continueWithFreePlan) {
                    await store.perform(.continueWithFreePlanTapped)
                }
                .buttonStyle(.primary())
                .accessibilityIdentifier("ContinueWithFreePlanButton")
            }
        } else if store.state.isInAppUpgradeAvailable {
            keepPremiumButton

            seeWhatsIncludedButton
        }
    }

    /// The rows for the trial's dates, the Premium price, and the plan after the trial.
    @ViewBuilder private var detailsSection: some View {
        if store.state.isEnded {
            detailRow(label: Localizations.trialEnded, value: store.state.endDateText)
        } else if let startDateText = store.state.startDateText {
            detailRow(label: Localizations.trialStarted, value: startDateText)
        }

        if let premiumPrice = store.state.premiumPrice {
            detailRow(
                label: Localizations.premiumPrice,
                value: premiumPrice,
                valueAccessibilityLabel: store.state.premiumPriceAccessibilityLabel,
            )
        }

        if !store.state.isEnded {
            detailRow(label: Localizations.afterTheTrial, value: Localizations.freePlan, labelWeight: .bold)
        }
    }

    /// The header section with the title, the days left badge, and the message.
    private var headerSection: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 8) {
                Text(store.state.title)
                    .styleGuide(.title, weight: .bold)
                    .foregroundColor(SharedAsset.Colors.textPrimary.swiftUIColor)

                if !store.state.isEnded {
                    PillBadgeView(
                        text: store.state.daysLeftBadge,
                        style: .accent,
                        icon: SharedAsset.Icons.diamond16,
                    )
                    .accessibilityIdentifier("PremiumTrialDaysLeftBadge")
                }
            }

            Text(store.state.message)
                .styleGuide(.callout)
                .foregroundColor(SharedAsset.Colors.textSecondary.swiftUIColor)

            if !store.state.isInAppUpgradeAvailable, !store.state.isEnded {
                Text(Localizations.toKeepPremiumAfterYourTrialDescriptionLong)
                    .styleGuide(.callout)
                    .foregroundColor(SharedAsset.Colors.textSecondary.swiftUIColor)
                    .padding(.top, 16)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    /// The keep Premium button.
    private var keepPremiumButton: some View {
        AsyncButton {
            await store.perform(.keepPremiumTapped)
        } label: {
            HStack(spacing: 8) {
                Image(asset: SharedAsset.Icons.externalLink24)
                Text(Localizations.keepPremium)
            }
        }
        .buttonStyle(.primary())
        .accessibilityHint(Localizations.externalLink)
        .accessibilityIdentifier("KeepPremiumButton")
    }

    /// The see what's included button.
    private var seeWhatsIncludedButton: some View {
        Button(Localizations.seeWhatsIncluded) {
            store.send(.seeWhatsIncludedTapped)
        }
        .buttonStyle(.secondary())
        .accessibilityIdentifier("SeeWhatsIncludedButton")
    }

    /// The upgrade to Premium button.
    private var upgradeToPremiumButton: some View {
        Button {
            store.send(.upgradeToPremiumTapped)
        } label: {
            HStack(spacing: 8) {
                Image(asset: SharedAsset.Icons.externalLink24)
                Text(Localizations.upgradeToPremium)
            }
        }
        .buttonStyle(.primary())
        .accessibilityIdentifier("UpgradeToPremiumButton")
    }

    // MARK: Private Methods

    /// A row with a label on the leading edge and a value on the trailing edge.
    ///
    /// - Parameters:
    ///   - label: The label for the row.
    ///   - value: The value for the row.
    ///   - labelWeight: The font weight of the label.
    ///   - valueAccessibilityLabel: An optional accessibility label for the value.
    /// - Returns: A view displaying the row.
    ///
    private func detailRow(
        label: String,
        value: String,
        labelWeight: SwiftUI.Font.Weight = .regular,
        valueAccessibilityLabel: String? = nil,
    ) -> some View {
        HStack {
            Text(label)
                .styleGuide(.body, weight: labelWeight)
                .foregroundColor(SharedAsset.Colors.textSecondary.swiftUIColor)

            Spacer()

            Text(value)
                .styleGuide(.body)
                .foregroundColor(SharedAsset.Colors.textPrimary.swiftUIColor)
                .accessibilityLabel(valueAccessibilityLabel ?? value)
        }
        .padding(.vertical, 20)
        .accessibilityElement(children: .combine)
    }
}

// MARK: - Previews

#if DEBUG
#Preview("US") {
    PremiumTrialPlanView(store: Store(processor: StateProcessor(state: PremiumTrialPlanState(
        daysLeft: 30,
        endDate: Date(year: 2027, month: 1, day: 2),
        isInAppUpgradeAvailable: true,
        premiumSeatPrice: 19.80,
        startDate: Date(year: 2026, month: 12, day: 3),
    ))))
    .navStackWrapped
}

#Preview("Non-US") {
    PremiumTrialPlanView(store: Store(processor: StateProcessor(state: PremiumTrialPlanState(
        daysLeft: 30,
        endDate: Date(year: 2027, month: 1, day: 2),
        startDate: Date(year: 2026, month: 12, day: 3),
    ))))
    .navStackWrapped
}
#endif
