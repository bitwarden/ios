import XCTest

// MARK: - NotificationBannerRobot

/// A notification banner shown by the system while the app is in the background.
///
final class NotificationBannerRobot: Robot {
    // MARK: Type Properties

    /// The system app that owns banners and the home screen.
    static let springboard = XCUIApplication(bundleIdentifier: "com.apple.springboard")

    // MARK: Properties

    private let banner: XCUIElement

    // MARK: Initialization

    /// Creates the robot once a banner containing `text` is shown.
    ///
    /// - Parameters:
    ///   - text: Text the banner's label contains.
    ///   - timeout: How long to wait for the banner.
    ///   - file: The file to attribute a failure to.
    ///   - line: The line to attribute a failure to.
    ///
    init(
        containing text: String,
        timeout: TimeInterval = E2ETimeouts.pushNotification,
        file: StaticString = #filePath,
        line: UInt = #line,
    ) {
        banner = Self.springboard.descendants(matching: .any)
            .matching(identifier: "NotificationShortLookView")
            .containing(NSPredicate(format: "label CONTAINS[c] %@", text))
            .firstMatch
        super.init(app: Self.springboard, anchor: banner, timeout: timeout, file: file, line: line)
    }

    // MARK: Methods

    /// Taps the banner, which opens the app that posted it.
    ///
    func open() {
        banner.tap()
    }
}
