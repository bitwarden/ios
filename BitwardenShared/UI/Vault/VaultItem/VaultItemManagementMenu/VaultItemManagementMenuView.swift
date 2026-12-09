import BitwardenKit
import BitwardenResources
import BitwardenSdk
import SwiftUI

// MARK: - VaultItemManagementMenuView

/// A menu view for displaying options for vault management.
struct VaultItemManagementMenuView: View {
    // MARK: Properties

    /// The flag for whether to show the archive option.
    let isArchiveEnabled: Bool

    /// The flag for showing/hiding clone option.
    let isCloneEnabled: Bool

    /// The flag for whether to show the collections options.
    let isCollectionsEnabled: Bool

    /// The flag for whether to show the delete option.
    let isDeleteEnabled: Bool

    /// The flag for whether to show the move to organization options.
    let isMoveToOrganizationEnabled: Bool

    /// Whether the user's reverse Premium trial is running, which labels the Premium options as
    /// included in the trial.
    var isPremiumTrialActive = false

    /// The flag for whether to show the restore option.
    let isRestoreEnabled: Bool

    /// The flag for whether to show the unarchive option.
    let isUnarchiveEnabled: Bool

    /// Whether the `vfo1-foundation` feature flag is enabled.
    let isVfo1FoundationFeatureFlagEnabled: Bool

    /// The `Store` for this view.
    @ObservedObject var store: Store<Void, VaultItemManagementMenuAction, VaultItemManagementMenuEffect>

    var body: some View {
        Menu {
            if isRestoreEnabled {
                Button(Localizations.restore) {
                    store.send(.restore)
                }
                .accessibilityIdentifier("RestoreButton")
            }

            Button {
                store.send(.attachments)
            } label: {
                PremiumTrialMenuLabel(isPremiumTrialActive: isPremiumTrialActive, title: Localizations.attachments)
            }

            if isCloneEnabled {
                Button(Localizations.clone) {
                    store.send(.clone)
                }
            }

            if isCollectionsEnabled {
                Button(isVfo1FoundationFeatureFlagEnabled ? Localizations.sharedFolders : Localizations.collections) {
                    store.send(.editCollections)
                }
            }

            if isMoveToOrganizationEnabled {
                Button(isVfo1FoundationFeatureFlagEnabled ? Localizations.move : Localizations.moveToOrganization) {
                    store.send(.moveToOrganization)
                }
            }

            if isArchiveEnabled {
                AsyncButton {
                    await store.perform(.archiveItem)
                } label: {
                    PremiumTrialMenuLabel(isPremiumTrialActive: isPremiumTrialActive, title: Localizations.archive)
                }
            } else if isUnarchiveEnabled {
                AsyncButton(Localizations.unarchive) {
                    await store.perform(.unarchiveItem)
                }
            }

            if isDeleteEnabled {
                AsyncButton(Localizations.delete, role: .destructive) {
                    await store.perform(.deleteItem)
                }
            }
        } label: {
            Image(asset: SharedAsset.Icons.ellipsisVertical24, label: Text(Localizations.options))
                .imageStyle(.toolbarIcon)
        }
        .accessibilityLabel(Localizations.options)
        .frame(minHeight: 44)
    }
}

#Preview {
    VaultItemManagementMenuView(
        isArchiveEnabled: true,
        isCloneEnabled: true,
        isCollectionsEnabled: true,
        isDeleteEnabled: true,
        isMoveToOrganizationEnabled: true,
        isPremiumTrialActive: true,
        isRestoreEnabled: true,
        isUnarchiveEnabled: false,
        isVfo1FoundationFeatureFlagEnabled: false,
        store: Store(
            processor: StateProcessor(
                state: (),
            ),
        ),
    )
}
