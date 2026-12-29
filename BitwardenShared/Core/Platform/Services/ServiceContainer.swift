import AuthenticatorBridgeKit
import BitwardenKit
import BitwardenSdk
import UIKit

// swiftlint:disable file_length

/// The `ServiceContainer` contains the list of services used by the app. This can be injected into
/// `Coordinator`s throughout the app which build processors. A `Processor` can define which
/// services it needs access to by defining a typealias containing a list of services.
///
/// For example:
///
///     class ExampleProcessor: StateProcessor<ExampleState, ExampleAction, Void> {
///         typealias Services = HasExampleService
///             & HasExampleRepository
///     }
///
public class ServiceContainer: Services { // swiftlint:disable:this type_body_length
    // MARK: Static properties

    /// The singleton instance of the `ServiceContainer`.
    private static var sharedInstance: ServiceContainer?

    // MARK: Properties

    /// The service used by the application to make API requests.
    let apiService: APIService

    /// Helper used to know app context.
    let appContextHelper: AppContextHelper

    /// The service used by the application to manage the app's ID.
    let appIDService: AppIDService

    /// The service used by the application to get info about the app and device it's running on.
    public let appInfoService: AppInfoService

    /// The application instance (i.e. `UIApplication`), if the app isn't running in an extension.
    let application: Application?

    /// The service used by the application to persist app setting values.
    let appSettingsStore: AppSettingsStore

    /// The mediator to call ``ASSettingsHelper`` functions with additional business logic.
    let asSettingsMediator: ASSettingsMediator

    /// The repository used by the application to manage auth data for the UI layer.
    let authRepository: AuthRepository

    /// The service used by the application to handle authentication tasks.
    let authService: AuthService

    /// The service used by the application to sync TOTP codes with the Authenticator app.
    let authenticatorSyncService: AuthenticatorSyncService?

    /// The service which manages the ciphers exposed to the system for AutoFill suggestions.
    let autofillCredentialService: AutofillCredentialService

    /// The service that tracks whether autofill is on and whether to prompt the user to turn it on.
    let autofillPromptService: AutofillPromptService

    /// The repository used by the application to manage billing data for the UI layer.
    let billingRepository: BillingRepository

    /// The service used by the application to manage billing operations.
    let billingService: BillingService

    /// The repository to manage biometric unlock policies and access controls the user.
    let biometricsRepository: BiometricsRepository

    /// The service used to obtain device biometrics status & data.
    let biometricsService: BiometricsService

    /// The service used by the application to manage camera use.
    let cameraService: CameraService

    /// The service used to parse card text from OCR results.
    let cardTextParser: CardTextParser

    /// The service used to change the user's KDF settings.
    let changeKdfService: ChangeKdfService

    /// A helper to create cipher views with proper ownership based on policies.
    let cipherOwnershipHelper: CipherOwnershipHelper

    /// The service used by the application to manage client certificates for mTLS authentication.
    let clientCertificateService: ClientCertificateService

    /// The service used by the application to handle encryption and decryption tasks.
    let clientService: ClientService

    /// The object used to check environment settings with the SDK before they're saved.
    let clientSettingsValidator: ClientSettingsValidator

    /// The service to get server-specified configuration
    public let configService: ConfigService

    /// The service used by the application to make device API requests.
    let deviceAPIService: DeviceAPIService

    /// The service to make and use the device auth key.
    let deviceAuthKeyService: DeviceAuthKeyService

    /// The service used by the application to manage the environment settings.
    public let environmentService: EnvironmentService

    /// A helper for building an error report containing the details of an error that occurred.
    public let errorReportBuilder: ErrorReportBuilder

    /// The service used by the application to report non-fatal errors.
    public let errorReporter: ErrorReporter

    /// The service used to record and send events.
    let eventService: EventService

    /// The repository to handle exporting ciphers in Credential Exchange Format
    let exportCXFCiphersRepository: ExportCXFCiphersRepository

    /// The service used to export a vault.
    let exportVaultService: ExportVaultService

    /// A store to be used on Fido2 flows to get/save credentials.
    let fido2CredentialStore: Fido2CredentialStore

    /// A helper to be used on Fido2 flows that requires user interaction and extends the capabilities
    /// of the `Fido2UserInterface` from the SDK.
    let fido2UserInterfaceHelper: Fido2UserInterfaceHelper

    /// The repository used by the application to manage fill-assist data.
    let fillAssistRepository: FillAssistRepository

    /// The service used by the application for recording temporary debug logs.
    public let flightRecorder: FlightRecorder

    /// The repository used by the application to manage generator data for the UI layer.
    let generatorRepository: GeneratorRepository

    /// The repository used by the application to manage importing credential in Credential Exchange flow.
    let importCiphersRepository: ImportCiphersRepository

    /// The repository used to manage keychain items.
    let keychainRepository: KeychainRepository

    /// The service used to access & store data on the device keychain.
    let keychainService: KeychainService

    /// The state service that handles language state.
    public let languageStateService: LanguageStateService

    /// The service used by the application to evaluate local auth policies.
    let localAuthService: LocalAuthService

    /// The serviced used to perform app data migrations.
    let migrationService: MigrationService

    /// The service used by the application to read NFC tags.
    let nfcReaderService: NFCReaderService

    /// The service used by the application to access the system's notification center.
    let notificationCenterService: NotificationCenterService

    /// The service used by the application to handle notifications.
    let notificationService: NotificationService

    /// The service used by the application for sharing data with other apps.
    let pasteboardService: PasteboardService

    /// The mediator to execute pending `AppIntent` actions.
    let pendingAppIntentActionMediator: PendingAppIntentActionMediator

    /// The service for managing the polices for the user.
    let policyService: PolicyService

    /// The service used to determine whether an account has access to Premium features.
    let premiumStatusService: PremiumStatusService

    /// The helper used for app rehydration.
    let rehydrationHelper: RehydrationHelper

    /// The service used by the application to manage app review prompts related data.
    let reviewPromptService: ReviewPromptService

    /// The repository used to save password credentials from the system's save-password requests.
    let savePasswordRepository: SavePasswordRepository

    /// The factory to make `SearchProcessorMediator`s.
    let searchProcessorMediatorFactory: SearchProcessorMediatorFactory

    /// The repository used by the application to manage send data for the UI layer.
    public let sendRepository: SendRepository

    /// The service used to handle server communication configuration.
    public let serverCommunicationConfigAPIService: ServerCommunicationConfigAPIService

    /// The lazily-initialized, cached holder for a `ServerCommunicationConfigClientProtocol` instance.
    public let serverCommunicationConfigClientSingleton: ServerCommunicationConfigClientSingleton

