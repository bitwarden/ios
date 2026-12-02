// swiftlint:disable:this file_name

import BitwardenKit
import Foundation
import OSLog

// MARK: - DefaultEnvironmentService

/// A default implementation of an `EnvironmentService` which manages the app's environment URLs.
///
class DefaultEnvironmentService: EnvironmentService {
    // MARK: Properties

    /// The service used by the application to manage environment URL state.
    let environmentStateService: EnvironmentStateService

    /// The service used by the application to report non-fatal errors.
    let errorReporter: ErrorReporter

    // MARK: Private Properties

    /// Backing store for `currentClientCertificateFingerprint`. Access via the computed property.
    private nonisolated(unsafe) var _currentClientCertificateFingerprint: String?

    /// Backing store for `environmentURLs`. Access via the computed property.
    private nonisolated(unsafe) var _environmentURLs: EnvironmentURLs

    /// The SHA-256 fingerprint of the client certificate for the current environment.
    private var currentClientCertificateFingerprint: String? {
        get { lock.withLock { _currentClientCertificateFingerprint } }
        set { lock.withLock { _currentClientCertificateFingerprint = newValue } }
    }

    /// The app's current environment URLs.
    private var environmentURLs: EnvironmentURLs {
        get { lock.withLock { _environmentURLs } }
        set { lock.withLock { _environmentURLs = newValue } }
    }

    /// Lock protecting mutable environment state accessed from concurrent async tasks.
    private let lock = NSLock()

    /// The shared UserDefaults instance (NOTE: this should be the standard one just for the app,
    /// not one in the app group).
    private let standardUserDefaults: UserDefaults

    // MARK: Initialization

    /// Initialize a `DefaultEnvironmentService`.
    ///
    /// - Parameters:
    ///   - environmentStateService: The service used by the application to manage environment URL state.
    ///   - errorReporter: The service used by the application to report non-fatal errors
    ///   - standardUserDefaults: The shared UserDefaults instance.
    ///
    init(
        environmentStateService: EnvironmentStateService,
        errorReporter: ErrorReporter,
        standardUserDefaults: UserDefaults = .standard,
    ) {
        self.environmentStateService = environmentStateService
        self.errorReporter = errorReporter
        self.standardUserDefaults = standardUserDefaults

        _environmentURLs = EnvironmentURLs(environmentURLData: .defaultUS)
    }

    // MARK: EnvironmentService

    func getPreAuthURLs() async -> EnvironmentURLData? {
        await environmentStateService.getPreAuthEnvironmentURLs()
    }

    func loadURLsForActiveAccount() async {
        let urls: EnvironmentURLData
        let managedSettingsURLs = managedSettingsURLs()
        if let environmentURLs = try? await environmentStateService.getEnvironmentURLs() {
            urls = environmentURLs
        } else if let managedSettingsURLs {
            urls = managedSettingsURLs
        } else if let preAuthURLs = await environmentStateService.getPreAuthEnvironmentURLs() {
            urls = preAuthURLs
        } else {
            urls = .defaultUS
        }

        await setPreAuthURLs(urls: managedSettingsURLs ?? urls)
        currentClientCertificateFingerprint = urls.clientCertificateFingerprint
        environmentURLs = EnvironmentURLs(environmentURLData: urls)

        errorReporter.setRegion(region.errorReporterName, isPreAuth: false)

        // swiftformat:disable:next redundantSelf
        Logger.application.info("Loaded environment URLs: \(String(describing: self.environmentURLs))")
    }

    func setPreAuthURLs(urls: EnvironmentURLData) async {
        await environmentStateService.setPreAuthEnvironmentURLs(urls)
        currentClientCertificateFingerprint = urls.clientCertificateFingerprint
        environmentURLs = EnvironmentURLs(environmentURLData: urls)

        errorReporter.setRegion(region.errorReporterName, isPreAuth: true)

        // swiftformat:disable:next redundantSelf
        Logger.application.info("Setting pre-auth URLs: \(String(describing: self.environmentURLs))")
    }

    // MARK: Private

    /// Returns the URLs that are specified as part of a managed app configuration.
    ///
    /// - Returns: The environment URLs that are specified as part of a managed app configuration.
    ///
    private func managedSettingsURLs() -> EnvironmentURLData? {
        let managedSettings = standardUserDefaults.dictionary(forKey: "com.apple.configuration.managed")
        guard let baseURLString = managedSettings?["baseEnvironmentUrl"] as? String,
              let baseURL = URL(string: baseURLString)
        else {
            return nil
        }
        return EnvironmentURLData(base: baseURL)
    }
}

extension DefaultEnvironmentService {
    var apiURL: URL {
        environmentURLs.apiURL
    }

    var clientCertificateFingerprint: String? {
        currentClientCertificateFingerprint
    }

    var baseURL: URL {
        environmentURLs.baseURL
    }

    var changeEmailURL: URL {
        environmentURLs.changeEmailURL
    }

    var eventsURL: URL {
        environmentURLs.eventsURL
    }

    var fillAssistRulesURL: URL {
        environmentURLs.fillAssistRulesURL
    }

    var iconsURL: URL {
        environmentURLs.iconsURL
    }

    var identityURL: URL {
        environmentURLs.identityURL
    }

    var importItemsURL: URL {
        environmentURLs.importItemsURL
    }

    var manageSubscriptionURL: URL {
        environmentURLs.manageSubscriptionURL
    }

    var proxyCookieRedirectConnectorURL: URL {
        environmentURLs.proxyCookieRedirectConnectorURL
    }

    var recoveryCodeURL: URL {
        environmentURLs.recoveryCodeURL
    }

    var region: RegionType {
        environmentURLs.region
    }

    var sendShareURL: URL {
        environmentURLs.sendShareURL
    }

    var settingsURL: URL {
        environmentURLs.settingsURL
    }

    var setUpTwoFactorURL: URL {
        environmentURLs.setUpTwoFactorURL
    }

    var upgradeToPremiumURL: URL {
        environmentURLs.upgradeToPremiumURL
    }

    var webVaultURL: URL {
        environmentURLs.webVaultURL
    }
}
