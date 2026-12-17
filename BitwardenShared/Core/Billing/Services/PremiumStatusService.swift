import BitwardenKit

// MARK: - PremiumStatusService

/// A service that determines whether an account has access to Premium features.
///
protocol PremiumStatusService: AnyObject { // sourcery: AutoMockable
    /// Returns whether an account has access to Premium features, either personally or via an
    /// enabled organization that grants it.
    ///
    /// - Parameters:
    ///   - userId: The user ID of the account to check. Defaults to the active account if `nil`.
    /// - Returns: Whether the account has access to Premium features.
    ///
    func doesAccountHavePremium(userId: String?) async -> Bool

    /// Returns whether an account has Premium personally (i.e. Premium that the user purchased
    /// themselves), as opposed to Premium granted by an organization.
    ///
    /// - Parameters:
    ///   - userId: The user ID of the account to check. Defaults to the active account if `nil`.
    /// - Returns: Whether the account has Premium personally.
    ///
    func doesAccountHavePremiumPersonally(userId: String?) async -> Bool
}

extension PremiumStatusService {
    /// Returns whether the active account has access to Premium features, either personally or via
    /// an enabled organization that grants it.
    ///
    /// - Returns: Whether the active account has access to Premium features.
    ///
    func doesActiveAccountHavePremium() async -> Bool {
        await doesAccountHavePremium(userId: nil)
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

    /// The service used by the application to report non-fatal errors.
    private let errorReporter: ErrorReporter

    /// The service used to manage syncing and updates to the user's organizations.
    private let organizationService: OrganizationService

    /// The service used to read the Premium status stored with an account.
    private let premiumStatusStateService: PremiumStatusStateService

    // MARK: Initialization

    /// Creates a new `DefaultPremiumStatusService`.
    ///
    /// - Parameters:
    ///   - errorReporter: The service used by the application to report non-fatal errors.
    ///   - organizationService: The service used to manage syncing and updates to the user's organizations.
    ///   - premiumStatusStateService: The service used to read the Premium status stored with an account.
    ///
    init(
        errorReporter: ErrorReporter,
        organizationService: OrganizationService,
        premiumStatusStateService: PremiumStatusStateService,
    ) {
        self.errorReporter = errorReporter
        self.organizationService = organizationService
        self.premiumStatusStateService = premiumStatusStateService
    }

    // MARK: Methods

    func doesAccountHavePremium(userId: String?) async -> Bool {
        do {
            guard try await !premiumStatusStateService.getHasPremiumPersonally(userId: userId) else {
                return true
            }

            let organizations = if let userId {
                try await organizationService.fetchAllOrganizations(userId: userId)
            } else {
                try await organizationService.fetchAllOrganizations()
            }
            return organizations.contains { $0.enabled && $0.usersGetPremium }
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
}
