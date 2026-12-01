// swiftlint:disable file_length

import AuthenticationServices
import BitwardenKit
import BitwardenResources
@preconcurrency import BitwardenSdk
import Combine
import Foundation
import OSLog

// swiftlint:disable file_length

// MARK: - MasterPasswordUpdateDelegate

/// A delegate protocol for handling master password updates during registration completion.
///
protocol MasterPasswordUpdateDelegate: AnyObject {
    /// Called when the master password is updated.
    ///
    /// - Parameter password: The new master password.
    ///
    func didUpdateMasterPassword(password: String)
}

// MARK: - CompleteRegistrationError

/// Enumeration of errors that may occur when completing registration for an account.
///
enum CompleteRegistrationError: Error {
    /// The password and password hint match
    case passwordAndHintMatch

    /// The password confirmation is not correct.
    case passwordsDontMatch

    /// The password field is empty.
    case passwordEmpty

    /// The password does not meet the minimum length requirement.
    case passwordIsTooShort

    /// The environment urls to complete the registration are empty
    case preAuthUrlsEmpty
}

// MARK: - CompleteRegistrationProcessor

/// The processor used to manage state and handle actions for the complete registration screen.
///
class CompleteRegistrationProcessor: StateProcessor<// swiftlint:disable:this type_body_length
    CompleteRegistrationState,
    CompleteRegistrationAction,
    CompleteRegistrationEffect,
