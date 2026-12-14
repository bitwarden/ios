import BitwardenSdk
import Foundation
import OSLog

// MARK: - SdkLogCallback

/// A `LogCallback` that forwards log events emitted by the SDK to the app's `Logger.sdk` and to
/// the flight recorder.
///
/// The SDK only accepts one log callback per process, so a single shared instance is registered
/// with the SDK. App extensions may create a new `ServiceContainer` (and flight recorder) for each
/// request within the same process, so the flight recorder that log events are forwarded to is
/// replaced each time `initializeSdkLogger(flightRecorder:)` is called.
///
public final class SdkLogCallback: LogCallback {
    // MARK: Type Properties

    /// The minimum level of SDK log events to forward. Events below this level are dropped by the
    /// SDK. This can be overridden at runtime with the `RUST_LOG` environment variable (e.g.
    /// `RUST_LOG=debug,bitwarden_core::client::tracing_middleware=trace` to log the SDK's network
    /// requests).
    static var logLevel: LogLevel {
        #if DEBUG
        .debug
        #else
        .info
        #endif
    }

    /// The shared instance that's registered with the SDK.
    static let shared = SdkLogCallback()

    // MARK: Properties

    /// The service used by the application for recording temporary debug logs. Access is
    /// synchronized by `lock`.
    private nonisolated(unsafe) var _flightRecorder: FlightRecorder?

    /// A lock used to synchronize access to the flight recorder.
    private let lock = NSLock()

    /// The service used by the application for recording temporary debug logs.
    var flightRecorder: FlightRecorder? {
        get { lock.withLock { _flightRecorder } }
        set { lock.withLock { _flightRecorder = newValue } }
    }

    // MARK: Type Methods

    /// Initializes the SDK's logger to forward SDK log events to the app's logger and the flight
    /// recorder. This must be called before the first SDK `Client` is created, otherwise the SDK
    /// initializes its own logger and SDK log events aren't forwarded. The SDK ignores subsequent
    /// calls, but each call replaces the flight recorder that log events are forwarded to.
    ///
    /// - Parameter flightRecorder: The service used by the application for recording temporary
    ///     debug logs.
    ///
    public static func initializeSdkLogger(flightRecorder: FlightRecorder) {
        shared.flightRecorder = flightRecorder

        // Disable the SDK's platform logger since this callback forwards events to OSLog, which
        // would otherwise cause each event to be logged twice.
        initLogger(callback: shared, level: logLevel, platformLogger: false)
    }

    // MARK: LogCallback

    public func onLog(level: LogLevel, target: String, message: String) throws {
        // The SDK's message formatter prefixes the message with a space.
        let logMessage = "\(target) - \(message.trimmingCharacters(in: .whitespaces))"
        Logger.sdk.log(level: level.osLogType, "\(logMessage)")
        flightRecorder?.log("[SDK] \(logMessage)", file: #file, line: #line)
    }
}

// MARK: - LogLevel

extension LogLevel {
    /// The `OSLogType` that corresponds to the SDK log level.
    var osLogType: OSLogType {
        switch self {
        case .debug, .trace: .debug
        case .info: .info
        case .warn: .default
        case .error: .error
        }
    }
}
