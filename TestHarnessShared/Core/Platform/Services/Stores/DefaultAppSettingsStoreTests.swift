import BitwardenKit
import TestHelpers
import XCTest

@testable import TestHarnessShared

// MARK: - DefaultAppSettingsStoreTests

/// Tests for `DefaultAppSettingsStore`.
///
class DefaultAppSettingsStoreTests: BitwardenTestCase {
    // MARK: Properties

    var subject: DefaultAppSettingsStore!
    var userDefaults: UserDefaults!

    // MARK: Setup & Teardown

    override func setUp() {
        super.setUp()
        userDefaults = UserDefaults(suiteName: "DefaultAppSettingsStoreTests")
        userDefaults.removePersistentDomain(forName: "DefaultAppSettingsStoreTests")
        subject = DefaultAppSettingsStore(userDefaults: userDefaults)
    }

    override func tearDown() {
        super.tearDown()
        userDefaults.removePersistentDomain(forName: "DefaultAppSettingsStoreTests")
        subject = nil
        userDefaults = nil
    }

    // MARK: Tests

    /// `appID` is `nil` until one is set.
    func test_appID_initiallyNil() {
        XCTAssertNil(subject.appID)
    }

    /// `appID` persists across store instances backed by the same `UserDefaults`.
    func test_appID_persistsAcrossInstances() {
        subject.appID = "app-id"

        XCTAssertEqual(DefaultAppSettingsStore(userDefaults: userDefaults).appID, "app-id")
    }

    /// `AppIDService` creates an app ID once and then reuses the persisted value.
    func test_appIDService_createsAndReusesAppID() async {
        let appIDService = AppIDService(appIDSettingsStore: subject)

        let first = await appIDService.getOrCreateAppID()
        let second = await appIDService.getOrCreateAppID()

        XCTAssertEqual(first, second)
        XCTAssertEqual(subject.appID, first)
    }
}
