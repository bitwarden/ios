import BitwardenKit
import BitwardenKitMocks
import XCTest

@testable import BitwardenShared

// MARK: - ServiceContainerTests

class ServiceContainerTests: BitwardenTestCase {
    // MARK: Tests

    /// `init(appContext:errorReporter:)` doesn't create an authenticator sync service in an app
    /// extension, since extensions don't have access to the Authenticator shared app group.
    @MainActor
    func test_init_authenticatorSyncService_appExtension() {
        let subject = ServiceContainer(appContext: .appExtension, errorReporter: MockErrorReporter())
        XCTAssertNil(subject.authenticatorSyncService)
    }

    /// `init(appContext:errorReporter:)` creates an authenticator sync service in the main app.
    @MainActor
    func test_init_authenticatorSyncService_mainApp() {
        let subject = ServiceContainer(appContext: .mainApp, errorReporter: MockErrorReporter())
        XCTAssertNotNil(subject.authenticatorSyncService)
    }

    /// `init(appContext:errorReporter:)` sets the app context to "App Extension" on the error reporter.
    @MainActor
    func test_init_setsAppContext_appExtension() {
        let errorReporter = MockErrorReporter()
        _ = ServiceContainer(appContext: .appExtension, errorReporter: errorReporter)
        XCTAssertEqual(errorReporter.appContext, "App Extension")
    }

    /// `init(appContext:errorReporter:)` sets the app context to "Main App" on the error reporter.
    @MainActor
    func test_init_setsAppContext_mainApp() {
        let errorReporter = MockErrorReporter()
        _ = ServiceContainer(appContext: .mainApp, errorReporter: errorReporter)
        XCTAssertEqual(errorReporter.appContext, "Main App")
    }
}