    /// The repository used by the application to manage data for the UI layer.
    let settingsRepository: SettingsRepository

    /// The service that manages account timeout between apps.
    public let sharedTimeoutService: SharedTimeoutService

    /// The service used by the application to manage account state.
    let stateService: StateService

    /// The service used for account state manipulation to support testing scenarios.
    public var debugStateService: any DebugStateService { stateService }

    /// The service used by the application to retrieve App Store storefront information.
    let storefrontService: StorefrontService

    /// The service used to handle syncing vault data with the API.
    let syncService: SyncService

    /// The object used by the application to retrieve information about this device.
    let systemDevice: SystemDevice

    /// Factory to create `TextAutofillHelper`s.
    let textAutofillHelperFactory: TextAutofillHelperFactory

    /// Provides the present time for TOTP Code Calculation.
    public let timeProvider: TimeProvider

    /// The service used by the application to manage account access tokens.
    let tokenService: TokenService

    /// The factory to create TOTP expiration managers.
    let totpExpirationManagerFactory: TOTPExpirationManagerFactory

    /// The service used by the application to validate TOTP keys and produce TOTP values.
    let totpService: TOTPService

    /// A service used to handle device trust.
    let trustDeviceService: TrustDeviceService

    /// The service used by the application to generate a two step login URL.
    let twoStepLoginService: TwoStepLoginService

    /// The service used by the application to manage user session state.
    let userSessionStateService: UserSessionStateService

    /// A factory protocol to create `UserVerificationHelper`s.
    let userVerificationHelperFactory: UserVerificationHelperFactory

    /// The repository used by the application to manage vault data for the UI layer.
    let vaultRepository: VaultRepository

    /// The service used by the application to manage vault access.
    let vaultTimeoutService: VaultTimeoutService

    /// The service used by the application to connect to and communicate with the watch app.
    let watchService: WatchService

    // MARK: Initialization

