import BitwardenKit
import BitwardenResources
import SwiftUI

// MARK: - PremiumTrialWelcomeView

/// A view that welcomes a new user to their reverse Premium trial and explains what it includes.
///
struct PremiumTrialWelcomeView: View {
    // MARK: Properties

    /// The `Store` for this view.
    @ObservedObject var store: Store<PremiumTrialWelcomeState, PremiumTrialWelcomeAction, PremiumTrialWelcomeEffect>

    // MARK: View

    var body: some View {
        VStack(spacing: 24) {
            IllustratedMessageView(
                image: Asset.Images.Illustrations.vault,
                style: .smallImage,
                title: Localizations.welcomeToYourFreeBitwardenVault,
                message: Localizations.weveUnlockedPremiumForYourFirstXDaysDescriptionLong(
                    store.state.trialLengthDays,
                ),
            )

            benefits
                .padding(.horizontal, 24)

            Button(Localizations.continue) {
                store.send(.continueTapped)
            }
            .buttonStyle(.primary())
        }
        .padding(.top, 12)
        .scrollView()
        .navigationBar(title: Localizations.freePremiumTrial, titleDisplayMode: .inline)
        .task {
            await store.perform(.appeared)
        }
    }

    // MARK: Private Views

    /// The Premium features included in the trial.
    private var benefits: some View {
        VStack(alignment: .leading, spacing: 12) {
            benefitRow(Localizations.breezeThrough2faWithBuiltInCodes)
            benefitRow(Localizations.keepDocumentsSafeAndEncrypted)
            benefitRow(Localizations.shareFilesSecurelyWithAnyoneUsingSend)
            benefitRow(Localizations.archiveItemsYouDontNeedWithoutDeletingThem)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    // MARK: Private Methods

    /// A single benefit row with a check icon.
    ///
    /// - Parameter text: The benefit text to display.
    /// - Returns: A view displaying the benefit with a check icon.
    ///
    private func benefitRow(_ text: String) -> some View {
        HStack(spacing: 8) {
            SharedAsset.Icons.check16.swiftUIImage
                .scaledFrame(width: 16, height: 16)
                .foregroundColor(SharedAsset.Colors.iconSecondary.swiftUIColor)
                .accessibilityHidden(true)

            Text(text)
                .styleGuide(.body)
                .foregroundColor(Color(asset: SharedAsset.Colors.textPrimary))
                .multilineTextAlignment(.leading)
        }
    }
}

// MARK: - Previews

#if DEBUG
#Preview("Premium Trial Welcome") {
    PremiumTrialWelcomeView(
        store: Store(processor: StateProcessor(state: PremiumTrialWelcomeState(trialLengthDays: 30))),
    )
    .navStackWrapped
}
#endif
