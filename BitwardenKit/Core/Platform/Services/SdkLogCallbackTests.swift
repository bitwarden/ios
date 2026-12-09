import BitwardenKitMocks
import BitwardenSdk
import OSLog
import TestHelpers
import Testing

@testable import BitwardenKit

// MARK: - SdkLogCallbackTests

@MainActor
struct SdkLogCallbackTests {
    // MARK: Properties

    let flightRecorder: MockFlightRecorder
    let subject: SdkLogCallback

    // MARK: Initialization

    init() {
        flightRecorder = MockFlightRecorder()
        subject = SdkLogCallback(flightRecorder: flightRecorder)
    }

    // MARK: Tests

    /// `logLevel` is `.debug` in debug builds and `.info` otherwise.
    @Test
    func logLevel() {
        #if DEBUG
        #expect(SdkLogCallback.logLevel == .debug)
        #else
        #expect(SdkLogCallback.logLevel == .info)
        #endif
    }

    /// `onLog(level:target:message:)` forwards the log event to the flight recorder with an `[SDK]`
    /// prefix and the leading whitespace trimmed from the message.
    @Test(arguments: [LogLevel.trace, .debug, .info, .warn, .error])
    func onLog(level: LogLevel) async throws {
        try subject.onLog(level: level, target: "bitwarden_core::test", message: " message")

        try await waitForAsync { !flightRecorder.logMessages.isEmpty }
        #expect(flightRecorder.logMessages == ["[SDK] bitwarden_core::test - message"])
    }

    /// `osLogType` maps each SDK log level to the corresponding `OSLogType`.
    @Test(arguments: [
        (LogLevel.trace, OSLogType.debug),
        (.debug, .debug),
        (.info, .info),
        (.warn, .default),
        (.error, .error),
    ])
    func osLogType(level: LogLevel, expected: OSLogType) {
        #expect(level.osLogType == expected)
    }
}