    /// Initialize a `ServiceContainer`.
    ///
    /// - Parameters:
    ///   - apiService: The service used by the application to make API requests.
    ///   - appContextHelper: The helper used to know app context.
    ///   - appIDService: The service used by the application to manage the app's ID.
    ///   - appInfoService: The service used by the application to get info about the app and device
    ///     it's running on.
    ///   - application: The application instance.
    ///   - appSettingsStore: The service used by the application to persist app setting values.
    ///   - asSettingsMediator: The mediator to call ``ASSettingsHelper`` functions with additional business logic.
    ///   - authRepository: The repository used by the application to manage auth data for the UI layer.
    ///   - authService: The service used by the application to handle authentication tasks.
    ///   - authenticatorSyncService: The service used by the application to sync TOTP codes with the Authenticator app.
    ///     This is `nil` in app extensions, which don't sync with the Authenticator app.
    ///   - autofillCredentialService: The service which manages the ciphers exposed to the system
    ///     for AutoFill suggestions.
    ///   - autofillPromptService: The service that tracks whether autofill is on and whether to
    ///     prompt the user to turn it on.
    ///   - billingRepository: The repository used by the application to manage billing data for the UI layer.
    ///   - billingService: The service used by the application to manage billing operations.
    ///   - biometricsRepository: The repository to manage biometric unlock policies and access
    ///     controls for the user.
    ///   - biometricsService: The service used to obtain device biometrics status & data.
    ///   - cameraService: The service used by the application to manage camera use.
    ///   - cardTextParser: The service used to parse card text from OCR results.
    ///   - changeKdfService: The service used to change the user's KDF settings.
    ///   - cipherOwnershipHelper: A helper to create cipher views with proper ownership based on policies.
    ///   - clientCertificateService: The service used by the application to manage client certificates
    ///     for mTLS authentication.
    ///   - clientService: The service used by the application to handle encryption and decryption tasks.
    ///   - clientSettingsValidator: The object used to check environment settings with the SDK before
    ///     they're saved.
    ///   - configService: The service to get server-specified configuration.
    ///   - deviceAPIService: The service used by the application to make device API requests.
    ///   - deviceAuthKeyService: The service to make and use the device auth key.
    ///   - environmentService: The service used by the application to manage the environment settings.
    ///   - errorReportBuilder: A helper for building an error report containing the details of an
    ///     error that occurred.
    ///   - errorReporter: The service used by the application to report non-fatal errors.
    ///   - eventService: The service used to record and send events.
    ///   - exportCXFCiphersRepository: The repository to handle exporting ciphers in Credential Exchange Format.
    ///   - exportVaultService: The service used to export vaults.
    ///   - fido2UserInterfaceHelper: A helper to be used on Fido2 flows that requires user interaction
    ///   and extends the capabilities of the `Fido2UserInterface` from the SDK.
    ///   - fido2CredentialStore: A store to be used on Fido2 flows to get/save credentials.
    ///   - flightRecorder: The service used by the application for recording temporary debug logs.
    ///   - generatorRepository: The repository used by the application to manage generator data for the UI layer.
    ///   - importCiphersRepository: The repository used by the application to manage importing credential
    ///   in Credential Exchange flow.
    ///   - keychainRepository: The repository used to manages keychain items.
    ///   - keychainService: The service used to access & store data on the device keychain.
    ///   - languageStateService: The service for handling language state.
    ///   - localAuthService: The service used by the application to evaluate local auth policies.
    ///   - migrationService: The serviced used to perform app data migrations.
    ///   - nfcReaderService: The service used by the application to read NFC tags.
    ///   - notificationCenterService: The service used by the application to access the system's notification center.
    ///   - notificationService: The service used by the application to handle notifications.
    ///   - pasteboardService: The service used by the application for sharing data with other apps.
    ///   - rehydrationHelper: The helper used for app rehydration.
    ///   - reviewPromptService: The service used by the application to manage app review prompts related data.
    ///   - savePasswordRepository: The repository used to save password credentials from the system's
    ///     save-password requests.
    ///   - pendingAppIntentActionMediator: The mediator to execute pending `AppIntent` actions.
    ///   - policyService: The service for managing the polices for the user.
    ///   - premiumStatusService: The service used to determine whether an account has access to Premium features.
    ///   - searchProcessorMediatorFactory: The factory to make `SearchProcessorMediator`s.
    ///   - sendRepository: The repository used by the application to manage send data for the UI layer.
    ///   - serverCommunicationConfigAPIService: The service used to handle server communication configuration.
    ///   - serverCommunicationConfigClientSingleton: The lazily-initialized, cached holder for a
    ///   `ServerCommunicationConfigClientProtocol` instance.
    ///   - settingsRepository: The repository used by the application to manage data for the UI layer.
    ///   - sharedTimeoutService: The service that manages account timeout between apps.
    ///   - stateService: The service used by the application to manage account state.
    ///   - storefrontService: The service used by the application to retrieve App Store storefront information.
    ///   - syncService: The service used to handle syncing vault data with the API.
    ///   - systemDevice: The object used by the application to retrieve information about this device.
    ///   - textAutofillHelperFactory: Factory to create `TextAutofillHelper`s.
    ///   - timeProvider: Provides the present time for TOTP Code Calculation.
    ///   - tokenService: The service used by the application to manage account access tokens.
    ///   - totpExpirationManagerFactory: The factory to create TOTP expiration managers.
    ///   - totpService: The service used by the application to validate TOTP keys and produce TOTP values.
    ///   - trustDeviceService: The service used to handle device trust.
    ///   - twoStepLoginService: The service used by the application to generate a two step login URL.
    ///   - userSessionStateService: The service used by the application to manage user session state.
    ///   - userVerificationHelperFactory: A factory protocol to create `UserVerificationHelper`s.
    ///   - vaultRepository: The repository used by the application to manage vault data for the UI layer.
    ///   - vaultTimeoutService: The service used by the application to manage vault access.
    ///   - watchService: The service used by the application to connect to and communicate with the watch app.
    ///
    @MainActor
    init( // swiftlint:disable:this function_body_length
        apiService: APIService,
        appContextHelper: AppContextHelper,
        appIDService: AppIDService,
        appInfoService: AppInfoService,
        application: Application?,
        appSettingsStore: AppSettingsStore,
        asSettingsMediator: ASSettingsMediator,
        authRepository: AuthRepository,
        authService: AuthService,
        authenticatorSyncService: AuthenticatorSyncService?,
        autofillCredentialService: AutofillCredentialService,
        autofillPromptService: AutofillPromptService,
        billingRepository: BillingRepository,
        billingService: BillingService,
        biometricsRepository: BiometricsRepository,
        biometricsService: BiometricsService,
        cameraService: CameraService,
        cardTextParser: CardTextParser,
        changeKdfService: ChangeKdfService,
        cipherOwnershipHelper: CipherOwnershipHelper,
        clientCertificateService: ClientCertificateService,
        clientService: ClientService,
        clientSettingsValidator: ClientSettingsValidator,
        configService: ConfigService,
        deviceAPIService: DeviceAPIService,
        deviceAuthKeyService: DeviceAuthKeyService,
        environmentService: EnvironmentService,
        errorReportBuilder: ErrorReportBuilder,
        errorReporter: ErrorReporter,
        eventService: EventService,
        exportCXFCiphersRepository: ExportCXFCiphersRepository,
        exportVaultService: ExportVaultService,
        fido2CredentialStore: Fido2CredentialStore,
        fido2UserInterfaceHelper: Fido2UserInterfaceHelper,
        fillAssistRepository: FillAssistRepository,
        flightRecorder: FlightRecorder,
        generatorRepository: GeneratorRepository,
        importCiphersRepository: ImportCiphersRepository,
        keychainRepository: KeychainRepository,
        keychainService: KeychainService,
        languageStateService: LanguageStateService,
        localAuthService: LocalAuthService,
        migrationService: MigrationService,
        nfcReaderService: NFCReaderService,
        notificationCenterService: NotificationCenterService,
        notificationService: NotificationService,
        pasteboardService: PasteboardService,
        pendingAppIntentActionMediator: PendingAppIntentActionMediator,
        policyService: PolicyService,
        premiumStatusService: PremiumStatusService,
        rehydrationHelper: RehydrationHelper,
        reviewPromptService: ReviewPromptService,
        savePasswordRepository: SavePasswordRepository,
        searchProcessorMediatorFactory: SearchProcessorMediatorFactory,
        sendRepository: SendRepository,
        serverCommunicationConfigAPIService: ServerCommunicationConfigAPIService,
        serverCommunicationConfigClientSingleton: ServerCommunicationConfigClientSingleton,
        settingsRepository: SettingsRepository,
        sharedTimeoutService: SharedTimeoutService,
        stateService: StateService,
        storefrontService: StorefrontService,
        syncService: SyncService,
        systemDevice: SystemDevice,
        textAutofillHelperFactory: TextAutofillHelperFactory,
        timeProvider: TimeProvider,
        tokenService: TokenService,
        totpExpirationManagerFactory: TOTPExpirationManagerFactory,
        totpService: TOTPService,
        trustDeviceService: TrustDeviceService,
        twoStepLoginService: TwoStepLoginService,
        userSessionStateService: UserSessionStateService,
        userVerificationHelperFactory: UserVerificationHelperFactory,
        vaultRepository: VaultRepository,
        vaultTimeoutService: VaultTimeoutService,
        watchService: WatchService,
    ) {
        self.apiService = apiService
        self.appContextHelper = appContextHelper
        self.appIDService = appIDService
        self.appInfoService = appInfoService
        self.application = application
        self.appSettingsStore = appSettingsStore
        self.asSettingsMediator = asSettingsMediator
        self.authRepository = authRepository
        self.authService = authService
        self.authenticatorSyncService = authenticatorSyncService
        self.autofillCredentialService = autofillCredentialService
        self.autofillPromptService = autofillPromptService
        self.billingRepository = billingRepository
        self.billingService = billingService
        self.biometricsRepository = biometricsRepository
        self.biometricsService = biometricsService
        self.cameraService = cameraService
        self.cardTextParser = cardTextParser
        self.changeKdfService = changeKdfService
        self.cipherOwnershipHelper = cipherOwnershipHelper
        self.clientCertificateService = clientCertificateService
        self.clientService = clientService
        self.clientSettingsValidator = clientSettingsValidator
        self.configService = configService
        self.deviceAPIService = deviceAPIService
        self.deviceAuthKeyService = deviceAuthKeyService
        self.environmentService = environmentService
        self.errorReportBuilder = errorReportBuilder
        self.errorReporter = errorReporter
        self.eventService = eventService
        self.exportCXFCiphersRepository = exportCXFCiphersRepository
        self.exportVaultService = exportVaultService
        self.fido2CredentialStore = fido2CredentialStore
        self.fido2UserInterfaceHelper = fido2UserInterfaceHelper
        self.fillAssistRepository = fillAssistRepository
        self.flightRecorder = flightRecorder
        self.generatorRepository = generatorRepository
        self.importCiphersRepository = importCiphersRepository
        self.keychainRepository = keychainRepository
        self.keychainService = keychainService
        self.languageStateService = languageStateService
        self.localAuthService = localAuthService
        self.migrationService = migrationService
        self.nfcReaderService = nfcReaderService
        self.notificationCenterService = notificationCenterService
        self.notificationService = notificationService
        self.pasteboardService = pasteboardService
        self.pendingAppIntentActionMediator = pendingAppIntentActionMediator
        self.policyService = policyService
        self.premiumStatusService = premiumStatusService
        self.rehydrationHelper = rehydrationHelper
        self.reviewPromptService = reviewPromptService
        self.savePasswordRepository = savePasswordRepository
        self.searchProcessorMediatorFactory = searchProcessorMediatorFactory
        self.sendRepository = sendRepository
        self.serverCommunicationConfigAPIService = serverCommunicationConfigAPIService
        self.serverCommunicationConfigClientSingleton = serverCommunicationConfigClientSingleton
        self.settingsRepository = settingsRepository
        self.sharedTimeoutService = sharedTimeoutService
        self.stateService = stateService
        self.storefrontService = storefrontService
        self.syncService = syncService
        self.systemDevice = systemDevice
        self.textAutofillHelperFactory = textAutofillHelperFactory
        self.timeProvider = timeProvider
        self.tokenService = tokenService
        self.totpExpirationManagerFactory = totpExpirationManagerFactory
        self.totpService = totpService
        self.trustDeviceService = trustDeviceService
        self.twoStepLoginService = twoStepLoginService
        self.userSessionStateService = userSessionStateService
        self.userVerificationHelperFactory = userVerificationHelperFactory
        self.vaultRepository = vaultRepository
        self.vaultTimeoutService = vaultTimeoutService
        self.watchService = watchService
    }

