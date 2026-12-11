@testable import BitwardenShared

class MockPremiumStatusService: PremiumStatusService {
    var doesAccountHavePremiumBeyondTrialByUserId = [String: Bool]() // swiftlint:disable:this identifier_name
    var doesAccountHavePremiumByUserId = [String: Bool]()
    var doesAccountHavePremiumPersonallyByUserId = [String: Bool]()
    var doesActiveAccountHavePremiumBeyondTrialResult: Bool = true // swiftlint:disable:this identifier_name
    var doesActiveAccountHavePremiumCalled = false
    var doesActiveAccountHavePremiumResult: Bool = true
    var doesActiveAccountHavePremiumPersonallyCalled = false // swiftlint:disable:this identifier_name
    var doesActiveAccountHavePremiumPersonallyResult: Bool = true // swiftlint:disable:this identifier_name
    var premiumTrialStateByUserId = [String: PremiumTrialState]()
    var premiumTrialStateResult = PremiumTrialState.noTrial

    func doesAccountHavePremium(userId: String?) async -> Bool {
        guard let userId else {
            doesActiveAccountHavePremiumCalled = true
            return doesActiveAccountHavePremiumResult
        }
        return doesAccountHavePremiumByUserId[userId] ?? doesActiveAccountHavePremiumResult
    }

    func doesAccountHavePremiumBeyondTrial(userId: String?) async -> Bool {
        guard let userId else { return doesActiveAccountHavePremiumBeyondTrialResult }
        return doesAccountHavePremiumBeyondTrialByUserId[userId] ?? doesActiveAccountHavePremiumBeyondTrialResult
    }

    func doesAccountHavePremiumPersonally(userId: String?) async -> Bool {
        guard let userId else {
            doesActiveAccountHavePremiumPersonallyCalled = true
            return doesActiveAccountHavePremiumPersonallyResult
        }
        return doesAccountHavePremiumPersonallyByUserId[userId] ?? doesActiveAccountHavePremiumPersonallyResult
    }

    func premiumTrialState(userId: String?) async -> PremiumTrialState {
        guard let userId else { return premiumTrialStateResult }
        return premiumTrialStateByUserId[userId] ?? premiumTrialStateResult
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
        doesActiveAccountHavePremiumBeyondTrialResult = hasPremium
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
        doesAccountHavePremiumBeyondTrialByUserId[userId] = hasPremium
        doesAccountHavePremiumPersonallyByUserId[userId] = hasPremium
        doesAccountHavePremiumByUserId[userId] = hasPremium
    }
}
