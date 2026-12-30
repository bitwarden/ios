import Foundation
import Testing

@testable import BitwardenKit

struct CustomErrorReportableTests {
    // MARK: Types

    /// An error that customizes the `NSError` it's reported as.
    struct ReportableError: CustomErrorReportable {
        let type: String

        var errorForReporting: NSError {
            NSError(domain: "Reportable Error: \(type)", code: 1, userInfo: ["Type": type])
        }
    }

    /// An error that doesn't customize how it's reported.
    struct PlainError: CustomNSError {
        static let errorDomain = "Plain Error"
        var errorCode: Int { 2 }
    }

    // MARK: Tests

    /// `reportableNSError` returns the custom `NSError` of a `CustomErrorReportable` error, even
    /// when it's typed as `Error`.
    @Test
    func reportableNSError_customErrorReportable() {
        let error: Error = ReportableError(type: "Example")
        let subject = error.reportableNSError

        #expect(subject.domain == "Reportable Error: Example")
        #expect(subject.code == 1)
        #expect(subject.userInfo["Type"] as? String == "Example")
    }

    /// `reportableNSError` returns an `NSError` unchanged.
    @Test
    func reportableNSError_nsError() {
        let error: Error = NSError(domain: "Domain", code: 3, userInfo: ["Key": "Value"])

        #expect(error.reportableNSError == error as NSError)
    }

    /// `reportableNSError` returns the error bridged to `NSError` for any other error.
    @Test
    func reportableNSError_otherError() {
        let error: Error = PlainError()
        let subject = error.reportableNSError

        #expect(subject.domain == "Plain Error")
        #expect(subject.code == 2)
    }
}
