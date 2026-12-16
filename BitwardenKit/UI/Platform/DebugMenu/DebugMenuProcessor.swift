import BitwardenResources
import BitwardenSdk
import Foundation
import UIKit

// MARK: - DebugMenuProcessor

/// The processor used to manage state and handle actions for the `DebugMenuView`.
///
final class DebugMenuProcessor: StateProcessor<DebugMenuState, DebugMenuAction, DebugMenuEffect> {
    // MARK: Types

    typealias Services = HasConfigService
        & HasDebugStateService
        & HasEnvironmentService
        & HasErrorAlertServices.ErrorAlertServices
        & HasErrorReporter
        & HasServerCommunicationConfigClientSingleton
        & HasTimeProvider

    // MARK: Properties

    /// The `Coordinator` that handles navigation.
    private let coordinator: AnyCoordinator<DebugMenuRoute, Void>

    /// The services used by the processor.
    private let services: Services

    // MARK: Computed Properties

    /// The current feature flags. This requires `FeatureFlag` to have been extended in the executable's
    /// namespace to conform to `CaseIterable`.
    private var currentFeatureFlags: [FeatureFlag] {
        guard let featureFlagType = FeatureFlag.self as? any CaseIterable.Type,
              let flags = featureFlagType.allCases as? [FeatureFlag] else {
            return []
        }
        return flags
    }

    // MARK: Initialization

    /// Initializes a `DebugMenuProcessor`.
    ///
    /// - Parameters:
    ///   - coordinator: The coordinator used for navigation.
    ///   - services: The services used by the processor.
    ///   - state: The state of the debug menu.
    ///
    init(
        coordinator: AnyCoordinator<DebugMenuRoute, Void>,
        services: Services,
        state: DebugMenuState,
    ) {
        self.coordinator = coordinator
        self.services = services
        super.init(state: state)
    }

    // MARK: Methods

    override func receive(_ action: DebugMenuAction) {
        switch action {
        case .addFillAssistRuleTapped:
            coordinator.navigate(to: .addFillAssistRule)
        case .copyUserID:
            copyUserID()
        case .dismissTapped:
            coordinator.navigate(to: .dismiss)
        case .generateCrash:
            preconditionFailure("Generated crash from debug view.")
        case .generateErrorReport:
            services.errorReporter.log(
                error: FlightRecorderError.fileSizeError(
                    NSError(
                        domain: "Generated Error",
                        code: 0,
                        userInfo: [
                            "AdditionalMessage": "Generated error report from debug view.",
                        ],
                    ),
                ),
            )
        case .generateSdkErrorReport:
            services.errorReporter.log(error: BitwardenSdk.BitwardenError.Api(ApiError.Response(
                message: "Generated SDK error report from debug view.",
            )))
        case let .toastShown(toast):
            state.toast = toast
        }
    }

    override func perform(_ effect: DebugMenuEffect) async {
        switch effect {
        case .clearAutofillActionCardDismissal:
            await services.debugStateService.clearAutofillActionCardDismissal()
            state.toast = Toast(title: "Autofill banner dismissal reset")
        case .clearAutofillActionCardOptOut:
            await services.debugStateService.clearAutofillActionCardOptOut()
            state.toast = Toast(title: "Autofill reminder reset")
        case .clearFillAssistCache:
            await clearFillAssistCache()
        case .clearMasterPasswordUnlock:
            await clearMasterPasswordUnlock()
        case .clearSsoCookies:
            await clearSsoCookies()
        case .markAccountSetupOnboardingPending:
            await markAccountSetupOnboardingPending()
        case .refreshFeatureFlags:
            await refreshFlags()
        case let .setPremiumTrial(option):
            await setPremiumTrial(option)
        case let .toggleFeatureFlag(flag, newValue):
            await services.configService.toggleDebugFeatureFlag(
                name: flag,
                newValue: newValue,
            )
            state.featureFlags = await services.configService.getDebugFeatureFlags(currentFeatureFlags)
        case .viewAppeared:
            await fetchFlags()
            state.userID = await services.errorReportBuilder.getUserID()
        }
    }

