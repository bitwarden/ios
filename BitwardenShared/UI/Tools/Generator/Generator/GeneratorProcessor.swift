import BitwardenKit
import BitwardenResources
import BitwardenSdk
import OSLog

/// The processor used to manage state and handle actions for the generator screen.
///
final class GeneratorProcessor: StateProcessor<GeneratorState, GeneratorAction, GeneratorEffect> {
    // swiftlint:disable:previous type_body_length

    // MARK: Types

    typealias Services = HasBillingService
        & HasConfigService
        & HasErrorReporter
        & HasGeneratorRepository
        & HasPasteboardService
        & HasPolicyService
        & HasPremiumStatusService
        & HasReviewPromptService
        & HasStateService

    /// The behavior that should be taken after receiving a new action for generating a new value
    /// and persisting it.
    ///
    enum GenerateValueBehavior {
        /// A new value should be generated and saved to the user's password history based on the
        /// `shouldSave` associated value (saving the value only applies to generated passwords).
        /// The `isUserInitiated` associated value is `true` only when the user explicitly asked for
        /// a new value, such as by tapping the regenerate button. Generation that happens in response
        /// to other changes, like editing a field or changing a setting, passes `false`.
        case generateNewValue(isUserInitiated: Bool, shouldSave: Bool)

        /// The existing generated value should be saved without generating a new value. This is
        /// used to generate a new value as the length slider changes, but only save the last
        /// generated value when the slider ends editing.
        case saveExistingValue
    }

    // MARK: Private Properties

    /// The `Coordinator` that handles navigation.
    private let coordinator: AnyCoordinator<GeneratorRoute, Void>

    /// A flag set once the initial generator options have been loaded.
    private(set) var didLoadGeneratorOptions = false

    /// Whether the generator is set to generate a forwarded email alias. Generating one creates an
    /// alias with the user's forwarding service, so it's only done when the user requests it.
    private var isForwardedEmailUsernameGenerator: Bool {
        state.generatorType == .username && state.usernameState.usernameGeneratorType == .forwardedEmail
    }

    /// The most recently generated forwarded email alias and the username options it was generated
    /// with. It's shown again instead of the placeholder while those options are unchanged, since the
    /// alias already exists with the user's forwarding service.
    private var lastForwardedEmailAlias: (value: String, usernameState: GeneratorState.UsernameState)?

    /// The key path of the currently focused text field.
    private var focusedKeyPath: KeyPath<GeneratorState, String>?

    /// The parsed password rules constraint from `state.forcedPasswordRules`, cached after load so
    /// it can be re-applied as floors on every generation without re-parsing the rules string.
    private var forcedPasswordRulesConstraint: PasswordGeneratorRequest?

    /// Whether the slider is currently in editing mode.
    private var isEditingSlider = false

    /// The task used to generate a new value so it can be cancelled if needed.
    private var generateValueTask: Task<Void, Never>?

    /// The task used to load the generator options.
    private var loadGeneratorOptionsTask: Task<Void, Error>?

    /// The services used by this processor.
    private var services: Services

    // MARK: Initialization

    /// Creates a new `GeneratorProcessor`.
    ///
    /// - Parameters:
    ///   - coordinator: The `Coordinator` that handles navigation.
    ///   - services: The services used by the processor.
    ///   - state: The initial state of the processor.
    ///
    init(
        coordinator: AnyCoordinator<GeneratorRoute, Void>,
        services: Services,
        state: GeneratorState,
    ) {
        self.coordinator = coordinator
        self.services = services
        super.init(state: state)

        loadGeneratorOptionsTask = Task {
            try await loadGeneratorOptions()
        }
    }

    // MARK: Methods

