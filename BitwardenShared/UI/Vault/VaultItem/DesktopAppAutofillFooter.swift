import BitwardenKit
import BitwardenResources
import SwiftUI

// MARK: - DesktopAppAutofillFooter

/// A footer shown below a login's autofill options when the login is paired with a desktop app,
/// explaining that desktop app autofill can only be used on the Bitwarden desktop app.
///
struct DesktopAppAutofillFooter: View {
    // MARK: Properties

    /// The footer's markdown text, including the "Learn more" link.
    private let markdown = Localizations.desktopAppAutofillCanOnlyBeUsedDescriptionLong(
        ExternalLinksConstants.desktopAppAutofillHelp,
    )

    // MARK: View

    var body: some View {
        Text(LocalizedStringKey(markdown))
            .styleGuide(.footnote)
            .foregroundColor(SharedAsset.Colors.textSecondary.swiftUIColor)
            .tint(SharedAsset.Colors.textInteraction.swiftUIColor)
            .multilineTextAlignment(.leading)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, 16)
            .accessibilityLinks(in: markdown)
            .accessibilityIdentifier("DesktopAppAutofillFooter")
    }
}

// MARK: - Previews

#if DEBUG
#Preview {
    DesktopAppAutofillFooter()
        .padding()
        .background(SharedAsset.Colors.backgroundPrimary.swiftUIColor)
}
#endif
