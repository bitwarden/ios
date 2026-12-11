import BitwardenKit

// MARK: - PremiumStatusService

/// A service that determines whether an account has access to Premium features.
///
protocol PremiumStatusService: AnyObject { // sourcery: AutoMockable
    /// Returns whether an account has access to Premium features, either personally, via an
    /// enabled organization that grants it, or through a running reverse Premium trial.
    ///
    /// - Parameters:
    ///   - userId: The user ID of the account to check. Defaults to the active account if `nil`.
    /// - Returns: Whether the account has access to Premium features.
    ///
    func doesAccountHavePremium(userId: String?) async -> Bool

    /// Returns whether an account has Premium that outlasts a reverse Premium trial, either
    /// personally or via an enabled organization that grants it. An account whose only Premium
    /// access is a running trial is still a Free account for purposes of upgrading.
    ///
    /// - Parameters:
    ///   - userId: The user ID of the account to check. Defaults to the active account if `nil`.
    /// - Returns: Whether the account has Premium personally or from an organization.
    ///
    func doesAccountHavePremiumBeyondTrial(userId: String?) async -> Bool

    /// Returns whether an account has Premium personally (i.e. Premium that the user purchased
    /// themselves), as opposed to Premium granted by an organization.
    ///
    /// - Parameters:
    ///   - userId: The user ID of the account to check. Defaults to the active account if `nil`.
    /// - Returns: Whether the account has Premium personally.
    ///
    func doesAccountHavePremiumPersonally(userId: String?) async -> Bool

    /// Returns the state of an account's reverse Premium trial. An account has no trial while the
    /// trial's feature flag is off or once it has Premium personally.
    ///
    /// - Parameters:
    ///   - userId: The user ID of the account to check. Defaults to the active account if `nil`.
    /// - Returns: The state of the account's reverse Premium trial.
    ///
    func premiumTrialState(userId: String?) async -> PremiumTrialState
}

extension PremiumStatusService {
    /// Returns whether the active account has access to Premium features, either personally, via
    /// an enabled organization that grants it, or through a running reverse Premium trial.
    ///
    /// - Returns: Whether the active account has access to Premium features.
    ///
    func doesActiveAccountHavePremium() async -> Bool {
        await doesAccountHavePremium(userId: nil)
    }

    /// Returns whether the active account has Premium that outlasts a reverse Premium trial,
    /// either personally or via an enabled organization that grants it.
    ///
    /// - Returns: Whether the active account has Premium personally or from an organization.
    ///
    func doesActiveAccountHavePremiumBeyondTrial() async -> Bool {
        await doesAccountHavePremiumBeyondTrial(userId: nil)
    }

    /// Returns whether the active account has Premium personally (i.e. Premium that the user
    /// purchased themselves), as opposed to Premium granted by an organization.
    ///
    /// - Returns: Whether the active account has Premium personally.
    ///
    func doesActiveAccountHavePremiumPersonally() async -> Bool {
        await doesAccountHavePremiumPersonally(userId: nil)
    }
}

// MARK: - DefaultPremiumStatusService

/// The default implementation of `PremiumStatusService`.
///
class DefaultPremiumStatusService: PremiumStatusService {
    // MARK: Properties

    /// The service to get server-specified configuration.
    private let configService: ConfigService

    /// The service used by the application to report non-fatal errors.
    private let errorReporter: ErrorReporter

    /// The service used to manage syncing and updates to the user's organizations.
    private let organizationService: OrganizationService

    /// The service used to read the Premium status stored with an account.
    private let premiumStatusStateService: PremiumStatusStateService

    /// The service used to get the present time.
    private let timeProvider: TimeProvider

    // MARK: Initialization

    /// Creates a new `DefaultPremiumStatusService`.
    ///
    /// - Parameters:
    ///   - configService: The service to get server-specified configuration.
    ///   - errorReporter: The service used by the application to report non-fatal errors.
    ///   - organizationService: The service used to manage syncing and updates to the user's organizations.
    ///   - premiumStatusStateService: The service used to read the Premium status stored with an account.
    ///   - timeProvider: The service used to get the present time.
    ///
    init(
        configService: ConfigService,
        errorReporter: ErrorReporter,
        organizationService: OrganizationService,
        premiumStatusStateService: PremiumStatusStateService,
        timeProvider: TimeProvider,
    ) {
        self.configService = configService
        self.errorReporter = errorReporter
        self.organizationService = organizationService
        self.premiumStatusStateService = premiumStatusStateService
        self.timeProvider = timeProvider
    }

    // MARK: Methods

    func doesAccountHavePremium(userId: String?) async -> Bool {
        do {
            guard try await !premiumStatusStateService.getHasPremiumPersonally(userId: userId) else {
                return true
            }
            if try await storedPremiumTrialState(userId: userId).isActive {
                return true
            }
            return try await hasPremiumFromOrganization(userId: userId)
        } catch {
            errorReporter.log(error: error)
            return false
        }
    }

    func doesAccountHavePremiumBeyondTrial(userId: String?) async -> Bool {
        do {
            guard try await !premiumStatusStateService.getHasPremiumPersonally(userId: userId) else {
                return true
            }
            return try await hasPremiumFromOrganization(userId: userId)
        } catch {
            errorReporter.log(error: error)
            return false
        }
    }

    func doesAccountHavePremiumPersonally(userId: String?) async -> Bool {
        do {
            return try await premiumStatusStateService.getHasPremiumPersonally(userId: userId)
        } catch {
            errorReporter.log(error: error)
            return false
        }
    }

    func premiumTrialState(userId: String?) async -> PremiumTrialState {
        do {
            guard try await !premiumStatusStateService.getHasPremiumPersonally(userId: userId) else {
                return .noTrial
            }
            return try await storedPremiumTrialState(userId: userId)
        } catch {
            errorReporter.log(error: error)
            return .noTrial
        }
    }

    // MARK: Private

    /// Returns whether one of an account's enabled organizations grants Premium.
    ///
    /// - Parameter userId: The user ID of the account to check. Defaults to the active account if `nil`.
    /// - Returns: Whether an enabled organization grants the account Premium.
    ///
    private func hasPremiumFromOrganization(userId: String?) async throws -> Bool {
        let organizations = if let userId {
            try await organizationService.fetchAllOrganizations(userId: userId)
        } else {
            try await organizationService.fetchAllOrganizations()
        }
        return organizations.contains { $0.enabled && $0.usersGetPremium }
    }

    /// Returns the state of the reverse Premium trial stored with an account, without regard to
    /// whether the account has Premium personally. There is no trial while the trial's feature
    /// flag is off.
    ///
    /// - Parameter userId: The user ID of the account to check. Defaults to the active account if `nil`.
    /// - Returns: The state of the trial stored with the account.
    ///
    private func storedPremiumTrialState(userId: String?) async throws -> PremiumTrialState {
        guard await configService.getFeatureFlag(.reversePremiumTrial) else { return .noTrial }
        return try await PremiumTrialState(
            endDate: premiumStatusStateService.getPremiumTrialEndDate(userId: userId),
            now: timeProvider.presentTime,
        )
    }
}
