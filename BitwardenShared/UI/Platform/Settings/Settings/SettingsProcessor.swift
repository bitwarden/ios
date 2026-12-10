import BitwardenKit
import BitwardenResources

// MARK: - SettingsProcessorDelegate

/// A delegate of `SettingsProcessor` that is notified when the settings tab badge needs to be updated.
///
@MainActor
protocol SettingsProcessorDelegate: AnyObject {
    /// Called when the settings tab badge needs to be updated.
    ///
    /// - Parameter badgeValue: The value to display in the settings tab badge.
    ///
    func updateSettingsTabBadge(_ badgeValue: String?)
}

// MARK: - SettingsProcessor

/// The processor used to manage state and handle actions for the settings screen.
///
final class SettingsProcessor: StateProcessor<SettingsState, SettingsAction, SettingsEffect> {
    // MARK: Types

    typealias Services = HasBillingRepository
        & HasBillingService
        & HasConfigService
        & HasEnvironmentService
        & HasErrorReporter
        & HasStateService
        & HasStorefrontService
        & HasVaultRepository

    // MARK: Private Properties

    /// The task used to update the tab's badge count.
    private(set) var badgeUpdateTask: Task<Void, Never>?

    /// The `Coordinator` that handles navigation.
    private let coordinator: AnyCoordinator<SettingsRoute, SettingsEvent>

    /// A delegate of the processor that is notified when the settings tab badge needs to be updated.
    private weak var delegate: SettingsProcessorDelegate?

    /// The helper used to navigate to the Premium upgrade flow.
    lazy var premiumUpgradeHelper: PremiumUpgradeHelper = DefaultPremiumUpgradeHelper(
        services: services,
        coordinator: coordinator,
        setURL: { [weak self] url in self?.state.url = url },
    )

    /// The services used by this processor.
    private var services: Services

    // MARK: Initialization

    /// Creates a new `SettingsProcessor`.
    ///
    /// - Parameters:
    ///   - coordinator: The `Coordinator` that handles navigation.
    ///   - delegate: A delegate of the processor that is notified when the settings tab badge needs
    ///     to be updated.
    ///   - services: The services used by the processor.
    ///   - state: The initial state of the processor.
    ///
    init(
        coordinator: AnyCoordinator<SettingsRoute, SettingsEvent>,
        delegate: SettingsProcessorDelegate,
        services: Services,
        state: SettingsState,
    ) {
        self.coordinator = coordinator
        self.delegate = delegate
        self.services = services
        super.init(state: state)

        // Kick off this task in init so that the tab bar badge will be updated immediately when
        // the tab bar is shown vs once the user navigates to the settings tab. Badge updates
        // require an active account, so this is skipped in pre-login presentation mode.
        if state.presentationMode == .tab {
            badgeUpdateTask = Task { @MainActor [weak self] in
                do {
                    guard let services = self?.services else { return }
                    let isAutofillOffActionCardEnabled: Bool = await services.configService.getFeatureFlag(
                        .autofillOffActionCard,
                    )
                    self?.state.isAutofillOffActionCardEnabled = isAutofillOffActionCardEnabled

                    let publisher = try await services.stateService.settingsBadgePublisher()
                    for await badgeState in publisher.values {
                        self?.delegate?.updateSettingsTabBadge(
                            isAutofillOffActionCardEnabled
                                ? badgeState.badgeValueExcludingAutofill
                                : badgeState.badgeValue,
                        )
                        self?.state.badgeState = badgeState
                    }
                } catch {
                    self?.services.errorReporter.log(error: error)
                }
            }
        }
    }

    deinit {
        badgeUpdateTask?.cancel()
    }

    // MARK: Methods

    override func perform(_ effect: SettingsEffect) async {
        switch effect {
        case .appeared:
            guard state.presentationMode == .tab else { return }
            await updatePlanRow()
            state.shouldShowUpgradedToPremiumActionCard = await services.billingService
                .shouldShowUpgradedToPremiumActionCard()
            await refreshPlanRow()
        case .dismissUpgradedToPremiumActionCard:
            state.shouldShowUpgradedToPremiumActionCard = false
            await services.billingService.setUpgradedToPremiumActionCardDismissed()
        case .planPressed:
            await navigateToPlan()
        }
    }

    override func receive(_ action: SettingsAction) {
        switch action {
        case .aboutPressed:
            coordinator.navigate(to: .about)
        case .accountSecurityPressed:
            coordinator.navigate(to: .accountSecurity)
        case .appearancePressed:
            coordinator.navigate(to: .appearance)
        case .autoFillPressed:
            coordinator.navigate(to: .autoFill)
        case .clearUrl:
            state.url = nil
        case .dismiss:
            coordinator.navigate(to: .dismiss())
        case .learnMoreAboutPremium:
            state.url = ExternalLinksConstants.learnMoreAboutPremium
            state.shouldShowUpgradedToPremiumActionCard = false
            Task { await services.billingService.setUpgradedToPremiumActionCardDismissed() }
        case .otherPressed:
            coordinator.navigate(to: .other)
        case .vaultPressed:
            coordinator.navigate(to: .vault)
        }
    }

