// MARK: - VaultSettingsEffect

/// Effects that can be processed by a `VaultSettingsProcessor`.
///
enum VaultSettingsEffect: Equatable {
    /// The user tapped the dismiss button on the import logins action card.
    case dismissImportLoginsActionCard

    /// Loads the default item ownership settings.
    case loadData

    /// Stream the state of the badges in the settings tab.
    case streamSettingsBadge
}
