import BitwardenKit
import BitwardenResources
import SwiftUI

// MARK: - PremiumTrialRowView

/// A row on the vault that shows the user's reverse Premium trial and opens its details.
///
struct PremiumTrialRowView: View {
    // MARK: Properties

    /// The subtitle of the row, such as the days left in the trial.
    let subtitle: String?

    /// The title of the row.
    let title: String

    /// The action to perform when the row is tapped.
    let action: () -> Void

    // MARK: View

    var body: some View {
        Button(action: action) {
            HStack(spacing: 12) {
                SharedAsset.Icons.diamond16.swiftUIImage
                    .scaledFrame(width: 24, height: 24)
                    .foregroundColor(SharedAsset.Colors.fgAccentPrimaryStrong.swiftUIColor)
                    .accessibilityHidden(true)

                VStack(alignment: .leading, spacing: 2) {
                    Text(title)
                        .styleGuide(.body)
                        .foregroundColor(SharedAsset.Colors.textPrimary.swiftUIColor)

                    if let subtitle {
                        Text(subtitle)
                            .styleGuide(.subheadline)
                            .foregroundColor(SharedAsset.Colors.fgAccentPrimaryStrong.swiftUIColor)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .multilineTextAlignment(.leading)

                Image(asset: SharedAsset.Icons.chevronRight16)
                    .foregroundColor(SharedAsset.Colors.textSecondary.swiftUIColor)
                    .accessibilityHidden(true)
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 12)
            .frame(minHeight: 60)
            .background(SharedAsset.Colors.backgroundSecondary.swiftUIColor)
            .clipShape(RoundedRectangle(cornerRadius: 10))
        }
        .accessibilityIdentifier("PremiumTrialRow")
    }
}

// MARK: - Previews

#if DEBUG
#Preview("Premium Trial Row") {
    PremiumTrialRowView(subtitle: "30 days left", title: "Premium trial") {}
        .padding()
        .background(SharedAsset.Colors.backgroundPrimary.swiftUIColor)
}

#Preview("Premium Trial Row Without Subtitle") {
    PremiumTrialRowView(subtitle: nil, title: "Premium trial") {}
        .padding()
        .background(SharedAsset.Colors.backgroundPrimary.swiftUIColor)
}
#endif
