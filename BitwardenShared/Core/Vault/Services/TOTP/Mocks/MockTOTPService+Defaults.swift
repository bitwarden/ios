import BitwardenKit

extension MockTOTPService {
    /// Creates a `MockTOTPService` pre-configured to authorize TOTP for every cipher and to throw
    /// `TOTPKeyError.invalidKeyFormat` when a TOTP configuration is requested.
    ///
    static func withDefaults() -> MockTOTPService {
        let service = MockTOTPService()
        service.getTOTPConfigurationThrowableError = TOTPKeyError.invalidKeyFormat
        service.isTotpAuthorizedReturnValue = true
        return service
    }
}
