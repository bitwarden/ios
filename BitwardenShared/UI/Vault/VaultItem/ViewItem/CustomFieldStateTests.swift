import XCTest

@testable import BitwardenShared

// MARK: - CustomFieldStateTests

final class CustomFieldStateTests: BitwardenTestCase {
    // MARK: Tests

    /// `totpKey` returns a key model for a trimmed, case-insensitive `otpauth://totp/` URI.
    func test_totpKey_otpAuthURI_isCaseInsensitiveAndTrimmed() {
        let subject = CustomFieldState(
            name: "OTP",
            type: .text,
            value: "  OTPAUTH://TOTP/Example?secret=JBSWY3DPEHPK3PXP  ",
        )

        XCTAssertEqual(
            subject.totpKey?.rawAuthenticatorKey,
            "OTPAUTH://TOTP/Example?secret=JBSWY3DPEHPK3PXP",
        )
    }

    /// `totpKey` returns a key model for a trimmed, case-insensitive `steam://` URI.
    func test_totpKey_steamURI() {
        let hiddenSubject = CustomFieldState(
            name: "Steam",
            type: .hidden,
            value: "steam://JBSWY3DPEHPK3PXP",
        )
        let uppercaseSubject = CustomFieldState(
            name: "Steam Uppercase",
            type: .text,
            value: "  STEAM://JBSWY3DPEHPK3PXP  ",
        )

        XCTAssertEqual(hiddenSubject.totpKey?.rawAuthenticatorKey, "steam://JBSWY3DPEHPK3PXP")
        XCTAssertEqual(uppercaseSubject.totpKey?.rawAuthenticatorKey, "STEAM://JBSWY3DPEHPK3PXP")
    }

    /// `totpKey` returns `nil` for HOTP URIs, empty secrets, plain Base32 keys, and plain text.
    func test_totpKey_invalidAndPlainValuesAreNil() {
        let hotpField = CustomFieldState(
            name: "HOTP",
            type: .text,
            value: "otpauth://hotp/Example?secret=JBSWY3DPEHPK3PXP",
        )
        let plainField = CustomFieldState(
            name: "Note",
            type: .text,
            value: "otpauth is not this value",
        )
        let base32Field = CustomFieldState(
            name: "Base32",
            type: .hidden,
            value: "JBSWY3DPEHPK3PXP",
        )
        let emptySecretOTPField = CustomFieldState(
            name: "Empty OTP",
            type: .text,
            value: "otpauth://totp/Example?secret=",
        )
        let emptySteamField = CustomFieldState(
            name: "Empty Steam",
            type: .hidden,
            value: "steam://",
        )

        XCTAssertNil(hotpField.totpKey)
        XCTAssertNil(plainField.totpKey)
        XCTAssertNil(base32Field.totpKey)
        XCTAssertNil(emptySecretOTPField.totpKey)
        XCTAssertNil(emptySteamField.totpKey)
    }

    /// `totpKey` returns `nil` for field types other than text and hidden.
    func test_totpKey_unsupportedFieldTypes() {
        let booleanField = CustomFieldState(
            name: "OTP",
            type: .boolean,
            value: "otpauth://totp/Example?secret=JBSWY3DPEHPK3PXP",
        )
        let linkedField = CustomFieldState(
            linkedIdType: .loginUsername,
            name: "Linked",
            type: .linked,
            value: "otpauth://totp/Example?secret=JBSWY3DPEHPK3PXP",
        )

        XCTAssertNil(booleanField.totpKey)
        XCTAssertNil(linkedField.totpKey)
    }
}
