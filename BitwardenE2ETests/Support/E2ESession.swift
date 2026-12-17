import Testing
import XCUIAutomation

#if !DEBUG
#error("E2E tests require a Debug build: the app only honors the launch arguments they rely on in Debug.")
#endif

// MARK: - E2ESession

/// The app and seeder of the running end-to-end test.
///
@MainActor
final class E2ESession {
    // MARK: Type Properties

    /// The session of the running test, set by the `.e2eSession` trait.
    @TaskLocal static var current: E2ESession?

    /// Whether this test process has switched Safari to Private Browsing. Safari stays in it
    /// across restarts, so once is enough.
    private static var safariIsInPrivateBrowsing = false

    // MARK: Properties

    /// The application under test.
    let app: XCUIApplication

    /// The client used to create this test's server data.
    let seeder: SeederClient

    private let configuration: E2EConfiguration

    // MARK: Initialization

    /// Reads the configuration. Nothing is launched.
    ///
    init() throws {
        configuration = try E2EConfiguration()
        app = XCUIApplication()
        seeder = SeederClient(configuration: configuration)
    }

    // MARK: Methods

    /// The session of the running test.
    ///
    static func require(sourceLocation: SourceLocation = #_sourceLocation) throws -> E2ESession {
        try #require(
            current,
            "The test isn't inside the E2ETests suite, which carries the .e2eSession trait",
            sourceLocation: sourceLocation,
        )
    }

    /// Launches the app with all stored state erased and waits for the intro carousel.
    ///
    /// - Parameter safariPrivateBrowsing: Whether the test needs Safari in Private Browsing.
    ///
    func start(safariPrivateBrowsing: Bool) throws {
        if safariPrivateBrowsing, !Self.safariIsInPrivateBrowsing {
            try SafariRobot.switchToPrivateBrowsing()
            Self.safariIsInPrivateBrowsing = true
        }
        app.launchForE2E(serverURL: configuration.serverURL)
        _ = try IntroCarouselRobot(app: app)
    }

    /// Deletes the seeder play, then terminates the app. The order matters: after a failed UI
    /// operation the next UI call ends the test runner, and the play must be gone by then.
    ///
    func finish() {
        do {
            try seeder.deletePlayID()
        } catch {
            // A leftover play must not turn a passing test red, but it must be visible.
            Issue.record("Seeder play \(seeder.playID) wasn't deleted: \(error)", severity: .warning)
        }
        // FB25692723: an app left running makes a later launch() return while it isn't running.
        app.terminate()
    }
}

// MARK: - E2ESessionTrait

/// Gives each test its own `E2ESession`: an app with no stored state on the intro carousel and a
/// seeder play that is deleted when the test ends, whether it passed, failed or threw.
///
struct E2ESessionTrait: SuiteTrait, TestTrait, TestScoping {
    var isRecursive: Bool { true }

    func provideScope(
        for test: Test,
        testCase: Test.Case?,
        performing function: @Sendable () async throws -> Void,
    ) async throws {
        guard testCase != nil else {
            try await function()
            return
        }
        let safariPrivateBrowsing = test.traits.contains { $0 is SafariPrivateBrowsingTrait }
        let session = try await E2ESession()
        do {
            try await session.start(safariPrivateBrowsing: safariPrivateBrowsing)
            try await E2ESession.$current.withValue(session) {
                try await function()
            }
        } catch {
            await session.finish()
            throw error
        }
        await session.finish()
    }
}

extension Trait where Self == E2ESessionTrait {
    /// Runs each test with its own `E2ESession`.
    static var e2eSession: Self { E2ESessionTrait() }
}
