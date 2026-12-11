// swiftlint:disable:this file_name

import BitwardenKit
import BitwardenKitMocks
import Foundation
import Testing

@testable import BitwardenShared
@testable import BitwardenSharedMocks

// MARK: - StateServicePremiumStatusStateServiceTests

@MainActor
struct StateServicePremiumStatusStateServiceTests {
    // MARK: Properties

    let subject: DefaultStateService

    // MARK: Setup

    init() {
        subject = DefaultStateService(
            appSettingsStore: MockAppSettingsStore(),
            dataStore: DataStore(errorReporter: MockErrorReporter(), storeType: .memory),
            errorReporter: MockErrorReporter(),
            keychainRepository: MockKeychainRepository(),
            timeProvider: MockTimeProvider(.currentTime),
            userSessionKeychainRepository: MockUserSessionKeychainRepository(),
        )
    }

    // MARK: Tests

    /// `getHasPremiumPersonally(userId:)` returns the personal Premium value stored with the
    /// active account, and `false` when nothing is stored.
    @Test(arguments: [
        (stored: true, expected: true),
        (stored: false, expected: false),
        (stored: nil, expected: false),
    ])
    func getHasPremiumPersonally_activeAccount(stored: Bool?, expected: Bool) async throws {
        await subject.addAccount(.fixture(profile: .fixture(hasPremiumPersonally: stored)))

        let hasPremiumPersonally = try await subject.getHasPremiumPersonally(userId: nil)

        #expect(hasPremiumPersonally == expected)
    }

    /// `getHasPremiumPersonally(userId:)` returns the value for the given account instead of the
    /// active account.
    @Test
    func getHasPremiumPersonally_userId() async throws {
        await subject.addAccount(.fixture(profile: .fixture(hasPremiumPersonally: false, userId: "1")))
        await subject.addAccount(.fixture(profile: .fixture(hasPremiumPersonally: true, userId: "2")))
        try await subject.setActiveAccount(userId: "1")

        #expect(try await !subject.getHasPremiumPersonally(userId: "1"))
        #expect(try await subject.getHasPremiumPersonally(userId: "2"))
    }

    /// `getHasPremiumPersonally(userId:)` with a `nil` user ID throws `noActiveAccount` when no
    /// account exists.
    @Test
    func getHasPremiumPersonally_noActiveAccount() async {
        await #expect(throws: StateServiceError.noActiveAccount) {
            try await subject.getHasPremiumPersonally(userId: nil)
        }
    }

    /// `getHasPremiumPersonally(userId:)` throws when the given account doesn't exist.
    @Test
    func getHasPremiumPersonally_unknownUserId() async {
        await #expect(throws: StateServiceError.noAccounts) {
            try await subject.getHasPremiumPersonally(userId: "unknown")
        }
    }

    /// `getPremiumTrialEndDate(userId:)` returns the reverse Premium trial end date stored with
    /// the given account, or with the active account when no account is given.
    @Test
    func getPremiumTrialEndDate() async throws {
        let endDate = Date(year: 2027, month: 1, day: 2)
        await subject.addAccount(.fixture(profile: .fixture(premiumTrialEndDate: nil, userId: "1")))
        await subject.addAccount(.fixture(profile: .fixture(premiumTrialEndDate: endDate, userId: "2")))
        try await subject.setActiveAccount(userId: "1")

        #expect(try await subject.getPremiumTrialEndDate(userId: nil) == nil)
        #expect(try await subject.getPremiumTrialEndDate(userId: "2") == endDate)
    }

    /// `getPremiumTrialEndDate(userId:)` throws when there is no active account.
    @Test
    func getPremiumTrialEndDate_noActiveAccount() async {
        await #expect(throws: StateServiceError.noActiveAccount) {
            try await subject.getPremiumTrialEndDate(userId: nil)
        }
    }
}