    // MARK: Private Functions

    /// Clears the active account's cached Fill Assist rules and integrity fingerprint, the same
    /// cleanup that runs automatically on logout, to support re-testing sync/caching behavior
    /// without a full logout/login cycle.
    private func clearFillAssistCache() async {
        do {
            try await services.debugStateService.clearFillAssistCache()
            state.toast = Toast(title: "Fill Assist cache cleared")
        } catch {
            services.errorReporter.log(error: error)
            state.toast = Toast(title: Localizations.somethingWentWrong)
        }
    }

    /// Clears the active account's cached `userDecryptionOptions.masterPasswordUnlock`
    /// so PM-31723's unlock fallback can be re-tested without the multi-step server-downgrade repro.
    private func clearMasterPasswordUnlock() async {
        do {
            try await services.debugStateService.clearMasterPasswordUnlockForActiveAccount()
            state.toast = Toast(title: Localizations.masterPasswordUnlockCleared)
        } catch {
            services.errorReporter.log(error: error)
            state.toast = Toast(title: Localizations.somethingWentWrong)
        }
    }

    /// Clears the SSO cookie value stored in the keychain for the current environment's hostname.
    private func clearSsoCookies() async {
        do {
            guard let webVaultURLHost = services.environmentService.webVaultURL.host else {
                return
            }

            let hostname = await services.serverCommunicationConfigClientSingleton.resolveHostname(
                hostname: webVaultURLHost,
            )

            try await services.configService.clearServerCommunicationCookieValue(hostname: hostname)

            state.toast = Toast(title: Localizations.ssoCookiesCleared)
        } catch {
            services.errorReporter.log(error: error)
        }
    }

    /// Marks account setup onboarding as pending for the active account, so onboarding can be
    /// re-tested by locking and unlocking (or logging in again) without a fresh install.
    private func markAccountSetupOnboardingPending() async {
        do {
            try await services.debugStateService.markAccountSetupOnboardingPendingForActiveAccount()
            state.toast = Toast(title: "Account setup onboarding will show again")
        } catch {
            services.errorReporter.log(error: error)
            state.toast = Toast(title: Localizations.somethingWentWrong)
        }
    }

    /// Moves the active account's reverse Premium trial to the option, or back to the date from the
    /// server if the option is `nil`, so QA can reach each state without changing the server.
    ///
    /// - Parameter option: The point in the trial to move to, or `nil` to reset it.
    ///
    private func setPremiumTrial(_ option: DebugPremiumTrialOption?) async {
        do {
            let endDate = option?.endDate(from: services.timeProvider.presentTime)
            try await services.debugStateService.setDebugPremiumTrialEndDateForActiveAccount(endDate)
            state.toast = Toast(title: option.map { "\($0.title) set" } ?? "Trial reset to the server's date")
        } catch {
            services.errorReporter.log(error: error)
            state.toast = Toast(title: Localizations.somethingWentWrong)
        }
    }

    /// Fetch the current debug feature flags.
    private func fetchFlags() async {
        state.featureFlags = await services.configService.getDebugFeatureFlags(currentFeatureFlags)
    }

    /// Refreshes the feature flags by resetting their local values and fetching the latest configurations.
    private func refreshFlags() async {
        state.featureFlags = await services.configService.refreshDebugFeatureFlags(currentFeatureFlags)
    }

    /// Copies the user ID to the user's clipboard.
    private func copyUserID() {
        guard let id = state.userID else {
            state.toast = Toast(title: Localizations.somethingWentWrong)
            return
        }

        // TODO: PM-21029 - Inject & replace UIPasteboard with PasteboardService
        UIPasteboard.general.string = id
        state.toast = Toast(title: Localizations.userIDCopiedToTheClipboard)
    }
}
