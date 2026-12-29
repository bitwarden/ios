import BitwardenKit
import BitwardenResources
import SwiftUI

// MARK: - PremiumTrialLabel

/// A label marking a Premium feature as included in the user's reverse Premium trial.
///
struct PremiumTrialLabel: View {
    // MARK: View

    var body: some View {
        HStack(spacing: 8) {
            SharedAsset.Icons.diamond16.swiftUIImage
                .scaledFrame(width: 16, height: 16)
                .accessibilityHidden(true)

            Text(Localizations.includedInYourTrial)
                .styleGuide(.subheadline, includeLinePadding: false, includeLineSpacing: false)
                .lineLimit(1)
        }
        .foregroundColor(SharedAsset.Colors.fgAccentPrimaryStrong.swiftUIColor)
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("IncludedInYourTrialLabel")
    }
}

// MARK: - PremiumTrialMenuLabel

/// The label of a menu item for a Premium feature, with an "Included in your trial" subtitle while
/// the user's reverse Premium trial is running.
///
struct PremiumTrialMenuLabel: View {
    // MARK: Properties

    /// Whether the user's reverse Premium trial is running.
    let isPremiumTrialActive: Bool

    /// The title of the menu item.
    let title: String

    // MARK: View

    var body: some View {
        Text(title)

        if isPremiumTrialActive {
            Text(Localizations.includedInYourTrial)
        }
    }
}

// MARK: - Previews

#if DEBUG
#Preview("Premium Trial Label") {
    VStack(spacing: 24) {
        PremiumTrialLabel()

        Menu("Menu") {
            Button {} label: {
                PremiumTrialMenuLabel(isPremiumTrialActive: true, title: "Attachments")
            }
        }
    }
}
#endif
