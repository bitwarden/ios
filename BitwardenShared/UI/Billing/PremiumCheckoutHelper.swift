import BitwardenKit
import BitwardenResources
import Combine
import Foundation

// MARK: - PremiumCheckoutHelperDelegate

/// A delegate for `PremiumCheckoutHelper` to start a web authentication session for Stripe checkout.
///
@MainActor
protocol PremiumCheckoutHelperDelegate: AnyObject { // sourcery: AutoMockable
    /// Starts an `ASWebAuthenticationSession` for the Stripe checkout and returns the result.
    ///
    /// - Parameter url: The Stripe checkout URL to open.
    /// - Returns: `.success(callbackURL)` if Stripe redirected back, or `.failure` if canceled or an error occurred.
    ///
    func performCheckoutWebAuthSession(url: URL) async -> Result<URL, Error>
}

// MARK: - PremiumCheckoutHelper

/// A helper that runs the Stripe checkout for Premium.
///
@MainActor
final class PremiumCheckoutHelper {
    // MARK: Types

    typealias Services = HasBillingService
        & HasErrorReporter

    // MARK: Properties

    /// A closure called when the checkout session starts or stops loading.
    var onLoadingChanged: ((Bool) -> Void)?

    /// A closure called when the checkout ends with the upgrade still pending. When it is `nil`,
    /// the screen that started the checkout shows the pending alert itself.
    var onPending: (() -> Void)?

    // MARK: Private Properties

    /// The coordinator used to manage navigation.
    private let coordinator: AnyCoordinator<BillingRoute, Void>

    /// A delegate used to start the Stripe web authentication session.
    private weak var delegate: PremiumCheckoutHelperDelegate?

    /// Cancellable for the Premium checkout status subscription.
    private var premiumStatusChangedCancellable: AnyCancellable?

    /// The services used by this helper.
    private let services: Services

    // MARK: Initialization

    /// Initializes a `PremiumCheckoutHelper`.
    ///
    /// - Parameters:
    ///   - coordinator: The coordinator used for navigation.
    ///   - delegate: The delegate used to start the Stripe web authentication session.
    ///   - services: The services used by this helper.
    ///
    init(
        coordinator: AnyCoordinator<BillingRoute, Void>,
        delegate: PremiumCheckoutHelperDelegate?,
        services: Services,
    ) {
        self.coordinator = coordinator
        self.delegate = delegate
        self.services = services
    }

    // MARK: Methods

    /// Creates a checkout session, opens it via `ASWebAuthenticationSession`, and handles the result.
    ///
    func startCheckout() async {
        do {
            onLoadingChanged?(true)
            coordinator.showLoadingOverlay(title: Localizations.openingCheckout)
            let url = try await services.billingService.createCheckoutSession()
            coordinator.hideLoadingOverlay()
            onLoadingChanged?(false)
            subscribeToPremiumCheckoutStatus()
            switch await delegate?.performCheckoutWebAuthSession(url: url) {
            case let .success(callbackURL)?:
                await handleCheckoutCallback(callbackURL)
            case let .failure(error)? where !(error is CancellationError):
                services.errorReporter.log(error: error)
                coordinator.showAlert(.paymentNotReceivedYet {
                    await self.startCheckout()
                })
            default:
                coordinator.showAlert(.paymentNotReceivedYet {
                    await self.startCheckout()
                })
            }
        } catch {
            coordinator.hideLoadingOverlay()
            onLoadingChanged?(false)
            services.errorReporter.log(error: error)
            coordinator.showAlert(.secureCheckoutDidntLoad {
                await self.startCheckout()
            })
        }
    }

    /// Retries the pending upgrade and follows the result of the retry.
    ///
    func retryPendingUpgrade() async {
        subscribeToPremiumCheckoutStatus()
        await services.billingService.retryPendingUpgrade()
    }

    // MARK: Private Methods

    /// Routes the Stripe callback URL to the appropriate billing service method.
    ///
    private func handleCheckoutCallback(_ callbackURL: URL) async {
        let components = URLComponents(url: callbackURL, resolvingAgainstBaseURL: false)
        let result = components?.queryItems?.first(where: { item in
            item.name == BitwardenDeepLinkConstants.PremiumCheckoutResultQuery.parameterName
        })?.value

        if callbackURL.host == BitwardenDeepLinkConstants.premiumCheckoutResultHost,
           result == BitwardenDeepLinkConstants.PremiumCheckoutResultQuery.successValue {
            await services.billingService.premiumCheckoutSucceeded()
        } else {
            services.billingService.premiumCheckoutCanceled()
        }
    }

    /// Subscribes to Premium checkout status updates and reacts accordingly.
    ///
    private func subscribeToPremiumCheckoutStatus() {
        premiumStatusChangedCancellable = services.billingService
            .premiumCheckoutStatusPublisher()
            .receive(on: DispatchQueue.main)
            .sink { [weak self] status in
                guard let self else { return }
                switch status {
                case .canceled:
                    coordinator.showAlert(.paymentNotReceivedYet {
                        await self.startCheckout()
                    })
                case .syncing:
                    coordinator.showLoadingOverlay(title: Localizations.confirmingYourUpgrade)
                case .confirmed:
                    premiumStatusChangedCancellable = nil
                    coordinator.hideLoadingOverlay()
                    coordinator.navigate(to: .premiumUpgradeComplete)
                case .pending:
                    premiumStatusChangedCancellable = nil
                    coordinator.hideLoadingOverlay()
                    onPending?()
                }
            }
    }
}
