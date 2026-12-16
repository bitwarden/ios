import BitwardenKitMocks
import BitwardenResources
import BitwardenSdk
import TestHelpers
import XCTest

@testable import BitwardenKit

class DebugMenuProcessorTests: BitwardenTestCase {
    // MARK: Properties

    var configService: MockConfigService!
    var coordinator: MockCoordinator<DebugMenuRoute, Void>!
    var debugStateService: MockDebugStateService!
    var environmentService: MockEnvironmentService!
    var errorReportBuilder: MockErrorReportBuilder!
    var errorReporter: MockErrorReporter!
    var serverCommunicationConfigClientSingleton: MockServerCommunicationConfigClientSingleton!
    var subject: DebugMenuProcessor!
    var timeProvider: MockTimeProvider!

    // MARK: Set Up & Tear Down

    override func setUp() {
        super.setUp()

        configService = MockConfigService()
        coordinator = MockCoordinator<DebugMenuRoute, Void>()
        debugStateService = MockDebugStateService()
        environmentService = MockEnvironmentService.withDefaults()
        errorReportBuilder = MockErrorReportBuilder()
        errorReporter = MockErrorReporter()
        serverCommunicationConfigClientSingleton = MockServerCommunicationConfigClientSingleton()
        timeProvider = MockTimeProvider(.mockTime(Date(year: 2026, month: 12, day: 16)))
        subject = DebugMenuProcessor(
            coordinator: coordinator.asAnyCoordinator(),
            services: ServiceContainer.withMocks(
                configService: configService,
                debugStateService: debugStateService,
                errorReportBuilder: errorReportBuilder,
                environmentService: environmentService,
                errorReporter: errorReporter,
                serverCommunicationConfigClientSingleton: serverCommunicationConfigClientSingleton,
                timeProvider: timeProvider,
            ),
            state: DebugMenuState(featureFlags: []),
        )
    }

    override func tearDown() {
        super.tearDown()

        configService = nil
        coordinator = nil
        debugStateService = nil
        environmentService = nil
        errorReportBuilder = nil
        errorReporter = nil
        serverCommunicationConfigClientSingleton = nil
        subject = nil
        timeProvider = nil
    }

    // MARK: Tests

    /// `receive()` with `.dismissTapped` navigates to the `.dismiss` route.
    @MainActor
    func test_receive_dismissTapped() {
        subject.receive(.dismissTapped)
        XCTAssertEqual(coordinator.routes.last, .dismiss)
    }

    /// `perform(.viewAppeared)` loads the correct feature flags.
    @MainActor
    func test_perform_appeared_loadsFeatureFlags() async {
        XCTAssertTrue(subject.state.featureFlags.isEmpty)

        let flag = DebugMenuFeatureFlag(
            feature: .testFeatureFlag,
            isEnabled: false,
        )

        configService.debugFeatureFlags = [flag]

        await subject.perform(.viewAppeared)

        XCTAssertTrue(subject.state.featureFlags.contains(flag))
    }

    /// `perform(.viewAppeared)` loads the user ID.
    @MainActor
    func test_perform_appeared_loadsUserId() async {
        XCTAssertNil(subject.state.userID)

        errorReportBuilder.getUserIDReturnValue = "12345"
        await subject.perform(.viewAppeared)

        XCTAssertEqual(subject.state.userID, "12345")
    }

    /// `perform(.clearMasterPasswordUnlock)` clears masterPasswordUnlock and shows a success toast.
    @MainActor
    func test_perform_clearMasterPasswordUnlock_success() async {
        await subject.perform(.clearMasterPasswordUnlock)

        XCTAssertTrue(debugStateService.clearMasterPasswordUnlockForActiveAccountCalled)
        XCTAssertEqual(subject.state.toast?.title, Localizations.masterPasswordUnlockCleared)
    }

    /// `perform(.clearMasterPasswordUnlock)` logs an error when the clear operation fails.
    @MainActor
    func test_perform_clearMasterPasswordUnlock_error() async {
        debugStateService.clearMasterPasswordUnlockForActiveAccountThrowableError = BitwardenTestError.example

        await subject.perform(.clearMasterPasswordUnlock)

        XCTAssertTrue(debugStateService.clearMasterPasswordUnlockForActiveAccountCalled)
        XCTAssertEqual(errorReporter.errors.last as? BitwardenTestError, .example)
        XCTAssertEqual(subject.state.toast?.title, Localizations.somethingWentWrong)
    }

