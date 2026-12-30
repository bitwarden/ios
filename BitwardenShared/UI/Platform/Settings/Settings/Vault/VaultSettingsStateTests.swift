import BitwardenResources
import Testing

@testable import BitwardenShared

// MARK: - VaultSettingsStateTests

struct VaultSettingsStateTests {
    // MARK: Tests

    /// `shouldShowDefaultItemOwnerSettings` is `true` only when the user has organizations and
    /// owner options are populated.
    @Test
    func shouldShowDefaultItemOwnerSettings() {
        var subject = VaultSettingsState()
        #expect(!subject.shouldShowDefaultItemOwnerSettings)

        subject.hasOrganizations = true
        #expect(!subject.shouldShowDefaultItemOwnerSettings)

        subject.hasOrganizations = false
        subject.defaultOwnerOptions = [.personal(displayName: Localizations.myVault)]
        #expect(!subject.shouldShowDefaultItemOwnerSettings)

        subject.hasOrganizations = true
        #expect(subject.shouldShowDefaultItemOwnerSettings)
    }

    /// `shouldShowDefaultItemCollectionSettings` is `true` only when owner settings are shown and
    /// an organization owner is selected.
    @Test
    func shouldShowDefaultItemCollectionSettings() {
        var subject = VaultSettingsState(
            defaultOwnerOptions: [
                .personal(displayName: Localizations.myVault),
                .organization(id: "org-1", name: "Org 1"),
            ],
            hasOrganizations: false,
            selectedDefaultOwner: .organization(id: "org-1", name: "Org 1"),
        )
        #expect(!subject.shouldShowDefaultItemCollectionSettings)

        subject.hasOrganizations = true
        #expect(subject.shouldShowDefaultItemCollectionSettings)

        subject.selectedDefaultOwner = .personal(displayName: Localizations.myVault)
        #expect(!subject.shouldShowDefaultItemCollectionSettings)
    }
}