    // MARK: Private Methods

    /// Returns whether the plan row can be shown at all, before the user's Premium and subscription
    /// status are considered.
    ///
    /// - Returns: `true` if the environment is not self-hosted and the App Store storefront is in
    ///   the US.
    ///
    private func isPlanRowAvailable() async -> Bool {
        guard await !services.billingService.isSelfHosted() else { return false }
        return await services.storefrontService.isUSStorefront()
    }

    /// Navigates to the appropriate plan screen based on the user's Premium and subscription status.
    ///
    private func navigateToPlan() async {
        if state.premiumTrialDaysLeft != nil || state.isPremiumTrialEnded {
            coordinator.navigate(to: .premiumTrialPlan)
            return
        }

        guard !state.hasPremium else {
            coordinator.navigate(to: .premiumPlan(nil))
            return
        }

        defer { coordinator.hideLoadingOverlay() }
        coordinator.showLoadingOverlay(title: Localizations.loading)

        do {
            let subscription = try await services.billingService.getSubscription()
            if subscription.status.isTroubleState {
                coordinator.navigate(to: .premiumPlan(subscription))
            } else {
                await premiumUpgradeHelper.startInAppPremiumUpgrade(onConfirmed: nil)
            }
        } catch is GetSubscriptionRequestError {
            await premiumUpgradeHelper.startInAppPremiumUpgrade(onConfirmed: nil)
        } catch {
            services.errorReporter.log(error: error)
            await coordinator.showErrorAlert(error: error)
        }
    }

    /// Returns whether the user's reverse Premium trial has ended without the user acknowledging it.
    ///
    /// - Returns: Whether the trial has ended and its end hasn't been acknowledged.
    ///
    private func isPremiumTrialEnded() async -> Bool {
        if await services.billingService.isSelfHosted() {
            return false
        }
        guard case .ended = await services.billingService.premiumTrialState() else {
            return false
        }
        return await !services.billingService.isPremiumTrialEndAcknowledged()
    }

    /// Returns the number of days left in the user's reverse Premium trial.
    ///
    /// - Returns: The number of days left, or `nil` if no trial is running or the environment is
    ///   self-hosted.
    ///
    private func premiumTrialDaysLeft() async -> Int? {
        if await services.billingService.isSelfHosted() {
            return nil
        }
        if case let .active(daysLeft, _) = await services.billingService.premiumTrialState() {
            return daysLeft
        }
        return nil
    }

    /// Refreshes the cached subscription status from the server and updates the plan row again,
    /// for users with personal Premium whose plan row is otherwise available.
    ///
    /// The cached status can be stale when the subscription is removed on the server without a
    /// full sync, so this keeps the plan row from offering a subscription that no longer exists.
    ///
    private func refreshPlanRow() async {
        guard await isPlanRowAvailable(),
              await services.stateService.doesActiveAccountHavePremiumPersonally()
        else {
            return
        }
        await services.billingService.refreshSubscriptionStatus(subscription: nil)
        await updatePlanRow()
    }

    /// Updates `hasPremium`, `showPlanRow`, `showPlanBadge`, and the reverse Premium trial values
    /// from the account's Premium status, its trial, the cached subscription status, and whether
    /// the Plan badge was dismissed.
    ///
    private func updatePlanRow() async {
        let hasPersonalSubscription = await services.billingService.hasPersonalSubscription()
        let hasPremium = await services.stateService.doesActiveAccountHavePremiumBeyondTrial()
        let hasPremiumPersonally = await services.stateService.doesActiveAccountHavePremiumPersonally()
        let isPlanRowAvailable = await isPlanRowAvailable()
        let premiumTrialDaysLeft = await premiumTrialDaysLeft()
        state.hasPremium = hasPremium
        state.isInAppUpgradeAvailable = isPlanRowAvailable
        state.isPremiumTrialEnded = await isPremiumTrialEnded()
        state.premiumTrialDaysLeft = premiumTrialDaysLeft
        // Users whose Premium comes only from their organization (not purchased personally)
        // have no personal subscription to manage or upgrade, so the plan row is hidden for them.
        // The same applies to users with personal Premium whose Stripe subscription doesn't exist.
        let hasPremiumFromOrganizationOnly = hasPremium && !hasPremiumPersonally
        let hasPremiumWithoutSubscription = hasPremiumPersonally && hasPersonalSubscription == false
        let showPlanRowForPlan = isPlanRowAvailable
            && !hasPremiumFromOrganizationOnly
            && !hasPremiumWithoutSubscription
        state.showPlanRow = showPlanRowForPlan || premiumTrialDaysLeft != nil
        let isPlanBadgeDismissed = await services.billingService.isPlanBadgeDismissed()
        state.showPlanBadge = showPlanRowForPlan
            && premiumTrialDaysLeft == nil
            && !hasPremium
            && hasPersonalSubscription != true
            && !isPlanBadgeDismissed
    }
}
