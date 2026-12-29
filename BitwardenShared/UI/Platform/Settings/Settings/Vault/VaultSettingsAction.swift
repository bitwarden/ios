// MARK: - VaultSettingsAction

/// Actions handled by the `VaultSettingsProcessor`.
///
enum VaultSettingsAction: Equatable {
    /// Clears the URL.
    case clearUrl

    /// The default collection selection changed.
    case defaultCollectionChanged(DefaultCollectionOption)

    /// The default owner selection changed.
    case defaultOwnerChanged(CipherOwner)

    /// The export vault button was tapped.
    case exportVaultTapped

    /// The folders button was tapped.
    case foldersTapped

    /// The import items button was tapped.
    case importItemsTapped

    /// The user tapped the get started button on the import logins action card.
    case showImportLogins
}