    /// A convenience initializer to initialize the `ServiceContainer` with the default services.
    ///
    /// - Parameters:
    ///   - appContext: The context in which the app is running.
    ///   - application: The application instance.
    ///   - errorReporter: The service used by the application to report non-fatal errors.
    ///   - nfcReaderService: The service used by the application to read NFC tags.
    ///
    @MainActor
    public convenience init( // swiftlint:disable:this function_body_length
        appContext: AppContext = .mainApp,
        application: Application? = nil,
        errorReporter: ErrorReporter,
        nfcReaderService: NFCReaderService? = nil,
    ) {
        let appContextHelper = DefaultAppContextHelper(appContext: appContext)

        errorReporter.setAppContext(String(describing: appContext))

        let appSettingsStore = DefaultAppSettingsStore(
            userDefaults: UserDefaults(suiteName: Bundle.main.groupIdentifier)!,
        )
        let appIDService = AppIDService(appIDSettingsStore: appSettingsStore)

        // Create holder for breaking circular dependency.
        // This is set later in this initializer, after configService is created.
        var configServiceHolder: ConfigService?
        defer {
            precondition(configServiceHolder != nil, "`configServiceHolder` needs to be set prior to this defer block.")
        }

        // Create appInfoService with a provider closure that captures the holder.
        // The provider will be called when server version info is needed.
        let appInfoService = DefaultAppInfoService(
            configServiceProvider: { configServiceHolder },
        )

        let dataStore = DataStore(errorReporter: errorReporter)

        let keychainService = DefaultKeychainService()

        let keychainRepositoryFacade = DefaultKeychainServiceFacade(
            appSecAttrAccessGroup: Bundle.main.keychainAccessGroup,
            keychainService: keychainService,
            namespacing: .appScoped(
                appIDService: appIDService,
                appSecAttrService: Bundle.main.appIdentifier,
                storageKeyPrefix: "bwKeyChainStorage",
            ),
        )
        let keychainRepository = DefaultKeychainRepository(
            keychainService: keychainService,
            keychainServiceFacade: keychainRepositoryFacade,
        )
        let timeProvider = CurrentTime()

        let totpExpirationManagerFactory = DefaultTOTPExpirationManagerFactory(timeProvider: timeProvider)

        let stateService = DefaultStateService(
            appSettingsStore: appSettingsStore,
            dataStore: dataStore,
            errorReporter: errorReporter,
            keychainRepository: keychainRepository,
            userSessionKeychainRepository: keychainRepository,
        )

        let asSettingsHelperProxy = DefaultASSettingsHelperProxy()
        let asSettingsMediator = DefaultASSettingsMediator(
            asSettingsHelperProxy: asSettingsHelperProxy,
            stateService: stateService,
            timeProvider: timeProvider,
        )

        let flightRecorder = DefaultFlightRecorder(
            appInfoService: appInfoService,
            errorReporter: errorReporter,
            stateService: stateService,
            timeProvider: timeProvider,
        )
        errorReporter.add(logger: flightRecorder)

        let rehydrationHelper = DefaultRehydrationHelper(
            errorReporter: errorReporter,
            stateService: stateService,
            timeProvider: timeProvider,
        )

        let environmentService = DefaultEnvironmentService(
            environmentStateService: stateService,
            errorReporter: errorReporter,
        )
        let collectionService = DefaultCollectionService(collectionDataStore: dataStore, stateService: stateService)
        let settingsService = DefaultSettingsService(settingsDataStore: dataStore, stateService: stateService)
        let tokenService = DefaultTokenService(
            errorReporter: errorReporter,
            keychainRepository: keychainRepository,
            stateService: stateService,
        )
        let clientCertificateService = DefaultClientCertificateService(
            environmentService: environmentService,
            environmentStateService: stateService,
            errorReporter: errorReporter,
            keychainRepository: keychainRepository,
            stateService: stateService,
        )

        // Create certificate-aware HTTP client
        let certificateHttpClient = CertificateHTTPClient(certificateService: clientCertificateService)

        CipherIconImageLoader.shared.configure(
            certificateService: clientCertificateService,
            errorReporter: errorReporter,
        )

        // Create holder for breaking circular dependency.
        // This is set later in this initializer, after serverCommConfigClientSingletonHolder is created.
        var serverCommConfigClientSingletonHolder: ServerCommunicationConfigClientSingleton?
        defer {
            precondition(
                serverCommConfigClientSingletonHolder != nil,
                "`serverCommConfigClientSingletonHolder` needs to be set prior to this defer block.",
            )
        }

        let userAgentBuilder = UserAgentBuilder(
            appName: "Bitwarden_Mobile",
            appVersion: Bundle.main.appVersion,
            systemDevice: UIDevice.current,
        )
        let apiService = APIService(
            activeAccountStateProvider: stateService,
            appIDService: appIDService,
            client: certificateHttpClient,
            environmentService: environmentService,
            errorReporter: errorReporter,
            flightRecorder: flightRecorder,
            serverCommunicationConfigClientSingleton: { serverCommConfigClientSingletonHolder },
            stateService: stateService,
            tokenService: tokenService,
            userAgentBuilder: userAgentBuilder,
        )

        let errorReportBuilder = DefaultErrorReportBuilder(
            activeAccountStateProvider: stateService,
            appInfoService: appInfoService,
            timeProvider: timeProvider,
        )

        let configService = DefaultConfigService(
            appSettingsStore: appSettingsStore,
            configApiService: apiService,
            errorReporter: errorReporter,
            stateService: stateService,
            timeProvider: timeProvider,
        )
        configServiceHolder = configService

        let cipherService = DefaultCipherService(
            cipherAPIService: apiService,
            cipherDataStore: dataStore,
            errorReporter: errorReporter,
            fileAPIService: apiService,
            stateService: stateService,
        )

        let clientBuilder = DefaultClientBuilder(
            appIDService: appIDService,
            clientCertificateService: clientCertificateService,
            environmentService: environmentService,
            errorReporter: errorReporter,
            flightRecorder: flightRecorder,
            tokenProvider: apiService.accountTokenProvider,
            userAgentBuilder: userAgentBuilder,
        )
        let sdkRepositoryFactory = DefaultSdkRepositoryFactory(
            cipherDataStore: dataStore,
            serverCommunicationConfigStateService: stateService,
            stateService: stateService,
        )
        let clientService = DefaultClientService(
            clientBuilder: clientBuilder,
            configService: configService,
            errorReporter: errorReporter,
            sdkRepositoryFactory: sdkRepositoryFactory,
            sdkStateBridgeStateService: stateService,
            stateService: stateService,
        )

        let biometricsService = DefaultBiometricsService()
        let biometricsRepository = DefaultBiometricsRepository(
            biometricsService: biometricsService,
            keychainService: keychainRepository,
            stateService: stateService,
        )

        let localAuthService = DefaultLocalAuthService()

        let notificationCenterService = DefaultNotificationCenterService()

        let serverCommunicationConfigAPIService = DefaultServerCommunicationConfigAPIService(
            appContextHelper: appContextHelper,
            errorReporter: errorReporter,
            notificationCenterService: notificationCenterService,
        )

        let serverCommunicationConfigClientSingleton = DefaultServerCommunicationConfigClientSingleton(
            clientService: clientService,
            configService: configService,
            environmentService: environmentService,
            errorReporter: errorReporter,
            sdkRepositoryFactory: sdkRepositoryFactory,
            serverCommunicationConfigAPIService: serverCommunicationConfigAPIService,
            serverCommunicationConfigStateService: stateService,
        )
        serverCommConfigClientSingletonHolder = serverCommunicationConfigClientSingleton

        let folderService = DefaultFolderService(
            folderAPIService: apiService,
            folderDataStore: dataStore,
            stateService: stateService,
        )

        let organizationService = DefaultOrganizationService(
            clientService: clientService,
            errorReporter: errorReporter,
            organizationDataStore: dataStore,
            stateService: stateService,
        )

        let premiumStatusService = DefaultPremiumStatusService(
            configService: configService,
            errorReporter: errorReporter,
            organizationService: organizationService,
            premiumStatusStateService: stateService,
            timeProvider: timeProvider,
        )

        let policyService = DefaultPolicyService(
            clientService: clientService,
            configService: configService,
            errorReporter: errorReporter,
            organizationService: organizationService,
            policyDataStore: dataStore,
            stateService: stateService,
        )

        let eventService = DefaultEventService(
            cipherService: cipherService,
            errorReporter: errorReporter,
            eventAPIService: apiService,
            organizationService: organizationService,
            stateService: stateService,
            timeProvider: timeProvider,
        )

        let exportVaultService = DefaultExportVaultService(
            cipherService: cipherService,
            clientService: clientService,
            errorReporter: errorReporter,
            folderService: folderService,
            policyService: policyService,
            stateService: stateService,
            timeProvider: timeProvider,
        )

        let sendService = DefaultSendService(
            errorReporter: errorReporter,
            fileAPIService: apiService,
            sendAPIService: apiService,
            sendDataStore: dataStore,
            stateService: stateService,
        )

        let keyConnectorService = DefaultKeyConnectorService(
            accountAPIService: apiService,
            clientService: clientService,
            configService: configService,
            keyConnectorAPIService: apiService,
            organizationService: organizationService,
            stateService: stateService,
            tokenService: tokenService,
        )

        let sharedKeychainServiceFacade = DefaultKeychainServiceFacade(
            appSecAttrAccessGroup: Bundle.main.sharedAppGroupIdentifier,
            keychainService: keychainService,
            namespacing: .shared,
        )

        let sharedKeychainRepository = DefaultSharedKeychainRepository(
            keychainServiceFacade: sharedKeychainServiceFacade,
        )

        let sharedTimeoutService = DefaultSharedTimeoutService(
            sharedKeychainRepository: sharedKeychainRepository,
            timeProvider: timeProvider,
        )

        let vaultTimeoutService = DefaultVaultTimeoutService(
            biometricsRepository: biometricsRepository,
            clientService: clientService,
            configService: configService,
            errorReporter: errorReporter,
            flightRecorder: flightRecorder,
            policyService: policyService,
            sharedTimeoutService: sharedTimeoutService,
            stateService: stateService,
            timeProvider: timeProvider,
            userSessionStateService: stateService,
        )

        let watchService = DefaultWatchService(
            cipherService: cipherService,
            clientService: clientService,
            environmentService: environmentService,
            errorReporter: errorReporter,
            premiumStatusService: premiumStatusService,
            stateService: stateService,
            vaultTimeoutService: vaultTimeoutService,
        )

        let reviewPromptService = DefaultReviewPromptService(
            appInfoService: appInfoService,
            appVersion: Bundle.main.appVersion,
            stateService: stateService,
        )

        let fillAssistRepository = DefaultFillAssistRepository(
            appSettingsStore: appSettingsStore,
            configService: configService,
            environmentService: environmentService,
            errorReporter: errorReporter,
            fillAssistAPIService: apiService,
            dataFingerprintService: DefaultDataFingerprintService(),
            keychainRepository: keychainRepository,
            stateService: stateService,
            timeProvider: timeProvider,
        )

        let syncService = DefaultSyncService(
            accountAPIService: apiService,
            appContextHelper: appContextHelper,
            cipherService: cipherService,
            clientService: clientService,
            collectionService: collectionService,
            errorReporter: errorReporter,
            fillAssistRepository: fillAssistRepository,
            flightRecorder: flightRecorder,
            folderService: folderService,
            keyConnectorService: keyConnectorService,
            organizationService: organizationService,
            policyService: policyService,
            sendService: sendService,
            settingsService: settingsService,
            stateService: stateService,
            syncAPIService: apiService,
            timeProvider: timeProvider,
            userSessionStateService: stateService,
            vaultTimeoutService: vaultTimeoutService,
        )

        let trustDeviceService = DefaultTrustDeviceService(
            appIDService: appIDService,
            authAPIService: apiService,
            clientService: clientService,
            keychainRepository: keychainRepository,
            stateService: stateService,
        )

        let twoStepLoginService = DefaultTwoStepLoginService(environmentService: environmentService)

        let pasteboardService = DefaultPasteboardService(
            errorReporter: errorReporter,
            stateService: stateService,
        )

        let totpService = DefaultTOTPService(
            clientService: clientService,
            pasteboardService: pasteboardService,
            premiumStatusService: premiumStatusService,
            stateService: stateService,
        )

        let authService = DefaultAuthService(
            accountAPIService: apiService,
            appContextHelper: appContextHelper,
            appIDService: appIDService,
            authAPIService: apiService,
            clientService: clientService,
            configService: configService,
            environmentService: environmentService,
            errorReporter: errorReporter,
            keychainRepository: keychainRepository,
            policyService: policyService,
            stateService: stateService,
            systemDevice: UIDevice.current,
            trustDeviceService: trustDeviceService,
        )

        let changeKdfService = DefaultChangeKdfService(
            accountAPIService: apiService,
            clientService: clientService,
            errorReporter: errorReporter,
            flightRecorder: flightRecorder,
            stateService: stateService,
            syncService: syncService,
        )

        let unlockKeyMaintenanceService = DefaultUnlockKeyMaintenanceService(
            biometricsRepository: biometricsRepository,
            clientService: clientService,
            errorReporter: errorReporter,
            flightRecorder: flightRecorder,
            keychainService: keychainRepository,
            stateService: stateService,
        )

        let authRepository = DefaultAuthRepository(
            accountAPIService: apiService,
            appContextHelper: appContextHelper,
            appIDService: appIDService,
            authService: authService,
            biometricsRepository: biometricsRepository,
            changeKdfService: changeKdfService,
            clientCertificateService: clientCertificateService,
            clientService: clientService,
            configService: configService,
            environmentService: environmentService,
            environmentStateService: stateService,
            errorReporter: errorReporter,
            fillAssistRepository: fillAssistRepository,
            flightRecorder: flightRecorder,
            keychainService: keychainRepository,
            keyConnectorService: keyConnectorService,
            organizationAPIService: apiService,
            organizationService: organizationService,
            organizationUserAPIService: apiService,
            policyService: policyService,
            stateService: stateService,
            syncService: syncService,
            trustDeviceService: trustDeviceService,
            unlockKeyMaintenanceService: unlockKeyMaintenanceService,
            userSessionStateService: stateService,
            vaultTimeoutService: vaultTimeoutService,
        )

        let pendingAppIntentActionMediator = DefaultPendingAppIntentActionMediator(
            authRepository: authRepository,
            errorReporter: errorReporter,
            stateService: stateService,
        )

        let migrationService = DefaultMigrationService(
            appGroupUserDefaults: UserDefaults(suiteName: Bundle.main.groupIdentifier)!,
            appSettingsStore: appSettingsStore,
            errorReporter: errorReporter,
            keychainRepository: keychainRepository,
            keychainService: keychainService,
            userSessionStateService: stateService,
        )

        let billingService = DefaultBillingService(
            billingAPIService: apiService,
            billingStateService: stateService,
            configService: configService,
            environmentService: environmentService,
            errorReporter: errorReporter,
            premiumStatusService: premiumStatusService,
            stateService: stateService,
            syncService: syncService,
            timeProvider: timeProvider,
        )

        let notificationService = DefaultNotificationService(
            appIDService: appIDService,
            authRepository: authRepository,
            authService: authService,
            billingService: billingService,
            configService: configService,
            errorReporter: errorReporter,
            flightRecorder: flightRecorder,
            notificationAPIService: apiService,
            refreshableApiService: apiService,
            stateService: stateService,
            syncService: syncService,
        )

        let generatorRepository = DefaultGeneratorRepository(
            clientService: clientService,
            dataStore: dataStore,
            errorReporter: errorReporter,
            policyService: policyService,
            stateService: stateService,
        )

        let sendRepository = DefaultSendRepository(
            clientService: clientService,
            environmentService: environmentService,
            organizationService: organizationService,
            premiumStatusService: premiumStatusService,
            sendService: sendService,
            stateService: stateService,
            syncService: syncService,
        )

        let settingsRepository = DefaultSettingsRepository(
            clientService: clientService,
            folderService: folderService,
            pasteboardService: pasteboardService,
            stateService: stateService,
            syncService: syncService,
            vaultTimeoutService: vaultTimeoutService,
        )

        let collectionHelper = DefaultCollectionHelper(organizationService: organizationService)

        let fido2UserInterfaceHelper = DefaultFido2UserInterfaceHelper(
            fido2UserVerificationMediator: DefaultFido2UserVerificationMediator(
                authRepository: authRepository,
                stateService: stateService,
                userVerificationHelper: DefaultUserVerificationHelper(
                    authRepository: authRepository,
                    errorReporter: errorReporter,
                    localAuthService: localAuthService,
                ),
                userVerificationRunner: DefaultUserVerificationRunner(),
            ),
        )

        let cipherMatchingHelperFactory = DefaultCipherMatchingHelperFactory(
            configService: configService,
            settingsService: settingsService,
            stateService: stateService,
        )

        let vaultListDirectorStrategyFactory = DefaultVaultListDirectorStrategyFactory(
            cipherService: cipherService,
            collectionService: collectionService,
            fido2UserInterfaceHelper: fido2UserInterfaceHelper,
            folderService: folderService,
            vaultListBuilderFactory: DefaultVaultListSectionsBuilderFactory(
                clientService: clientService,
                collectionHelper: collectionHelper,
                errorReporter: errorReporter,
                premiumStatusService: premiumStatusService,
            ),
            vaultListDataPreparator: DefaultVaultListDataPreparator(
                cipherMatchingHelperFactory: cipherMatchingHelperFactory,
                ciphersClientWrapperService: DefaultCiphersClientWrapperService(
                    clientService: clientService,
                    errorReporter: errorReporter,
                ),
                clientService: clientService,
                configService: configService,
                errorReporter: errorReporter,
                policyService: policyService,
                stateService: stateService,
                vaultListPreparedDataBuilderFactory: DefaultVaultListPreparedDataBuilderFactory(
                    cipherService: cipherService,
                    clientService: clientService,
                    errorReporter: errorReporter,
                    stateService: stateService,
                    timeProvider: timeProvider,
                    totpService: totpService,
                ),
            ),
        )

        let cipherEncryptionMediator = DefaultCipherEncryptionMediator(
            cipherService: cipherService,
            clientService: clientService,
            configService: configService,
        )

        let vaultRepository = DefaultVaultRepository(
            cipherEncryptionMediator: cipherEncryptionMediator,
            cipherMatchingHelperFactory: cipherMatchingHelperFactory,
            cipherService: cipherService,
            clientService: clientService,
            collectionHelper: collectionHelper,
            collectionService: collectionService,
            configService: configService,
            environmentService: environmentService,
            errorReporter: errorReporter,
            fileAPIService: apiService,
            folderService: folderService,
            organizationService: organizationService,
            policyService: policyService,
            premiumStatusService: premiumStatusService,
            settingsService: settingsService,
            stateService: stateService,
            syncService: syncService,
            timeProvider: timeProvider,
            totpService: totpService,
            vaultListDirectorStrategyFactory: vaultListDirectorStrategyFactory,
            vaultTimeoutService: vaultTimeoutService,
        )

        let storefrontService = DefaultStorefrontService()

        let billingRepository = DefaultBillingRepository(
            activeAccountStateProvider: stateService,
            billingService: billingService,
            billingStateService: stateService,
            errorReporter: errorReporter,
            premiumStatusService: premiumStatusService,
            storefrontService: storefrontService,
            timeProvider: timeProvider,
            vaultRepository: vaultRepository,
        )

        let cipherOwnershipHelper = DefaultCipherOwnershipHelper(
            policyService: policyService,
            timeProvider: timeProvider,
            vaultRepository: vaultRepository,
        )

        #if DEBUG
        let fido2CredentialStore = DebuggingFido2CredentialStoreService(
            fido2CredentialStore: Fido2CredentialStoreService(
                cipherService: cipherService,
                clientService: clientService,
                configService: configService,
                errorReporter: errorReporter,
                stateService: stateService,
                syncService: syncService,
            ),
        )
        #else
        let fido2CredentialStore = Fido2CredentialStoreService(
            cipherService: cipherService,
            clientService: clientService,
            configService: configService,
            errorReporter: errorReporter,
            stateService: stateService,
            syncService: syncService,
        )
        #endif

        let deviceAuthKeyService = DefaultDeviceAuthKeyService(
            activeAccountStateProvider: stateService,
            deviceAuthKeychainRepository: keychainRepository,
        )

        let credentialIdentityFactory = DefaultCredentialIdentityFactory()
        let autofillCredentialService = DefaultAutofillCredentialService(
            appContextHelper: appContextHelper,
            cipherService: cipherService,
            clientService: clientService,
            configService: configService,
            credentialIdentityFactory: credentialIdentityFactory,
            deviceAuthKeyService: deviceAuthKeyService,
            errorReporter: errorReporter,
            eventService: eventService,
            fido2CredentialStore: fido2CredentialStore,
            fido2UserInterfaceHelper: fido2UserInterfaceHelper,
            flightRecorder: flightRecorder,
            notificationCenterService: notificationCenterService,
            pasteboardService: pasteboardService,
            premiumStatusService: premiumStatusService,
            stateService: stateService,
            timeProvider: timeProvider,
            totpService: totpService,
            vaultTimeoutService: vaultTimeoutService,
        )

        let savePasswordRepository = DefaultSavePasswordRepository(
            autofillCredentialService: autofillCredentialService,
            errorReporter: errorReporter,
            stateService: stateService,
            timeProvider: timeProvider,
            vaultRepository: vaultRepository,
        )

        let autofillPromptService = DefaultAutofillPromptService(
            activeAccountStateProvider: stateService,
            appContextHelper: appContextHelper,
            asSettingsMediator: asSettingsMediator,
            autofillCredentialService: autofillCredentialService,
            autofillStateService: stateService,
            errorReporter: errorReporter,
            notificationCenterService: notificationCenterService,
            timeProvider: timeProvider,
            vaultTimeoutService: vaultTimeoutService,
        )

        let credentialManagerFactory = DefaultCredentialManagerFactory()
        let cxfCredentialsResultBuilder = DefaultCXFCredentialsResultBuilder()

        let importCiphersRepository = DefaultImportCiphersRepository(
            clientService: clientService,
            credentialManagerFactory: credentialManagerFactory,
            cxfCredentialsResultBuilder: cxfCredentialsResultBuilder,
            importCiphersService: DefaultImportCiphersService(
                importCiphersAPIService: apiService,
            ),
            syncService: syncService,
        )

        let exportCXFCiphersRepository = DefaultExportCXFCiphersRepository(
            cipherService: cipherService,
            clientService: clientService,
            credentialManagerFactory: credentialManagerFactory,
            cxfCredentialsResultBuilder: cxfCredentialsResultBuilder,
            errorReporter: errorReporter,
            exportVaultService: exportVaultService,
            stateService: stateService,
        )

        let userVerificationHelperFactory = DefaultUserVerificationHelperFactory(
            authRepository: authRepository,
            errorReporter: errorReporter,
            localAuthService: localAuthService,
        )

        let textAutofillHelperFactory = DefaultTextAutofillHelperFactory(
            authRepository: authRepository,
            errorReporter: errorReporter,
            eventService: eventService,
            userVerificationHelperFactory: userVerificationHelperFactory,
            vaultRepository: vaultRepository,
        )

        let searchProcessorMediatorFactory = DefaultSearchProcessorMediatorFactory(
            errorReporter: errorReporter,
            vaultRepository: vaultRepository,
        )

        // Authenticator sync only runs in the main app. App extensions don't have access to the
        // shared app group and keychain access group used to share data with the Authenticator app.
        var authenticatorSyncService: AuthenticatorSyncService?
        if appContext == .mainApp {
            let authenticatorDataStore = AuthenticatorBridgeDataStore(
                errorReporter: errorReporter,
                groupIdentifier: Bundle.main.sharedAppGroupIdentifier,
                storeType: .persisted,
            )

            let sharedCryptographyService = DefaultAuthenticatorCryptographyService(
                sharedKeychainRepository: sharedKeychainRepository,
            )

            let authBridgeItemService = DefaultAuthenticatorBridgeItemService(
                cryptoService: sharedCryptographyService,
                dataStore: authenticatorDataStore,
                sharedKeychainRepository: sharedKeychainRepository,
                sharedTimeoutService: sharedTimeoutService,
            )

            // Note: `DefaultAuthenticatorSyncService` gets its own `ClientService` that's separate
            // from what the rest of the app uses. That ensures its vault unlock and syncing doesn't
            // affect anything outside of authenticator syncing.
            let authenticatorClientService = DefaultClientService(
                clientBuilder: clientBuilder,
                configService: configService,
                errorReporter: errorReporter,
                sdkRepositoryFactory: DefaultSdkRepositoryFactory(
                    cipherDataStore: dataStore,
                    serverCommunicationConfigStateService: stateService,
                    stateService: stateService,
                ),
                sdkStateBridgeStateService: stateService,
                stateService: stateService,
            )
            let syncService = DefaultAuthenticatorSyncService(
                authBridgeItemService: authBridgeItemService,
                authenticatorClientService: authenticatorClientService,
                cipherDataStore: dataStore,
                clientService: clientService,
                errorReporter: errorReporter,
                flightRecorder: flightRecorder,
                keychainRepository: keychainRepository,
                organizationService: organizationService,
                sharedKeychainRepository: sharedKeychainRepository,
                stateService: stateService,
                vaultTimeoutService: vaultTimeoutService,
            )
            Task { await syncService.start() }
            authenticatorSyncService = syncService
        }

        self.init(
            apiService: apiService,
            appContextHelper: appContextHelper,
            appIDService: appIDService,
            appInfoService: appInfoService,
            application: application,
            appSettingsStore: appSettingsStore,
            asSettingsMediator: asSettingsMediator,
            authRepository: authRepository,
            authService: authService,
            authenticatorSyncService: authenticatorSyncService,
            autofillCredentialService: autofillCredentialService,
            autofillPromptService: autofillPromptService,
            billingRepository: billingRepository,
            billingService: billingService,
            biometricsRepository: biometricsRepository,
            biometricsService: biometricsService,
            cameraService: DefaultCameraService(),
            cardTextParser: DefaultCardTextParser(),
            changeKdfService: changeKdfService,
            cipherOwnershipHelper: cipherOwnershipHelper,
            clientCertificateService: clientCertificateService,
            clientService: clientService,
            clientSettingsValidator: clientBuilder,
            configService: configService,
            deviceAPIService: apiService,
            deviceAuthKeyService: deviceAuthKeyService,
            environmentService: environmentService,
            errorReportBuilder: errorReportBuilder,
            errorReporter: errorReporter,
            eventService: eventService,
            exportCXFCiphersRepository: exportCXFCiphersRepository,
            exportVaultService: exportVaultService,
            fido2CredentialStore: fido2CredentialStore,
            fido2UserInterfaceHelper: fido2UserInterfaceHelper,
            fillAssistRepository: fillAssistRepository,
            flightRecorder: flightRecorder,
            generatorRepository: generatorRepository,
            importCiphersRepository: importCiphersRepository,
            keychainRepository: keychainRepository,
            keychainService: keychainService,
            languageStateService: stateService,
            localAuthService: localAuthService,
            migrationService: migrationService,
            nfcReaderService: nfcReaderService ?? NoopNFCReaderService(),
            notificationCenterService: notificationCenterService,
            notificationService: notificationService,
            pasteboardService: pasteboardService,
            pendingAppIntentActionMediator: pendingAppIntentActionMediator,
            policyService: policyService,
            premiumStatusService: premiumStatusService,
            rehydrationHelper: rehydrationHelper,
            reviewPromptService: reviewPromptService,
            savePasswordRepository: savePasswordRepository,
            searchProcessorMediatorFactory: searchProcessorMediatorFactory,
            sendRepository: sendRepository,
            serverCommunicationConfigAPIService: serverCommunicationConfigAPIService,
            serverCommunicationConfigClientSingleton: serverCommunicationConfigClientSingleton,
            settingsRepository: settingsRepository,
            sharedTimeoutService: sharedTimeoutService,
            stateService: stateService,
            storefrontService: storefrontService,
            syncService: syncService,
            systemDevice: UIDevice.current,
            textAutofillHelperFactory: textAutofillHelperFactory,
            timeProvider: timeProvider,
            tokenService: tokenService,
            totpExpirationManagerFactory: totpExpirationManagerFactory,
            totpService: totpService,
            trustDeviceService: trustDeviceService,
            twoStepLoginService: twoStepLoginService,
            userSessionStateService: stateService,
            userVerificationHelperFactory: userVerificationHelperFactory,
            vaultRepository: vaultRepository,
            vaultTimeoutService: vaultTimeoutService,
            watchService: watchService,
        )
    }