    /// `perform(.clearSsoCookies)` clears the SSO cookie and shows a success toast.
    @MainActor
    func test_perform_clearSsoCookies_success() async {
        let resolvedHostname = "vault.resolved.example.com"
        serverCommunicationConfigClientSingleton.resolveHostnameResult = resolvedHostname

        await subject.perform(.clearSsoCookies)

        XCTAssertEqual(
            serverCommunicationConfigClientSingleton.resolveHostnameReceivedHostname,
            environmentService.webVaultURL.host,
        )
        XCTAssertTrue(configService.clearServerCommCookieValueCalled)
        XCTAssertEqual(configService.clearServerCommCookieValueHostname, resolvedHostname)
        XCTAssertEqual(subject.state.toast?.title, Localizations.ssoCookiesCleared)
    }

    /// `perform(.clearSsoCookies)` logs an error when the clear operation fails.
    @MainActor
    func test_perform_clearSsoCookies_error() async {
        let resolvedHostname = "vault.resolved.example.com"
        serverCommunicationConfigClientSingleton.resolveHostnameResult = resolvedHostname
        configService.clearServerCommCookieValueError = BitwardenTestError.example

        await subject.perform(.clearSsoCookies)

        XCTAssertEqual(
            serverCommunicationConfigClientSingleton.resolveHostnameReceivedHostname,
            environmentService.webVaultURL.host,
        )
        XCTAssertTrue(configService.clearServerCommCookieValueCalled)
        XCTAssertEqual(errorReporter.errors.last as? BitwardenTestError, .example)
        XCTAssertNil(subject.state.toast)
    }

    /// `receive(.copyUserID)` copies the user ID to the clipboard.
    @MainActor
    func test_receive_copyUserId_setsUserIdIfAvailable() async {
        let expectedId = "1234567890"
        XCTAssertNil(subject.state.userID)

        errorReportBuilder.getUserIDReturnValue = expectedId
        await subject.perform(.viewAppeared)
        subject.receive(.copyUserID)

        XCTAssertEqual(subject.state.userID, expectedId)
    }

    /// `receive(.copyUserID)` shows a "User id copied to the clipboard" toast if user ID available
    @MainActor
    func test_receive_copyUserId_showsToastIfUserIdAvailable() async {
        XCTAssertNil(subject.state.toast)

        errorReportBuilder.getUserIDReturnValue = "1234567890"
        await subject.perform(.viewAppeared)
        subject.receive(.copyUserID)

        XCTAssertEqual(subject.state.toast?.title, Localizations.userIDCopiedToTheClipboard)
    }

    /// `receive(.copyUserID)` shows a "Something went wrong" toast if no user ID available.
    @MainActor
    func test_receive_copyUserId_showsToastIfUserIdNotAvailable() async {
        XCTAssertNil(subject.state.toast)

        errorReportBuilder.getUserIDReturnValue = nil
        await subject.perform(.viewAppeared)
        subject.receive(.copyUserID)

        XCTAssertEqual(subject.state.toast?.title, Localizations.somethingWentWrong)
    }

    /// `perform(.markAccountSetupOnboardingPending)` marks account setup onboarding as pending and
    /// shows a success toast.
    @MainActor
    func test_perform_markAccountSetupOnboardingPending_success() async {
        await subject.perform(.markAccountSetupOnboardingPending)

        XCTAssertTrue(debugStateService.markAccountSetupOnboardingPendingForActiveAccountCalled)
        XCTAssertEqual(subject.state.toast?.title, "Account setup onboarding will show again")
    }

    /// `perform(.markAccountSetupOnboardingPending)` logs an error and shows an error toast when
    /// marking account setup onboarding as pending fails.
    @MainActor
    func test_perform_markAccountSetupOnboardingPending_error() async {
        debugStateService.markAccountSetupOnboardingPendingForActiveAccountThrowableError =
            BitwardenTestError.example

        await subject.perform(.markAccountSetupOnboardingPending)

        XCTAssertEqual(errorReporter.errors.last as? BitwardenTestError, .example)
        XCTAssertEqual(subject.state.toast?.title, Localizations.somethingWentWrong)
    }

