import Foundation

// MARK: - CustomErrorReportable

/// An error that customizes the `NSError` recorded when it's reported to an external error
/// reporting service, like Crashlytics.
///
/// Error reporting services group non-fatal errors by the `NSError`'s domain and code. When an
/// error is bridged to `NSError`, its domain comes from `CustomNSError.errorDomain`, which is
/// static, so every instance of an error type shares the same domain. Conform to this protocol
/// when an error needs a domain (or code or user info) that varies per instance, so that it's
/// grouped separately in the error reporting service.
///
/// ```swift
/// struct MyError: CustomErrorReportable {
///     let type: String
///
///     var errorForReporting: NSError {
///         NSError(domain: "My Error: \(type)", code: 1)
///     }
/// }
/// ```
///
public protocol CustomErrorReportable: Error {
    /// The `NSError` to record in place of the error's default bridged `NSError`.
    var errorForReporting: NSError { get }
}

// MARK: - Error

public extension Error {
    /// The `NSError` to record when reporting this error to an external error reporting service.
    ///
    /// This is the error's `CustomErrorReportable.errorForReporting` if it conforms to
    /// `CustomErrorReportable`, or the error bridged to `NSError` otherwise.
    ///
    /// - Note: This is intentionally named differently from `errorForReporting`. If it shared the
    ///   name, it would silently satisfy the protocol requirement for any conforming type that
    ///   didn't implement it, and recurse infinitely when reported.
    ///
    var reportableNSError: NSError {
        (self as? CustomErrorReportable)?.errorForReporting ?? self as NSError
    }
}