    override func perform(_ effect: GeneratorEffect) async {
        switch effect {
        case .appeared:
            await reloadGeneratorOptions()
            if isForwardedEmailUsernameGenerator {
                showLastForwardedEmailAliasOrPlaceholder()
            } else {
                await generateValue(isUserInitiated: false, shouldSavePassword: true)
            }
            await checkLearnGeneratorActionCardEligibility()
            state.shouldShowUpgradedToPremiumActionCard = await services.billingService
                .shouldShowUpgradedToPremiumActionCard()
        case .createLoginPressed:
            await createLogin()
        case .dismissLearnGeneratorActionCard:
            await services.stateService.setLearnGeneratorActionCardStatus(.complete)
            state.isLearnGeneratorActionCardEligible = false
        case .dismissUpgradedToPremiumActionCard:
            state.shouldShowUpgradedToPremiumActionCard = false
            await services.billingService.setUpgradedToPremiumActionCardDismissed()
        case .showLearnGeneratorGuidedTour:
            state.generatorType = .password
            await services.stateService.setLearnGeneratorActionCardStatus(.complete)
            state.isLearnGeneratorActionCardEligible = false
            state.guidedTourViewState.showGuidedTour = true
        }
    }

    override func receive(_ action: GeneratorAction) { // swiftlint:disable:this function_body_length
        var generateValueBehavior: GenerateValueBehavior? = action.shouldGenerateNewValue
            ? .generateNewValue(isUserInitiated: false, shouldSave: true)
            : nil

        switch action {
        case .clearUrl:
            state.url = nil
        case .copyGeneratedValue:
            services.pasteboardService.copy(state.generatedValue)
            state.showCopiedValueToast()
            Task {
                await services.reviewPromptService.trackUserAction(.copiedOrInsertedGeneratedValue)
            }
        case .dismissPressed:
            coordinator.navigate(to: .cancel)
        case let .emailTypeChanged(emailType):
            state.usernameState.updateEmailType(emailType)
        case .fillGeneratedValue:
            guard state.hasGeneratedValue else { break }
            coordinator.navigate(
                to: .complete(
                    type: state.generatorType,
                    value: state.generatedValue,
                ),
            )
            Task {
                await services.reviewPromptService.trackUserAction(.copiedOrInsertedGeneratedValue)
            }
        case let .generatorTypeChanged(generatorType):
            state.generatorType = generatorType
        case .refreshGeneratedValue:
            // Generating a new value happens below. Only alert about empty required fields when
            // the user explicitly asked for a new value.
            generateValueBehavior = .generateNewValue(isUserInitiated: true, shouldSave: true)
        case .showPasswordHistory:
            coordinator.navigate(to: .generatorHistory)
        case let .sliderEditingChanged(_, isEditing):
            isEditingSlider = isEditing
            if !isEditing {
                // When the slider ends editing, save the existing generated value without generating a new one.
                generateValueBehavior = .saveExistingValue
            }
        case let .sliderValueChanged(field, value):
            guard state.shouldGenerateNewValueOnSliderValueChanged(value, keyPath: field.keyPath) else {
                generateValueBehavior = nil
                break
            }
            state[keyPath: field.keyPath] = value
            if isEditingSlider {
                generateValueBehavior = .generateNewValue(isUserInitiated: false, shouldSave: false)
            }
        case let .stepperValueChanged(field, value):
            state[keyPath: field.keyPath] = value
        case let .textFieldFocusChanged(keyPath):
            focusedKeyPath = keyPath
        case let .textFieldIsPasswordVisibleChanged(field, value):
            guard let isPasswordVisibleKeyPath = field.isPasswordVisibleKeyPath else { break }
            state[keyPath: isPasswordVisibleKeyPath] = value
        case let .textValueChanged(field, value):
            // SwiftUI TextField likes to send multiple changes via the binding. So if the text
            // field is equal to the state's value, return early.
            guard value != state[keyPath: field.keyPath] else { return }
            state[keyPath: field.keyPath] = value

            if field.keyPath == \.passwordState.wordSeparator, value.count > 1 {
                state[keyPath: field.keyPath] = String(value.prefix(1))
            }

            if let focusedKeyPath {
                let shouldGenerateNewValue = state.shouldGenerateNewValueOnTextValueChanged(keyPath: focusedKeyPath)
                generateValueBehavior = shouldGenerateNewValue
                    ? .generateNewValue(isUserInitiated: false, shouldSave: true)
                    : nil
            }
        case let .toastShown(newValue):
            state.toast = newValue
        case let .toggleValueChanged(field, isOn):
            state[keyPath: field.keyPath] = isOn
        case let .usernameForwardedEmailServiceChanged(forwardedEmailService):
            state.usernameState.forwardedEmailService = forwardedEmailService
        case let .usernameGeneratorTypeChanged(usernameGeneratorType):
            state.usernameState.usernameGeneratorType = usernameGeneratorType
        case let .guidedTourViewAction(action):
            state.guidedTourViewState.updateStateForGuidedTourViewAction(action)
        case .learnMoreAboutPremium:
            state.url = ExternalLinksConstants.learnMoreAboutPremium
            state.shouldShowUpgradedToPremiumActionCard = false
            Task { await services.billingService.setUpgradedToPremiumActionCardDismissed() }
        }

        if let generateValueBehavior {
            generateValueTask?.cancel()
            generateValueTask = Task {
                switch generateValueBehavior {
                case let .generateNewValue(isUserInitiated, shouldSave):
                    if isForwardedEmailUsernameGenerator, !isUserInitiated {
                        showLastForwardedEmailAliasOrPlaceholder()
                    } else {
                        await generateValue(
                            isUserInitiated: isUserInitiated,
                            shouldSavePassword: shouldSave,
                        )
                    }
                case .saveExistingValue:
                    await saveExistingGeneratedValue()
                }
                await saveGeneratorOptions()
            }
        }
    }

