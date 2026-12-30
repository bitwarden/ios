import BitwardenResources
import SwiftUI

// MARK: - SettingsListItem

/// A list item that appears across settings screens.
///
public struct SettingsListItem<Content: View>: View {
    // MARK: Properties

    /// The accessibility ID for the list item.
    let accessibilityIdentifier: String?

    /// The action to perform when the list item is tapped.
    let action: () -> Void

    /// An optional string to display as the badge next to the trailing content.
    let badgeValue: String?

    /// The optional icon to display on the leading edge of the list item.
    let icon: SharedImageAsset?

    /// The name of the list item.
    let name: String

    /// The accessibility ID for the list item name.
    let nameAccessibilityID: String?

    /// An optional subtitle to display below the name.
    let subtitle: String?

    /// The color of the subtitle.
    let subtitleColor: Color

    /// Content that appears on the trailing edge of the list item.
    let trailingContent: () -> Content?

    // MARK: View

    public var body: some View {
        Button {
            action()
        } label: {
            VStack(spacing: 0) {
                HStack(spacing: 4) {
                    if let icon {
                        Image(asset: icon)
                            .imageStyle(.rowIcon)
                            .padding(.trailing, 8)
                    }

                    VStack(alignment: .leading, spacing: 2) {
                        Text(name)
                            .styleGuide(.body)
                            .accessibilityIdentifier(nameAccessibilityID ?? "")
                            .foregroundColor(SharedAsset.Colors.textPrimary.swiftUIColor)

                        if let subtitle {
                            Text(subtitle)
                                .styleGuide(.subheadline)
                                .foregroundColor(subtitleColor)
                        }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .multilineTextAlignment(.leading)
                    .padding(.vertical, subtitle == nil ? 19 : 10)

                    if let badgeValue {
                        BitwardenBadge(badgeValue: badgeValue)
                    }

                    trailingContent()
                        .styleGuide(.body)
                        .foregroundColor(SharedAsset.Colors.textSecondary.swiftUIColor)
                        .multilineTextAlignment(.trailing)
                }
                .padding(.horizontal, icon == nil ? 16 : 12)
            }
        }
        .accessibilityIdentifier(accessibilityIdentifier ?? "")
        .background(SharedAsset.Colors.backgroundSecondary.swiftUIColor)
    }

    // MARK: Initialization

    /// Initializes a new `SettingsListItem`.
    ///
    /// - Parameters:
    ///  - name: The name of the list item.
    ///  - accessibilityIdentifier: The accessibility ID for the list item.
    ///  - badgeValue: An optional string to display as the badge next to the trailing content.
    ///  - icon: The optional icon to display on the leading edge of the list item.
    ///  - nameAccessibilityID: The accessibility ID for the list item name.
    ///  - subtitle: An optional subtitle to display below the name.
    ///  - subtitleColor: The color of the subtitle.
    ///  - action: The action to perform when the list item is tapped.
    ///  - trailingContent: Content that appears on the trailing edge of the list item.
    ///
    /// - Returns: The list item.
    ///
    public init(
        _ name: String,
        accessibilityIdentifier: String? = nil,
        badgeValue: String? = nil,
        icon: SharedImageAsset? = nil,
        nameAccessibilityID: String? = nil,
        subtitle: String? = nil,
        subtitleColor: Color = SharedAsset.Colors.textSecondary.swiftUIColor,
        action: @escaping () -> Void,
        @ViewBuilder trailingContent: @escaping () -> Content? = { EmptyView() },
    ) {
        self.accessibilityIdentifier = accessibilityIdentifier
        self.badgeValue = badgeValue
        self.name = name
        self.icon = icon
        self.nameAccessibilityID = nameAccessibilityID
        self.subtitle = subtitle
        self.subtitleColor = subtitleColor
        self.trailingContent = trailingContent
        self.action = action
    }
}

// MARK: Previews

#if DEBUG
#Preview {
    ScrollView {
        ContentBlock(dividerLeadingPadding: 16) {
            SettingsListItem("Account Security", icon: SharedAsset.Icons.locked24) {} trailingContent: {
                Text("Trailing content")
            }

            SettingsListItem("Account Security") {} trailingContent: {
                Image(asset: SharedAsset.Icons.externalLink24)
            }

            SettingsListItem("Account Security") {}

            SettingsListItem("Account Security with Badge!", badgeValue: "3") {}

            SettingsListItem("Account Security with Badge!", badgeValue: "4") {} trailingContent: {
                Image(asset: SharedAsset.Icons.externalLink24)
            }

            SettingsListItem(
                "Account Security",
                icon: SharedAsset.Icons.locked24,
                subtitle: "Premium trial · 30 days left",
            ) {} trailingContent: {
                Text("Trailing content")
            }

            SettingsListItem("Account Security", subtitle: "Premium trial · 30 days left") {} trailingContent: {
                Image(asset: SharedAsset.Icons.externalLink24)
            }

            SettingsListItem("Account Security", subtitle: "Premium trial · 30 days left") {}

            SettingsListItem(
                "Account Security",
                subtitle: "Premium trial · 30 days left",
                subtitleColor: SharedAsset.Colors.fgAccentPrimaryStrong.swiftUIColor,
            ) {}

            SettingsListItem(
                "Account Security with Badge!",
                badgeValue: "3",
                subtitle: "Premium trial · 30 days left",
            ) {}

            SettingsListItem(
                "Account Security with Badge!",
                badgeValue: "4",
                subtitle: "Premium trial · 30 days left",
            ) {} trailingContent: {
                Image(asset: SharedAsset.Icons.externalLink24)
            }
        }
    }
    .padding()
    .background(SharedAsset.Colors.backgroundPrimary.swiftUIColor)
}
#endif