    // MARK: Static methods

    /// Creates a singleton instance of the `ServiceContainer` or returns one if it has already been created.
    /// - Parameters:
    ///   - appContext: The context in which the app is running.
    ///   - application: The application instance.
    ///   - errorReporter: The closure to get a service used by the application to report non-fatal errors.
    ///   - nfcReaderService: The closure to get a service used by the application to read NFC tags.
    /// - Returns: Singleton `ServiceContainer`.
    @MainActor
    public static func shared(
        appContext: AppContext = .mainApp,
        application: Application? = nil,
        errorReporter: () -> ErrorReporter,
        nfcReaderService: () -> NFCReaderService? = { nil },
    ) -> ServiceContainer {
        if let sharedInstance {
            return sharedInstance
        }

        let serviceContainer = ServiceContainer(
            appContext: appContext,
            application: application,
            errorReporter: errorReporter(),
            nfcReaderService: nfcReaderService(),
        )
        sharedInstance = serviceContainer
        return serviceContainer
    }
}

extension ServiceContainer {
    // MARK: Properties

    var accountAPIService: AccountAPIService {
        apiService
    }

    var authAPIService: AuthAPIService {
        apiService
    }

    var billingAPIService: BillingAPIService {
        apiService
    }

    var configAPIService: ConfigAPIService {
        apiService
    }

    var fileAPIService: FileAPIService {
        apiService
    }

    var fillAssistAPIService: FillAssistAPIService {
        apiService
    }

    var organizationAPIService: OrganizationAPIService {
        apiService
    }

    // MARK: Methods

    /// Gets the mediator to be used by an App Intent.
    public func getAppIntentMediator() -> AppIntentMediator {
        DefaultAppIntentMediator(
            authRepository: authRepository,
            configService: configService,
            errorReporter: errorReporter,
            generatorRepository: generatorRepository,
            stateService: stateService,
        )
    }
}