    // MARK: Private

    /// Checks the eligibility of the generator Login action card.
    ///
    private func checkLearnGeneratorActionCardEligibility() async {
        state.isLearnGeneratorActionCardEligible = await services.stateService
            .getLearnGeneratorActionCardStatus() == .incomplete
    }

    /// Navigates to the add login screen, prefilled with the generated value.
    ///
    private func createLogin() async {
        guard state.hasGeneratedValue else { return }

        let newCipherOptions = switch state.generatorType {
        case .passphrase, .password:
            NewCipherOptions(password: state.generatedValue)
        case .username:
            NewCipherOptions(username: state.generatedValue)
        }
        let hasPremium = await services.premiumStatusService.doesActiveAccountHavePremium()
        coordinator.navigate(to: .addLogin(hasPremium: hasPremium, newCipherOptions: newCipherOptions))
    }

    /// Generate a new passphrase.
    ///
    /// - Parameter settings: The passphrase generator settings used to generate a new password.
    ///
    func generatePassphrase(settings: PassphraseGeneratorRequest) async {
        do {
            let passphrase = try await services.generatorRepository.generatePassphrase(
                settings: settings,
            )
            try Task.checkCancellation()
            try await setGeneratedValue(passphrase)
        } catch is CancellationError {
            // No-op: don't log or alert for cancellation errors.
        } catch {
            Logger.application.error("Generator: error generating passphrase: \(error)")
        }
    }

    /// Generate a new password.
    ///
    /// - Parameters:
    ///   - settings: The password generator settings used to generate a new password.
    ///   - shouldSavePassword: Whether the generated password should be saved.
    ///
    func generatePassword(settings: PasswordGeneratorRequest, shouldSavePassword: Bool) async {
        do {
            let password = try await services.generatorRepository.generatePassword(
                settings: settings,
            )
            try Task.checkCancellation()
            try await setGeneratedValue(password, shouldSavePassword: shouldSavePassword)
        } catch is CancellationError {
            // No-op: don't log or alert for cancellation errors.
        } catch {
            await coordinator.showErrorAlert(error: error)
            Logger.application.error("Generator: error generating password: \(error)")
        }
    }

