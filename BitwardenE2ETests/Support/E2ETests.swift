import Testing

// MARK: - E2ETests

/// The parent of every end-to-end suite. Declare suites in an `extension E2ETests`: a suite outside
/// it gets no session and isn't serialized with the rest.
///
@Suite(.serialized, .e2eSession, .timeLimit(.minutes(4)))
enum E2ETests {}

// MARK: - SafariPrivateBrowsingTrait

/// Marks a suite whose tests need Safari in Private Browsing. `E2ESessionTrait` makes the switch
/// before the suite's first test launches the app. It isn't done in a suite-level scope: an issue
/// recorded outside a test ends the test runner.
///
struct SafariPrivateBrowsingTrait: SuiteTrait, TestTrait {
    var isRecursive: Bool { true }
}

extension Trait where Self == SafariPrivateBrowsingTrait {
    /// Switches Safari to Private Browsing before the suite's tests.
    static var safariPrivateBrowsing: Self { SafariPrivateBrowsingTrait() }
}
