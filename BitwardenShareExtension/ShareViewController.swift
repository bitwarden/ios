import BitwardenKit
import BitwardenResources
import BitwardenShared
import Social
import UIKit

// MARK: - ShareViewController

/// The main interface for the Share Extension. Handles item decoding and app processor
/// initialization.
///
class ShareViewController: UIViewController {
    // MARK: Properties

    /// The app's theme.
    var appTheme: AppTheme = .default {
        didSet {
            applyAppTheme()
        }
    }

    var authCompletionRoute: AppRoute? = .sendItem(.add(content: nil))

    /// The processor that manages application level logic.
    private var appProcessor: AppProcessor?

    /// A helper class for processing the input items from the extension.
    private let shareExtensionHelper = ShareExtensionHelper()

    // MARK: View Lifecycle

    override func viewDidLoad() {
        super.viewDidLoad()

        // Apply the persisted theme and background up front so that a mismatched background isn't
        // visible while the app initializes.
        appTheme = .persisted()
        view.backgroundColor = SharedAsset.Colors.backgroundPrimary.color

        guard let inputItems = extensionContext?.inputItems as? [NSExtensionItem] else {
            close()
            return
        }

        Task {
            guard let content = await shareExtensionHelper.processInputItems(inputItems) else {
                close()
                return
            }
            await initializeApp(with: content)
        }
    }

    override func viewIsAppearing(_ animated: Bool) {
        super.viewIsAppearing(animated)

        applyAppTheme()
    }

    // MARK: Private

    /// Applies the app's theme to this view controller and its window so that presented modals,
    /// alerts, and action sheets also use the theme.
    ///
    private func applyAppTheme() {
        overrideUserInterfaceStyle = appTheme.userInterfaceStyle
        viewIfLoaded?.window?.overrideUserInterfaceStyle = appTheme.userInterfaceStyle
    }

    /// Closes the extension.
    ///
    private func close() {
        extensionContext?.completeRequest(returningItems: nil)
    }

    /// Sets up and initializes the app and UI.
    ///
    private func initializeApp(with content: AddSendContentType) async {
        let errorReporter = OSLogErrorReporter()
        let services = ServiceContainer(appContext: .appExtension, errorReporter: errorReporter)
        let appModule = DefaultAppModule(appExtensionDelegate: self, services: services)
        let appProcessor = AppProcessor(appModule: appModule, services: services)
        self.appProcessor = appProcessor

        authCompletionRoute = .sendItem(.add(content: content))

        Task {
            await appProcessor.start(
                appContext: .appExtension,
                initialRoute: nil,
                navigator: self,
                window: nil,
            )
        }
    }
}

// MARK: - AppExtensionDelegate

extension ShareViewController: AppExtensionDelegate {
    var isInAppExtension: Bool { true }

    var uri: String? { nil }

    func didCancel() {
        close()
    }
}

// MARK: - RootNavigator

extension ShareViewController: RootNavigator {
    var rootViewController: UIViewController? { self }

    func show(child: Navigator) {
        if let fromViewController = children.first {
            fromViewController.willMove(toParent: nil)
            fromViewController.view.removeFromSuperview()
            fromViewController.removeFromParent()
        }

        if let toViewController = child.rootViewController {
            addChild(toViewController)
            view.addConstrained(subview: toViewController.view)
            toViewController.didMove(toParent: self)
        }
    }
}
