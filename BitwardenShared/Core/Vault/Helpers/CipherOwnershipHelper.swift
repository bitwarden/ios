import BitwardenKit
import BitwardenSdk

// MARK: - CipherOwnershipHelperError

/// Errors thrown by `CipherOwnershipHelper`.
enum CipherOwnershipHelperError: Error, Equatable {
    /// No default collection is available for the organization when personal ownership is disabled.
    case noDefaultCollection

    /// No eligible organization is available for cipher ownership when personal ownership is disabled.
    case noEligibleOrganization
}

// MARK: - ResolvedCipherOwnership

/// The resolved organization and collection ownership for a newly created cipher.
struct ResolvedCipherOwnership: Equatable, Sendable {
    /// The collection IDs to assign to the cipher.
    let collectionIds: [String]

    /// The organization ID that should own the cipher, or `nil` for the user's personal vault.
    let organizationId: String?
}

// MARK: - CipherOwnershipHelper

/// A helper to create cipher views with proper ownership based on policies.
protocol CipherOwnershipHelper { // sourcery: AutoMockable
    /// Creates a `CipherView` from a Fido2 credential with proper organization/collection
    /// ownership based on personal ownership policies and default item settings.
    ///
    /// - Parameter fido2CredentialNewView: The Fido2 credential new view containing the credential data.
    /// - Returns: A `CipherView` configured with the appropriate organization and collection IDs
    ///   based on the user's personal ownership policy and default item settings.
    /// - Throws: `CipherOwnershipHelperError.noEligibleOrganization` if personal ownership is disabled
    ///   but no eligible organization is available.
    func createCipherView(from fido2CredentialNewView: Fido2CredentialNewView) async throws -> CipherView

    /// Resolves the organization and collection ownership for a newly created cipher based on
    /// personal ownership policies and client-local default item settings.
    ///
    /// - Returns: The resolved organization ID and collection IDs.
    /// - Throws: `CipherOwnershipHelperError.noEligibleOrganization` or
    ///   `CipherOwnershipHelperError.noDefaultCollection` when personal ownership is disabled and
    ///   no eligible organization or writable collection can be resolved.
    func resolveOwnership() async throws -> ResolvedCipherOwnership
}

// MARK: - DefaultCipherOwnershipHelper

/// Default implementation of `CipherOwnershipHelper`.
class DefaultCipherOwnershipHelper: CipherOwnershipHelper {
    // MARK: Properties

    /// Helper for loading, validating, and resetting persisted default item preferences.
    private let ownershipDefaults: DefaultItemOwnershipDefaults

    /// The service for managing the polices for the user.
    private let policyService: PolicyService

    /// Provides the present time for cipher creation.
    private let timeProvider: TimeProvider

    /// The repository used to manage vault data.
    private let vaultRepository: VaultRepository

    // MARK: Initialization

    /// Initializes a new `DefaultCipherOwnershipHelper`.
    ///
    /// - Parameters:
    ///   - defaultItemOwnershipStateService: The service used to manage client-local default item
    ///     organization and collection preferences.
    ///   - errorReporter: The service used to log non-fatal errors.
    ///   - policyService: The service for managing the polices for the user.
    ///   - stateService: The service used to access account state and sync status.
    ///   - timeProvider: Provides the present time for cipher creation.
    ///   - vaultRepository: The repository used to manage vault data.
    init(
        defaultItemOwnershipStateService: DefaultItemOwnershipStateService,
        errorReporter: ErrorReporter,
        policyService: PolicyService,
        stateService: StateService,
        timeProvider: TimeProvider,
        vaultRepository: VaultRepository,
    ) {
        ownershipDefaults = DefaultItemOwnershipDefaults(
            defaultItemOwnershipStateService: defaultItemOwnershipStateService,
            errorReporter: errorReporter,
            stateService: stateService,
        )
        self.policyService = policyService
        self.timeProvider = timeProvider
        self.vaultRepository = vaultRepository
    }

    // MARK: Methods