    /// Generate a new username.
    ///
    /// - Parameter isUserInitiated: Whether the user explicitly asked for a new username. If so,
    ///     an alert naming the first empty required field is shown when a username can't be generated.
    ///
    func generateUsername(isUserInitiated: Bool = false) async {
        state.generatedValue = Constants.defaultGeneratedUsername
        do {
            guard let usernameGeneratorRequest = try state.usernameState.usernameGeneratorRequest() else {
                if isUserInitiated, let fieldName = state.usernameState.missingRequiredFieldName {
                    coordinator.showAlert(.validationFieldRequired(fieldName: fieldName))
                }
                return
            }

            let username = try await services.generatorRepository.generateUsername(
                settings: usernameGeneratorRequest,
            )
            try Task.checkCancellation()
            try await setGeneratedValue(username)
        } catch is CancellationError {
            // No-op: don't log or alert for cancellation errors.
        } catch {
            await coordinator.showErrorAlert(error: error)
            Logger.application.error("Generator: error generating username: \(error)")
        }
    }

    /// Generates a new value based on the current settings.
    ///
    /// - Parameters:
    ///   - isUserInitiated: Whether the user explicitly asked for a new value. This is used to
    ///     decide whether to alert about an empty required username field.
    ///   - shouldSavePassword: Whether a generated password should be saved. This is
    ///     ignored if not generating a password.
    ///
    func generateValue(isUserInitiated: Bool, shouldSavePassword: Bool) async {
        do {
            // Wait for the generator options to finish loading before generating a value.
            try await loadGeneratorOptionsTask?.value

            switch state.generatorType {
            case .passphrase, .password:
                let (type, passwordState) = await validatePasswordOptionsAndApplyPolicies()
                // It's possible that applying a policy changes the generator type, so a second
                // switch on the type is needed.
                switch type {
                case .passphrase:
                    await generatePassphrase(settings: passwordState.passphraseGeneratorRequest)
                case .password:
                    await generatePassword(
                        settings: passwordState.passwordGeneratorRequest,
                        shouldSavePassword: shouldSavePassword,
                    )
                case .username:
                    // We shouldn't get here since validating the password options shouldn't switch
                    // to the username generator.
                    await generateUsername()
                }
            case .username:
                await generateUsername(isUserInitiated: isUserInitiated)
            }
        } catch {
            services.errorReporter.log(error: error)
            coordinator.showAlert(.defaultAlert(title: Localizations.anErrorHasOccurred))
        }
    }

    /// Fetches the user's saved generator options and updates the state with the previous selections.
    ///
    func loadGeneratorOptions() async throws {
        let (passwordOptions, isPolicyInEffect) = try await services.generatorRepository
            .getEffectivePasswordGenerationOptions(rules: state.forcedPasswordRules)
        if let rules = state.forcedPasswordRules {
            forcedPasswordRulesConstraint = await services.generatorRepository.passwordRulesRequest(rules: rules)
        }
        state.isPolicyInEffect = isPolicyInEffect
        state.setGeneratorType(passwordGeneratorType: passwordOptions.type)
        state.passwordState.update(with: passwordOptions)

        let usernameOptions = try await services.generatorRepository.getUsernameGenerationOptions()
        state.usernameState.update(with: usernameOptions)
        didLoadGeneratorOptions = true
    }

    /// Re-loads generator options.
    ///
    private func reloadGeneratorOptions() async {
        do {
            try await loadGeneratorOptions()
        } catch {
            services.errorReporter.log(error: error)
        }
    }

    /// Saves the existing generated value to the user's password history.
    ///
    /// This should only be called in the case where we want to save a previously generated value,
    /// which wasn't saved, but now should be saved. This supports generating new passwords as the
    /// length slider moves around but only saves the last password when the slider ends editing.
    ///
    func saveExistingGeneratedValue() async {
        guard state.generatorType == .password else { return }
        do {
            try await saveGeneratedValue(state.generatedValue)
        } catch {
            await coordinator.showErrorAlert(error: error)
            Logger.application.error("Generator: error generating username: \(error)")
        }
    }