    /// `perform(.refreshFeatureFlags)` refreshes the current feature flags.
    @MainActor
    func test_perform_refreshFeatureFlags() async {
        await subject.perform(.refreshFeatureFlags)
        XCTAssertTrue(configService.refreshDebugFeatureFlagsCalled)
    }

    /// `perform(.setPremiumTrial)` sets the trial end date to 5 days after the present time and
    /// shows a success toast.
    @MainActor
    func test_perform_setPremiumTrial_option() async {
        await subject.perform(.setPremiumTrial(.fiveDaysLeft))

        XCTAssertEqual(
            debugStateService.setDebugPremiumTrialEndDateForActiveAccountReceivedDate,
            Date(year: 2026, month: 12, day: 21),
        )
        XCTAssertEqual(subject.state.toast?.title, "Trial: 5 days left set")
    }

    /// `perform(.setPremiumTrial)` clears the debug trial end date and shows a success toast when
    /// there is no option.
    @MainActor
    func test_perform_setPremiumTrial_reset() async {
        await subject.perform(.setPremiumTrial(nil))

        XCTAssertEqual(debugStateService.setDebugPremiumTrialEndDateForActiveAccountCallsCount, 1)
        XCTAssertNil(debugStateService.setDebugPremiumTrialEndDateForActiveAccountReceivedDate)
        XCTAssertEqual(subject.state.toast?.title, "Trial reset to the server's date")
    }

    /// `perform(.setPremiumTrial)` logs an error and shows an error toast when setting the trial
    /// end date fails.
    @MainActor
    func test_perform_setPremiumTrial_error() async {
        debugStateService.setDebugPremiumTrialEndDateForActiveAccountThrowableError = BitwardenTestError.example

        await subject.perform(.setPremiumTrial(.ended))

        XCTAssertEqual(errorReporter.errors.last as? BitwardenTestError, .example)
        XCTAssertEqual(subject.state.toast?.title, Localizations.somethingWentWrong)
    }

    /// `perform(.toggleFeatureFlag)` changes the state of the feature flag.
    @MainActor
    func test_perform_toggleFeatureFlag() async {
        let flag = DebugMenuFeatureFlag(
            feature: .testFeatureFlag,
            isEnabled: true,
        )

        await subject.perform(
            .toggleFeatureFlag(
                flag.feature.rawValue,
                false,
            ),
        )

        XCTAssertTrue(configService.toggleDebugFeatureFlagCalled)
    }

    /// `receive()` with `.generateErrorReport` sends an error report to the error reporter.
    @MainActor
    func test_receive_generateErrorReport() {
        subject.receive(.generateErrorReport)
        XCTAssertEqual(
            errorReporter.errors[safeIndex: 0] as? FlightRecorderError,
            FlightRecorderError.fileSizeError(
                NSError(
                    domain: "Generated Error",
                    code: 0,
                    userInfo: [
                        "AdditionalMessage": "Generated error report from debug view.",
                    ],
                ),
            ),
        )
    }

    /// `receive()` with `.generateSdkErrorReport` sends an SDK error report to the error reporter.
    @MainActor
    func test_receive_generateSdkErrorReport() {
        subject.receive(.generateSdkErrorReport)
        XCTAssertEqual(
            errorReporter.errors[safeIndex: 0] as? BitwardenSdk.BitwardenError,
            BitwardenSdk.BitwardenError.Api(ApiError.Response(
                message: "Generated SDK error report from debug view.",
            )),
        )
    }

    // MARK: Tests - ToastShown Action

    /// `receive()` with `.toastShown` updates the toast state.
    @MainActor
    func test_receive_toastShown() {
        let toast = Toast(title: "Test Toast")

        subject.receive(.toastShown(toast))

        XCTAssertEqual(subject.state.toast?.title, "Test Toast")
    }

    /// `receive()` with `.toastShown(nil)` clears the toast state.
    @MainActor
    func test_receive_toastShown_nil() {
        subject.state.toast = Toast(title: "Existing Toast")

        subject.receive(.toastShown(nil))

        XCTAssertNil(subject.state.toast)
    }
}
