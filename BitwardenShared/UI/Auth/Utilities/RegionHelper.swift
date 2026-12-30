import BitwardenKit
import BitwardenResources
import Foundation

// MARK: - RegionHelper

/// Helper class with common functionality related to the region selector.
///
class RegionHelper {
    /// Used to perform navigations and showing alert
    let coordinator: AnyCoordinator<AuthRoute, AuthEvent>

    /// The delegate for the processor that is notified when the user saves their environment settings.
    weak var delegate: RegionDelegate?

    /// The service used to get the pre-auth environment URLs.
    let environmentService: EnvironmentService

    // MARK: Initialization

    /// Creates a new `RegionHelper`.
    ///
    /// - Parameters:
    ///   - coordinator: The coordinator that handles navigation.
    ///   - delegate: The delegate for the processor.
    ///   - environmentService: The service used to get the pre-auth environment URLs.
    ///
    init(
        coordinator: AnyCoordinator<AuthRoute, AuthEvent>,
        delegate: RegionDelegate,
        environmentService: EnvironmentService,
    ) {
        self.coordinator = coordinator
        self.delegate = delegate
        self.environmentService = environmentService
    }

    /// Builds an alert for region selection and navigates to the alert.
    ///
    /// - Parameters:
    ///   - title: The title of the alert.
    ///   - currentRegion: The currently selected region.
    ///   - excludingRegions: Regions to omit from the picker. Defaults to empty (all selectable regions shown).
    ///
    func presentRegionSelectorAlert(
        title: String,
        currentRegion: RegionType?,
        excludingRegions: [RegionType] = [],
    ) async {
        let actions = RegionType.userSelectableCases
            .filter { !excludingRegions.contains($0) }
            .map { region in
                AlertAction(title: region.baseURLDescription, style: .default) { _ in
                    if let urls = region.defaultURLs {
                        await self.delegate?.setRegion(region, urls)
                    } else {
                        await self.coordinator.navigate(
                            to: .selfHosted(currentRegion: currentRegion ?? .unitedStates),
                            context: self.delegate,
                        )
                    }
                }
            }
        let cancelAction = AlertAction(title: Localizations.cancel, style: .cancel)
        let alert = Alert(
            title: title,
            message: nil,
            preferredStyle: .actionSheet,
            alertActions: actions + [cancelAction],
        )
        await coordinator.showAlert(alert)
    }

    /// Sets the region to the last used region or default (US).
    ///
    /// - Parameter excludeFedRamp: Whether to use the default region if the last used environment is
    ///   FedRAMP. Defaults to `false`.
    ///
    func loadRegion(excludeFedRamp: Bool = false) async {
        guard let urls = await environmentService.getPreAuthURLs(),
              !(excludeFedRamp && urls.isFedRamp) else {
            await delegate?.setRegion(.unitedStates, .defaultUS)
            return
        }

        await delegate?.setRegion(urls.region, urls)
    }
}

// MARK: - RegionDelegate

/// A delegate of `Region` that is notified when the user saves their environment settings.
///
protocol RegionDelegate: AnyObject {
    /// Sets the region and the URLs to use.
    ///
    /// - Parameters:
    ///   - region: The region to use.
    ///   - urls: The URLs that the app should use for the region.
    ///
    func setRegion(_ region: RegionType, _ urls: EnvironmentURLData) async
}
