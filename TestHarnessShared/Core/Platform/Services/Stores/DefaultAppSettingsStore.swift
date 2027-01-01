import BitwardenKit
import Foundation

// MARK: - DefaultAppSettingsStore

/// A `UserDefaults`-backed store for app-wide settings that aren't sensitive.
///
final class DefaultAppSettingsStore: AppIDSettingsStore {
    // MARK: Private Properties

    /// The `UserDefaults` key under which the app ID is stored.
    private static let appIDKey = "thPreferencesStorage:appId"

    /// The `UserDefaults` instance used for persistence.
    private let userDefaults: UserDefaults

    // MARK: Properties

    var appID: String? {
        get { userDefaults.string(forKey: Self.appIDKey) }
        set { userDefaults.set(newValue, forKey: Self.appIDKey) }
    }

    // MARK: Initialization

    /// Initializes a `DefaultAppSettingsStore`.
    ///
    /// - Parameter userDefaults: The `UserDefaults` instance used for persistence.
    ///
    init(userDefaults: UserDefaults = .standard) {
        self.userDefaults = userDefaults
    }
}