    /// Saves the generated value to the user's password history.
    ///
    /// - Parameter value: The generated value to save to the user's password history.
    ///
    func saveGeneratedValue(_ value: String) async throws {
        guard state.savePasswordHistory else { return }
        try await services.generatorRepository.addPasswordHistory(
            PasswordHistoryView(
                password: value,
                lastUsedDate: Date(),
            ),
        )
    }

    /// Saves the user's generation options so their selections can be persisted across app launches.
    ///
    func saveGeneratorOptions() async {
        do {
            switch state.generatorType {
            case .passphrase, .password:
                let passwordOptions = state.passwordState.passwordGenerationOptions(generatorType: state.generatorType)
                try await services.generatorRepository.setPasswordGenerationOptions(passwordOptions)
            case .username:
                try await services.generatorRepository.setUsernameGenerationOptions(
                    state.usernameState.usernameGenerationOptions,
                )
            }
        } catch {
            services.errorReporter.log(error: BitwardenError.generatorOptionsError(error: error))
        }
    }

    /// Sets a newly generated value to the state and saves it to the user's password history.
    ///
    /// - Parameters:
    ///   - value: The generated value.
    ///   - shouldSavePassword: Whether a generated password should be save. This is
    ///     ignored if not generating a password.
    ///
    func setGeneratedValue(_ value: String, shouldSavePassword: Bool = true) async throws {
        state.generatedValue = value
        if isForwardedEmailUsernameGenerator {
            lastForwardedEmailAlias = (value, aliasOptions(state.usernameState))
        }
        if state.generatorType != .username, shouldSavePassword {
            try await saveGeneratedValue(value)
        }
    }

    /// Returns the username options that a forwarded email alias depends on, ignoring display-only
    /// state such as whether the API key is visible.
    ///
    /// - Parameter usernameState: The current username state.
    /// - Returns: The username state with display-only values reset.
    ///
    private func aliasOptions(_ usernameState: GeneratorState.UsernameState) -> GeneratorState.UsernameState {
        var options = usernameState
        options.isAPIKeyVisible = false
        return options
    }

    /// Shows the last generated forwarded email alias if it was generated with the current username
    /// options, otherwise shows the placeholder, without generating a new alias.
    ///
    private func showLastForwardedEmailAliasOrPlaceholder() {
        if let lastForwardedEmailAlias,
           lastForwardedEmailAlias.usernameState == aliasOptions(state.usernameState) {
            state.generatedValue = lastForwardedEmailAlias.value
        } else {
            state.generatedValue = Constants.defaultGeneratedUsername
        }
    }

    /// Validates any password options to ensure the combination of options are valid and applies
    /// any policies to ensure a generated password conforms to the set policies.
    ///
    /// - Returns: A copy of the generator type and validated state, which can be used to generate
    ///     a new password or passphrase.
    ///
    func validatePasswordOptionsAndApplyPolicies() async -> (GeneratorType, GeneratorState.PasswordState) {
        state.passwordState.validateOptions()
        var passwordOptions = state.passwordState.passwordGenerationOptions(generatorType: state.generatorType)
        state.isPolicyInEffect = await (try? services.policyService
            .applyPasswordGenerationPolicy(options: &passwordOptions)) ?? false

        if let rulesConstraint = forcedPasswordRulesConstraint {
            passwordOptions.type = .password
            passwordOptions.overridePasswordType = false
            passwordOptions.apply(rulesConstraint)
        }

        state.setGeneratorType(passwordGeneratorType: passwordOptions.type)
        state.passwordState.update(with: passwordOptions)

        var policyOptions = PasswordGenerationOptions()
        _ = try? await services.policyService.applyPasswordGenerationPolicy(options: &policyOptions)
        state.policyOptions = policyOptions

        // Return the validated state to prevent any race conditions of the state being updated
        // before the value is generated.
        return (state.generatorType, state.passwordState)
    }
} // swiftlint:disable:this file_length
