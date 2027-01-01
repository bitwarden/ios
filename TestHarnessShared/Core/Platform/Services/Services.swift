import BitwardenKit

/// The services provided by the `ServiceContainer`.
typealias Services = HasErrorReportBuilder
    & HasPasskeyService

// MARK: - HasPasskeyService

/// A protocol for an object that provides a `PasskeyService`.
///
protocol HasPasskeyService {
    /// The service used to perform passkey registration and authentication through the
    /// Bitwarden SDK.
    var passkeyService: PasskeyService { get }
}
