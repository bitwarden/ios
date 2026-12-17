import Testing
import XCUIAutomation

// MARK: - NotificationBannerRobot

/// A notification banner shown by the system while the app is in the background.
///
final class NotificationBannerRobot: Robot {
    // MARK: Type Properties

    /// The system app that owns banners and the home screen.
    static let springboard = XCUIApplication(bundleIdentifier: "com.apple.springboard")

    private static let bannerIdentifier = "NotificationShortLookView"

    // MARK: Properties

    /// The banner on screen. The system shows one banner at a time.
    private var banner: XCUIElement {
        app.descendants(matching: .any).matching(identifier: Self.bannerIdentifier).firstMatch
    }

    // MARK: Initialization

    /// Creates the robot once a banner containing `text` is shown.
    ///
    /// - Parameters:
    ///   - text: Text the banner's label contains.
    ///   - timeout: How long to wait for the banner.
    ///   - sourceLocation: The location to attribute a failure to.
    ///
    init(
        containing text: String,
        timeout: TimeInterval = E2ETimeouts.pushNotification,
        sourceLocation: SourceLocation = #_sourceLocation,
    ) throws {
        let matchingBanner = Self.springboard.descendants(matching: .any)
            .matching(identifier: Self.bannerIdentifier)
            .containing(NSPredicate(format: "label CONTAINS[c] %@", text))
            .firstMatch
        try super.init(app: Self.springboard, anchor: matchingBanner, timeout: timeout, sourceLocation: sourceLocation)
    }

    // MARK: Methods

    /// Taps the banner, which opens the app that posted it.
    ///
    func open() throws {
        try waitFor(banner)
        banner.tap()
    }
}
