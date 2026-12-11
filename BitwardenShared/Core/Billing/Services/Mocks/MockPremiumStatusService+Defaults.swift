@testable import BitwardenShared

extension MockPremiumStatusService {
    /// Creates a `MockPremiumStatusService` pre-configured to report that every account has
    /// Premium personally and no Premium trial.
    ///
    static func withDefaults() -> MockPremiumStatusService {
        let service = MockPremiumStatusService()
        service.doesAccountHavePremiumBeyondTrialReturnValue = true
        service.doesAccountHavePremiumPersonallyReturnValue = true
        service.doesAccountHavePremiumReturnValue = true
        service.premiumTrialStateReturnValue = .noTrial
        return service
    }
}
