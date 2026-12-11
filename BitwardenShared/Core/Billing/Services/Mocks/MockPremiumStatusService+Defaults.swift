extension MockPremiumStatusService {
    /// Creates a `MockPremiumStatusService` pre-configured to report that every account has
    /// Premium personally.
    ///
    static func withDefaults() -> MockPremiumStatusService {
        let service = MockPremiumStatusService()
        service.doesAccountHavePremiumPersonallyReturnValue = true
        service.doesAccountHavePremiumReturnValue = true
        return service
    }
}
