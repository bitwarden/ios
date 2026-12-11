@testable import BitwardenShared

class MockPremiumStatusService: PremiumStatusService {
    var doesAccountHavePremiumByUserId = [String: Bool]()
    var doesAccountHavePremiumPersonallyByUserId = [String: Bool]()
    var doesActiveAccountHavePremiumCalled = false
    var doesActiveAccountHavePremiumResult: Bool = true
    var doesActiveAccountHavePremiumPersonallyCalled = false // swiftlint:disable:this identifier_name
    var doesActiveAccountHavePremiumPersonallyResult: Bool = true // swiftlint:disable:this identifier_name

    func doesAccountHavePremium(userId: String?) async -> Bool {
        guard let userId else {
            doesActiveAccountHavePremiumCalled = true
            return doesActiveAccountHavePremiumResult
        }
        return doesAccountHavePremiumByUserId[userId] ?? doesActiveAccountHavePremiumResult
    }

    func doesAccountHavePremiumPersonally(userId: String?) async -> Bool {
        guard let userId else {
            doesActiveAccountHavePremiumPersonallyCalled = true
            return doesActiveAccountHavePremiumPersonallyResult
        }
        return doesAccountHavePremiumPersonallyByUserId[userId] ?? doesActiveAccountHavePremiumPersonallyResult
    }

    /// Sets both the personal and inclusive Premium results for the active account, so the mock
    /// can't report personal Premium without Premium.
    ///
    /// These results are also the fallback for any account without its own per-user value, so
    /// this sets Premium status for those accounts too.
    ///
    /// - Parameters:
    ///   - hasPremium: Whether the account has personally-purchased Premium.
    ///
    func setActiveAccountPersonalPremium(_ hasPremium: Bool) {
        doesActiveAccountHavePremiumPersonallyResult = hasPremium
        doesActiveAccountHavePremiumResult = hasPremium
    }

    /// Sets both the personal and inclusive Premium values for an account, so the mock can't
    /// report personal Premium without Premium.
    ///
    /// - Parameters:
    ///   - hasPremium: Whether the account has personally-purchased Premium.
    ///   - userId: The account to set Premium status for.
    ///
    func setPersonalPremium(_ hasPremium: Bool, userId: String) {
        doesAccountHavePremiumPersonallyByUserId[userId] = hasPremium
        doesAccountHavePremiumByUserId[userId] = hasPremium
    }
}
