import BitwardenKit
import Foundation

/// The default implementation of a container that provides the services used by the application.
///
public class ServiceContainer: Services {
    // MARK: Properties

    /// A helper for building an error report containing the details of an error that occurred.
    public let errorReportBuilder: ErrorReportBuilder

    /// The service used to perform passkey registration and authentication through the
    /// Bitwarden SDK.
    public let passkeyService: PasskeyService

    // MARK: Initialization

    /// Initialize a `ServiceContainer`.
    ///
    /// - Parameters:
    ///   - errorReportBuilder: A helper for building an error report containing the details of an
    ///     error that occurred.
    ///   - passkeyService: The service used to perform passkey registration and
    ///     authentication through the Bitwarden SDK.
    public init(
        errorReportBuilder: ErrorReportBuilder,
        passkeyService: PasskeyService,
    ) {
        self.errorReportBuilder = errorReportBuilder
        self.passkeyService = passkeyService
    }

    public convenience init() {
        let appInfoService = DefaultAppInfoService(configServiceProvider: { nil })
        let stateService = DefaultStateService()
        let timeProvider = CurrentTime()

        let errorReportBuilder = DefaultErrorReportBuilder(
            activeAccountStateProvider: stateService,
            appInfoService: appInfoService,
            timeProvider: timeProvider,
        )

        let appIDService = AppIDService(appIDSettingsStore: DefaultAppSettingsStore())
        let cipherStorageService = DefaultCipherStorageService()
        let keychainServiceFacade = DefaultKeychainServiceFacade(
            appSecAttrAccessGroup: Bundle.main.groupIdentifier,
            keychainService: DefaultKeychainService(),
            namespacing: .appScoped(
                appIDService: appIDService,
                appSecAttrService: Bundle.main.appIdentifier,
                storageKeyPrefix: Constants.keychainStorageKeyPrefix,
            ),
        )
        let clientService = DefaultClientService(
            cipherStorageService: cipherStorageService,
            keychainServiceFacade: keychainServiceFacade,
        )
        let passkeyService = DefaultPasskeyService(
            cipherStorageService: cipherStorageService,
            clientService: clientService,
        )

        self.init(
            errorReportBuilder: errorReportBuilder,
            passkeyService: passkeyService,
        )
    }
}