    func createCipherView(from fido2CredentialNewView: Fido2CredentialNewView) async throws -> CipherView {
        let ownership = try await resolveOwnership()
        return CipherView(
            fido2CredentialNewView: fido2CredentialNewView,
            organizationId: ownership.organizationId,
            collectionIds: ownership.collectionIds,
            timeProvider: timeProvider,
        )
    }

    func resolveOwnership() async throws -> ResolvedCipherOwnership {
        let policyOrgIds = await policyService.organizationsApplyingPolicyToUser(.personalOwnership)
        let isPersonalOwnershipDisabled = !policyOrgIds.isEmpty
        let preferences = await ownershipDefaults.loadPreferences()

        guard isPersonalOwnershipDisabled || preferences.savedOrgId != nil else {
            return ResolvedCipherOwnership(collectionIds: [], organizationId: nil)
        }

        let ownershipOptions = try await vaultRepository.fetchCipherOwnershipOptions(includePersonal: false)
        let savedOrgId = await ownershipDefaults.resolveSavedOrganizationId(
            preferences.savedOrgId,
            hasSynced: preferences.hasSynced,
            in: ownershipOptions,
        )

        guard let ownerOrgId = DefaultItemOwnershipDefaults.eligibleOrganizationOwner(
            allowFirstOrgFallback: false,
            in: ownershipOptions,
            policyOrgIds: policyOrgIds,
            savedOrgId: savedOrgId,
        )?.organizationId else {
            if isPersonalOwnershipDisabled {
                throw CipherOwnershipHelperError.noEligibleOrganization
            }
            return ResolvedCipherOwnership(collectionIds: [], organizationId: nil)
        }

        let collections = try await vaultRepository.fetchCollections(includeReadOnly: false)
        let collectionsForOwner = collections.filter { $0.organizationId == ownerOrgId }
        let savedCollectionId = await ownershipDefaults.resolveSavedCollectionId(
            ownerOrgId: ownerOrgId,
            preferences: preferences,
            savedOrgId: savedOrgId,
            writableCollections: collectionsForOwner,
        )

        return try resolveOwnershipResult(
            collectionsForOwner: collectionsForOwner,
            isPersonalOwnershipDisabled: isPersonalOwnershipDisabled,
            ownerOrgId: ownerOrgId,
            savedCollectionId: savedCollectionId,
        )
    }

    // MARK: Private

    /// Resolves the final cipher ownership tuple for the selected organization and its writable
    /// collections.
    ///
    /// - Parameters:
    ///   - collectionsForOwner: Writable collections belonging to `ownerOrgId`.
    ///   - isPersonalOwnershipDisabled: Whether a `.personalOwnership` policy is active.
    ///   - ownerOrgId: The selected organization ID.
    ///   - savedCollectionId: The validated saved default collection ID for `ownerOrgId`, if any.
    /// - Returns: The resolved ownership tuple.
    /// - Throws: `CipherOwnershipHelperError.noDefaultCollection` when personal ownership is
    ///   disabled and no writable collection can be resolved.
    ///
    private func resolveOwnershipResult(
        collectionsForOwner: [CollectionView],
        isPersonalOwnershipDisabled: Bool,
        ownerOrgId: String,
        savedCollectionId: String?,
    ) throws -> ResolvedCipherOwnership {
        if let savedCollectionId {
            return ResolvedCipherOwnership(collectionIds: [savedCollectionId], organizationId: ownerOrgId)
        }

        if isPersonalOwnershipDisabled,
           let defaultCollectionId = collectionsForOwner.first(where: { collection in
               collection.type == .defaultUserCollection
           })?.id {
            return ResolvedCipherOwnership(collectionIds: [defaultCollectionId], organizationId: ownerOrgId)
        }

        if isPersonalOwnershipDisabled {
            throw CipherOwnershipHelperError.noDefaultCollection
        }
        return ResolvedCipherOwnership(collectionIds: [], organizationId: nil)
    }
}