> {
    // MARK: Types

    typealias Services = HasAccountAPIService
        & HasAuthRepository
        & HasAuthService
        & HasClientService
        & HasConfigService
        & HasEnvironmentService
        & HasErrorReporter
        & HasStateService

    // MARK: Private Properties

    /// The coordinator that handles navigation.
    private let coordinator: AnyCoordinator<AuthRoute, AuthEvent>

    /// The services used by the processor.
    private let services: Services

    // MARK: Initialization

    /// Creates a new `CompleteRegistrationProcessor`.
    ///
    /// - Parameters:
    ///   - coordinator: The coordinator that handles navigation.
    ///   - services: The services used by the processor.
    ///   - state: The initial state of the processor.
    ///
    init(
        coordinator: AnyCoordinator<AuthRoute, AuthEvent>,
        services: Services,
        state: CompleteRegistrationState,
    ) {
        self.coordinator = coordinator
        self.services = services
        super.init(state: state)
    }

    // MARK: Methods

    override func perform(_ effect: CompleteRegistrationEffect) async {
        switch effect {
        case .appeared:
            await setRegion()
            await verifyUserEmail()
        case .completeRegistration:
            await checkPasswordAndCompleteRegistration()
        }
    }

    override func receive(_ action: CompleteRegistrationAction) {
        switch action {
        case .dismiss:
            coordinator.navigate(to: .dismissPresented)
        case let .passwordHintTextChanged(text):
            state.passwordHintText = text
        case let .passwordTextChanged(text):
            state.passwordText = text
            updatePasswordStrength()
        case let .retypePasswordTextChanged(text):
            state.retypePasswordText = text
        case let .toastShown(toast):
            state.toast = toast
        case let .toggleCheckDataBreaches(newValue):
            state.isCheckDataBreachesToggleOn = newValue
        case let .togglePasswordVisibility(newValue):
            state.arePasswordsVisible = newValue
        case .learnMoreTapped:
            coordinator.navigate(
                to: .masterPasswordGuidance,
                context: self,
            )
        case .preventAccountLockTapped:
            coordinator.navigate(to: .preventAccountLock)
        }
    }

    // MARK: Private methods

    /// Shows an alert if the user's password has been found in a data breach.
    /// Also shows an alert if it hasn't, but the password is still weak.
    ///
    /// - Parameter isWeakPassword: Whether the password is weak.
    ///
    private func checkForBreaches(isWeakPassword: Bool) async {
        do {
            coordinator.showLoadingOverlay(title: Localizations.creatingAccount)
            let breachCount = try await services.accountAPIService.checkDataBreaches(password: state.passwordText)

            // If unexposed and strong, complete registration
            guard breachCount > 0 || isWeakPassword else {
                await completeRegistration()
                return
            }

            // If exposed and/or weak, show alert
            coordinator.hideLoadingOverlay()
            let alertType = Alert.PasswordStrengthAlertType(isBreached: breachCount > 0, isWeak: isWeakPassword)
            coordinator.showAlert(.passwordStrengthAlert(alertType) {
                await self.completeRegistration()
            })
        } catch {
            await completeRegistration()
            Logger.processor.error("HIBP network request failed: \(error)")
        }
    }

    /// Checks the password strength and conditionally checks the password against data breaches.
    ///
    /// An alert is shown if the password:
    /// - Is exposed and weak
    /// - is exposed and strong
    /// - is unexposed and weak
    /// - is unchecked against breaches and weak
    /// - is the same as the password hint
    ///
    private func checkPasswordAndCompleteRegistration() async {
        if state.isCheckDataBreachesToggleOn {
            await checkForBreaches(isWeakPassword: state.isWeakPassword)
        } else {
            guard !state.isWeakPassword else {
                coordinator.showAlert(.passwordStrengthAlert(.weak) {
                    await self.completeRegistration()
                })
                return
            }
            await completeRegistration()
        }
    }

    /// Performs an API request to create the user's account.
    private func createAccount() async throws { // swiftlint:disable:this function_body_length
        // The salt must be normalized to match the salt clients use when changing the master
        // password. The email may come from a verification link that was started on another
        // client, so it isn't guaranteed to have been normalized by the start registration screen.
        let salt = state.userEmail.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()

        guard await services.configService.getFeatureFlag(
            .accountEncryptionV2PasswordRegistration,
            isPreAuth: true,
        ) else {
            // V1 path — to be removed with FeatureFlag.accountEncryptionV2PasswordRegistration
            let kdfConfig = KdfConfig.defaultKdfConfig

            let keys = try await services.clientService.auth(isPreAuth: true).makeRegisterKeys(
                email: state.userEmail,
                password: state.passwordText,
                kdf: kdfConfig.sdkKdf,
            )

            let hashedPassword = try await services.clientService.auth(isPreAuth: true).hashPassword(
                email: state.userEmail,
                password: state.passwordText,
                kdfParams: kdfConfig.sdkKdf,
                purpose: .serverAuthorization,
            )

            _ = try await services.accountAPIService.registerFinish(
                body: RegisterFinishRequestModel(
                    email: state.userEmail,
                    emailVerificationToken: state.emailVerificationToken,
                    masterPasswordAuthentication: MasterPasswordAuthenticationDataRequestModel(
                        kdf: kdfConfig,
                        masterPasswordAuthenticationHash: hashedPassword,
                        salt: salt,
                    ),
                    masterPasswordHint: state.passwordHintText,
                    masterPasswordUnlock: MasterPasswordUnlockDataRequestModel(
                        kdf: kdfConfig,
                        masterKeyWrappedUserKey: keys.encryptedUserKey,
                        salt: salt,
                    ),
                    userAsymmetricKeys: KeysRequestModel(
                        encryptedPrivateKey: keys.keys.private,
                        publicKey: keys.keys.public,
                    ),
                ),
            )
            state.didCreateAccount = true
            return
        }

        _ = try await services.clientService.auth(isPreAuth: true)
            .registration()
            .postKeysForUserPasswordRegistration(
                request: UserMasterPasswordRegistrationRequest(
                    email: state.userEmail,
                    salt: salt,
                    masterPassword: state.passwordText,
                    masterPasswordHint: state.passwordHintText.nilIfEmpty,
                    emailVerificationToken: state.emailVerificationToken,
                    salesAssistedToken: nil,
                    organizationUserId: nil,
                    orgInviteToken: nil,
                    orgSponsoredFreeFamilyPlanToken: nil,
                    acceptEmergencyAccessInviteToken: nil,
                    acceptEmergencyAccessId: nil,
                    providerInviteToken: nil,
                    providerUserId: nil,
                    openOrgInvite: nil,
                ),
            )

        state.didCreateAccount = true
    }

    /// Creates the user's account with their provided credentials.
    private func completeRegistration() async {
        defer { coordinator.hideLoadingOverlay() }

        do {
            guard !state.passwordText.isEmpty else { throw CompleteRegistrationError.passwordEmpty }

            guard state.passwordText.count >= Constants.minimumPasswordCharacters else {
                throw CompleteRegistrationError.passwordIsTooShort
            }

            guard state.passwordText == state.retypePasswordText else {
                throw CompleteRegistrationError.passwordsDontMatch
            }

            guard !state.doesMasterPasswordMatchHint else {
                throw CompleteRegistrationError.passwordAndHintMatch
            }

            coordinator.showLoadingOverlay(title: Localizations.creatingAccount)

            try await createAccount()

            try await services.authService.loginWithMasterPassword(
                state.passwordText,
                username: state.userEmail,
                isNewAccount: true,
            )

            try await services.authRepository.unlockVaultWithPassword(password: state.passwordText)

            await coordinator.handleEvent(.didCompleteAuth)
        } catch let error as CompleteRegistrationError {
            showCompleteRegistrationErrorAlert(error)
        } catch {
            guard !state.didCreateAccount else {
                // Re-snapshot using the account's own persisted URLs, not live pre-auth URLs
                // which may have been corrupted since account creation, so a login retry can't
                // resave this account under the wrong server.
                if let activeAccount = try? await services.stateService.getActiveAccount(),
                   let urls = activeAccount.settings.environmentUrls {
                    await services.stateService.setAccountCreationEnvironmentURLs(urls: urls, email: state.userEmail)
                }
                // Dismiss the view and navigate the user to the login screen to complete login.
                coordinator.navigate(to: .dismissWithAction(DismissAction {
                    self.coordinator.navigate(to: .login(username: self.state.userEmail, isNewAccount: true))
                    self.coordinator.showToast(Localizations.accountSuccessfullyCreated)
                }))
                return
            }

            await coordinator.showErrorAlert(error: error) {
                await self.completeRegistration()
            }
        }
    }

    /// Sets the URLs to use if user came from an email link.
    ///
    private func setRegion() async {
        do {
            guard state.fromEmail else {
                return
            }

            guard
                let urls = await services.stateService.getAccountCreationEnvironmentURLs(
                    email: state.userEmail,
                )
            else { throw CompleteRegistrationError.preAuthUrlsEmpty }

            await services.environmentService.setPreAuthURLs(urls: urls)
        } catch let error as CompleteRegistrationError {
            showCompleteRegistrationErrorAlert(error)
        } catch {
            coordinator.showAlert(.defaultAlert(title: Localizations.anErrorHasOccurred))
        }
    }

    /// Shows a `CompleteRegistrationError` alert.
    ///
    /// - Parameter error: The error that occurred.
    ///
    private func showCompleteRegistrationErrorAlert(_ error: CompleteRegistrationError) {
        switch error {
        case .passwordAndHintMatch:
            coordinator.showAlert(.defaultAlert(
                title: Localizations.anErrorHasOccurred,
                message: Localizations.yourPasswordAndHintCannotBeTheSamePleaseChooseADifferentHint,
            ))
        case .passwordsDontMatch:
            coordinator.showAlert(.passwordsDontMatch)
        case .passwordEmpty:
            coordinator.showAlert(.validationFieldRequired(fieldName: Localizations.masterPassword))
        case .passwordIsTooShort:
            coordinator.showAlert(.passwordIsTooShort)
        case .preAuthUrlsEmpty:
            coordinator.showAlert(.defaultAlert(
                title: Localizations.anErrorHasOccurred,
                message: Localizations.theRegionForTheGivenEmailCouldNotBeLoaded,
            ))
        }
    }

    /// Updates state's password strength score based on the user's entered password.
    ///
    private func updatePasswordStrength() {
        guard !state.passwordText.isEmpty else {
            state.passwordStrengthScore = nil
            return
        }
        Task {
            do {
                state.passwordStrengthScore = try await services.authRepository.passwordStrength(
                    email: state.userEmail,
                    password: state.passwordText,
                    isPreAuth: true,
                )
            } catch {
                services.errorReporter.log(error: error)
            }
        }
    }

    /// Verify users email using the provided token
    ///
    private func verifyUserEmail() async {
        // Hide the loading overlay when exiting this method, in case it hasn't been hidden yet.
        defer { coordinator.hideLoadingOverlay() }

        if state.fromEmail {
            coordinator.showLoadingOverlay(title: Localizations.verifying)

            do {
                try await services.accountAPIService.verifyEmailToken(
                    email: state.userEmail,
                    emailVerificationToken: state.emailVerificationToken,
                )
                state.toast = Toast(title: Localizations.emailVerified)
            } catch VerifyEmailTokenRequestError.tokenExpired {
                coordinator.navigate(to: .expiredLink)
            } catch {
                await coordinator.showErrorAlert(error: error) {
                    await self.verifyUserEmail()
                }
            }
        }
    }
}

// MARK: - CompleteRegistrationDelegate

extension CompleteRegistrationProcessor: MasterPasswordUpdateDelegate {
    func didUpdateMasterPassword(password: String) {
        state.passwordText = password
        state.retypePasswordText = password
    }
}
