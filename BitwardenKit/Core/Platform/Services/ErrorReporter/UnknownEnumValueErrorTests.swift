import Foundation
import Testing

@testable import BitwardenKit

struct UnknownEnumValueErrorTests {
    // MARK: Types

    /// An `Int` raw-value enum, like most server enums.
    enum Fruit: Int {
        case apple = 1
    }

    /// A `String` raw-value enum.
    enum Color: String {
        case red
    }

    // MARK: Tests

    /// `errorCode` is the same for every enum.
    @Test
    func errorCode() {
        #expect(UnknownEnumValueError(enumName: "CipherType", rawValue: "99").errorCode == 5000)
        #expect(UnknownEnumValueError(enumName: "PolicyType", rawValue: "42").errorCode == 5000)
    }

    /// `errorDomain` is the base domain shared by every enum.
    @Test
    func errorDomain() {
        #expect(UnknownEnumValueError.errorDomain == "Unknown Enum Value")
    }

    /// `errorUserInfo` contains the enum name, raw value, and item ID.
    @Test
    func errorUserInfo() {
        let subject = UnknownEnumValueError(enumName: "CipherType", rawValue: "99", itemId: "1")

        #expect(subject.errorUserInfo.count == 3)
        #expect(subject.errorUserInfo["EnumName"] as? String == "CipherType")
        #expect(subject.errorUserInfo["RawValue"] as? String == "99")
        #expect(subject.errorUserInfo["ItemId"] as? String == "1")
    }

    /// `errorUserInfo` omits the item ID if there isn't one.
    @Test
    func errorUserInfo_noItemId() {
        let subject = UnknownEnumValueError(enumName: "CipherType", rawValue: "99")

        #expect(subject.errorUserInfo.count == 2)
        #expect(subject.errorUserInfo["EnumName"] as? String == "CipherType")
        #expect(subject.errorUserInfo["RawValue"] as? String == "99")
        #expect(subject.errorUserInfo["ItemId"] == nil)
    }

    /// `errorForReporting` includes the enum name in the domain, so each enum is grouped
    /// separately in Crashlytics, and has the same code and user info as the error. It's used as
    /// the `reportableNSError` when the error is typed as `Error`.
    @Test
    func errorForReporting() {
        let error: Error = UnknownEnumValueError(enumName: "CipherType", rawValue: "99", itemId: "1")
        let subject = error.reportableNSError

        #expect(subject.domain == "Unknown Enum Value: CipherType")
        #expect(subject.code == 5000)
        #expect(subject.userInfo.count == 3)
        #expect(subject.userInfo["EnumName"] as? String == "CipherType")
        #expect(subject.userInfo["RawValue"] as? String == "99")
        #expect(subject.userInfo["ItemId"] as? String == "1")
    }

    /// `errorForReporting` uses a separate domain for each enum, with the same code.
    @Test
    func errorForReporting_domainPerEnum() {
        let cipherType = UnknownEnumValueError(enumName: "CipherType", rawValue: "99").errorForReporting
        let policyType = UnknownEnumValueError(enumName: "PolicyType", rawValue: "42").errorForReporting

        #expect(cipherType.domain == "Unknown Enum Value: CipherType")
        #expect(policyType.domain == "Unknown Enum Value: PolicyType")
        #expect(cipherType.code == policyType.code)
    }

    /// Values are equal only if the enum name, raw value, and item ID all match.
    @Test
    func equatable() {
        let subject = UnknownEnumValueError(enumName: "CipherType", rawValue: "99", itemId: "1")

        #expect(subject == UnknownEnumValueError(enumName: "CipherType", rawValue: "99", itemId: "1"))
        #expect(subject != UnknownEnumValueError(enumName: "PolicyType", rawValue: "99", itemId: "1"))
        #expect(subject != UnknownEnumValueError(enumName: "CipherType", rawValue: "98", itemId: "1"))
        #expect(subject != UnknownEnumValueError(enumName: "CipherType", rawValue: "99", itemId: "2"))
        #expect(subject != UnknownEnumValueError(enumName: "CipherType", rawValue: "99"))
    }

    /// `init(enumName:rawValue:itemId:)` stores the enum name, raw value, and item ID.
    @Test
    func init_enumName() {
        let subject = UnknownEnumValueError(enumName: "CipherType", rawValue: "99", itemId: "1")

        #expect(subject.enumName == "CipherType")
        #expect(subject.rawValue == "99")
        #expect(subject.itemId == "1")
    }

    /// `init(enumName:rawValue:itemId:)` defaults the item ID to `nil`.
    @Test
    func init_enumName_noItemId() {
        let subject = UnknownEnumValueError(enumName: "CipherType", rawValue: "99")

        #expect(subject.itemId == nil)
    }

    /// `init(_:itemId:)` returns `nil` for a known or `nil` `OpenEnum` value.
    @Test
    func init_openEnum_knownOrNil() {
        #expect(UnknownEnumValueError(OpenEnum<Fruit>.known(.apple), itemId: "1") == nil)
        #expect(UnknownEnumValueError(OpenEnum<Fruit>?.none, itemId: "1") == nil)
    }

    /// `init(_:itemId:)` creates a value from an unknown `OpenEnum` value.
    @Test
    func init_openEnum_unknown() {
        let value = OpenEnum<Fruit>.unknown(99)

        #expect(
            UnknownEnumValueError(value, itemId: "1")
                == UnknownEnumValueError(enumName: "Fruit", rawValue: "99", itemId: "1"),
        )
    }

    /// `init(_:rawValue:itemId:)` derives the enum name from the type.
    @Test
    func init_type() {
        #expect(
            UnknownEnumValueError(Fruit.self, rawValue: 99, itemId: "1")
                == UnknownEnumValueError(enumName: "Fruit", rawValue: "99", itemId: "1"),
        )
        #expect(
            UnknownEnumValueError(Color.self, rawValue: "purple")
                == UnknownEnumValueError(enumName: "Color", rawValue: "purple"),
        )
    }
}
