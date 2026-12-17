import Testing
import XCUIAutomation

// MARK: - Robot

/// A screen-scoped set of actions and assertions.
///
@MainActor
class Robot {
    // MARK: Properties

    /// The application under test.
    let app: XCUIApplication

    // MARK: Initialization

    /// Creates the robot once its screen is shown.
    ///
    /// - Parameters:
    ///   - app: The application under test.
    ///   - anchor: An element that exists only on this screen.
    ///   - timeout: How long to wait for the anchor.
    ///   - sourceLocation: The location to attribute a failure to.
    ///
    init(
        app: XCUIApplication,
        anchor: XCUIElement,
        timeout: TimeInterval = E2ETimeouts.screen,
        // No default: a `#_sourceLocation` default here crashes the Swift 6.4.4 compiler when a subclass adds an init.
        sourceLocation: SourceLocation,
    ) throws {
        self.app = app
        try #require(
            anchor.existsOrAppears(within: timeout),
            "\(Self.self): screen never appeared (anchor \(anchor))",
            sourceLocation: sourceLocation,
        )
    }

    // MARK: Methods

    /// Waits for an element, then taps it.
    ///
    func tap(_ element: XCUIElement, sourceLocation: SourceLocation = #_sourceLocation) throws {
        try waitToActOn(element, sourceLocation: sourceLocation)
        element.tap()
    }

    /// Waits for an element, then returns its label.
    ///
    func text(of element: XCUIElement, sourceLocation: SourceLocation = #_sourceLocation) throws -> String {
        try waitFor(element, sourceLocation: sourceLocation)
        return element.label
    }

    /// Waits for a field, focuses it, then types into it.
    ///
    func type(
        _ text: String,
        into element: XCUIElement,
        sourceLocation: SourceLocation = #_sourceLocation,
    ) throws {
        try waitToActOn(element, sourceLocation: sourceLocation)
        element.tap()
        element.typeText(text)
    }

    /// Waits for an element that is about to be tapped or typed into. XCUITest's wait first checks
    /// about a second after the call, and actions depend on that pause: a tap sent the moment a
    /// control appears, or right after typing, is sometimes dropped.
    ///
    func waitToActOn(_ element: XCUIElement, sourceLocation: SourceLocation = #_sourceLocation) throws {
        // A test past its time limit is cancelled but keeps running until it throws.
        try Task.checkCancellation()
        try #require(
            element.waitForExistence(timeout: E2ETimeouts.element),
            "\(Self.self): \(element) not found",
            sourceLocation: sourceLocation,
        )
    }

    /// Fails with the robot and element names if the element doesn't appear. For assertions; use
    /// `tap` or `type` to act on the element.
    ///
    func waitFor(_ element: XCUIElement, sourceLocation: SourceLocation = #_sourceLocation) throws {
        try Task.checkCancellation()
        try #require(
            element.existsOrAppears(within: E2ETimeouts.element),
            "\(Self.self): \(element) not found",
            sourceLocation: sourceLocation,
        )
    }
}
