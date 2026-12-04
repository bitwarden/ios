import OSLog

// MARK: - OpenEnum

/// A wrapper for a `RawRepresentable` enum decoded from an API response that tolerates raw values
/// the client doesn't recognize yet.
///
/// Swift's synthesized `Decodable` conformance for raw-value enums is a closed contract: an
/// unrecognized raw value throws and fails decoding of the entire response. `OpenEnum` instead
/// decodes unrecognized values as `.unknown(rawValue)`, preserving the original raw value so it
/// can be logged, persisted, and re-encoded without loss.
///
/// The wrapped enum stays exhaustive and doesn't need an `unknown` case or a custom decoder, and
/// it only needs to be `RawRepresentable`, so SDK enums (which aren't `Codable`) can be wrapped too.
///
/// ```swift
/// struct PolicyResponseModel: Codable {
///     let type: OpenEnum<PolicyType>
/// }
/// ```
///
public enum OpenEnum<Known: RawRepresentable> where Known.RawValue: Codable {
    /// A raw value that maps to a case of the known enum.
    case known(Known)

    /// A raw value that the client doesn't recognize.
    case unknown(Known.RawValue)

    // MARK: Properties

    /// The known enum value, or `nil` if the raw value isn't recognized.
    public var knownValue: Known? {
        guard case let .known(value) = self else { return nil }
        return value
    }

    /// The original raw value.
    public var rawValue: Known.RawValue {
        switch self {
        case let .known(value): value.rawValue
        case let .unknown(rawValue): rawValue
        }
    }

    // MARK: Initialization

    /// Initialize an `OpenEnum` from a known enum value.
    ///
    /// - Parameter value: The known enum value.
    ///
    public init(_ value: Known) {
        self = .known(value)
    }

    /// Initialize an `OpenEnum` from a raw value, which may or may not map to a known value.
    ///
    /// - Parameter rawValue: The raw value.
    ///
    public init(rawValue: Known.RawValue) {
        if let value = Known(rawValue: rawValue) {
            self = .known(value)
        } else {
            self = .unknown(rawValue)
        }
    }
}

// MARK: - Decodable

extension OpenEnum: Decodable {
    public init(from decoder: any Decoder) throws {
        // Note: a raw value of the wrong JSON type (e.g. a string for an `Int` enum) still throws.
        // That's a contract violation rather than a server-side enum addition.
        let rawValue = try decoder.singleValueContainer().decode(Known.RawValue.self)
        self.init(rawValue: rawValue)
        if case .unknown = self {
            Logger.application.warning(
                "Decoded unknown \(Known.self) raw value \(String(describing: rawValue), privacy: .private)",
            )
        }
    }
}

// MARK: - Encodable

extension OpenEnum: Encodable {
    public func encode(to encoder: any Encoder) throws {
        // Encodes the original raw value so that persisted models round-trip without loss.
        var container = encoder.singleValueContainer()
        try container.encode(rawValue)
    }
}

// MARK: - Equatable

extension OpenEnum: Equatable where Known: Equatable, Known.RawValue: Equatable {
    /// Two values are equal if they have the same raw value, which is what's encoded. This means
    /// that `.unknown(rawValue)` is equal to `.known(value)` if `value.rawValue == rawValue`, since
    /// both encode to the same raw value and decode as `.known(value)`.
    public static func == (lhs: OpenEnum, rhs: OpenEnum) -> Bool {
        lhs.rawValue == rhs.rawValue
    }

    /// Compares an `OpenEnum` to a known value, e.g. `policy.type == .disableSend`.
    ///
    /// - Parameters:
    ///   - lhs: The `OpenEnum` value.
    ///   - rhs: The known value to compare against.
    /// - Returns: `true` if `lhs` has the same raw value as `rhs`.
    ///
    public static func == (lhs: OpenEnum, rhs: Known) -> Bool {
        lhs.rawValue == rhs.rawValue
    }

    /// Compares an `OpenEnum` to a known value, e.g. `policy.type != .disableSend`.
    ///
    /// - Parameters:
    ///   - lhs: The `OpenEnum` value.
    ///   - rhs: The known value to compare against.
    /// - Returns: `true` if `lhs` has a different raw value than `rhs`.
    ///
    public static func != (lhs: OpenEnum, rhs: Known) -> Bool {
        !(lhs == rhs)
    }

    /// Compares a known value to an `OpenEnum`, e.g. `.disableSend == policy.type`.
    ///
    /// - Parameters:
    ///   - lhs: The known value to compare against.
    ///   - rhs: The `OpenEnum` value.
    /// - Returns: `true` if `rhs` has the same raw value as `lhs`.
    ///
    public static func == (lhs: Known, rhs: OpenEnum) -> Bool {
        rhs == lhs
    }

    /// Compares a known value to an `OpenEnum`, e.g. `.disableSend != policy.type`.
    ///
    /// - Parameters:
    ///   - lhs: The known value to compare against.
    ///   - rhs: The `OpenEnum` value.
    /// - Returns: `true` if `rhs` has a different raw value than `lhs`.
    ///
    public static func != (lhs: Known, rhs: OpenEnum) -> Bool {
        !(rhs == lhs)
    }
}

// MARK: - Hashable

extension OpenEnum: Hashable where Known: Hashable, Known.RawValue: Hashable {
    /// Hashes the raw value, consistent with `==`.
    public func hash(into hasher: inout Hasher) {
        hasher.combine(rawValue)
    }
}

// MARK: - Require Known

public extension OpenEnum {
    /// Returns the known enum value, or throws an `UnknownEnumValueError` if the raw value isn't
    /// recognized. This is used where an item can't be used without the enum value, so the item
    /// can be dropped and the error reported.
    ///
    /// ```swift
    /// let type = try responseModel.$type.requireKnown(itemId: responseModel.id)
    /// ```
    ///
    /// - Parameter itemId: The identifier of the item containing the value, if known. This is
    ///   included in the thrown error.
    /// - Returns: The known enum value.
    /// - Throws: `UnknownEnumValueError` if the raw value isn't recognized.
    ///
    func requireKnown(itemId: String? = nil) throws -> Known {
        switch self {
        case let .known(value):
            value
        case let .unknown(rawValue):
            throw UnknownEnumValueError(Known.self, rawValue: rawValue, itemId: itemId)
        }
    }
}

// MARK: - Sendable

extension OpenEnum: Sendable where Known: Sendable, Known.RawValue: Sendable {}

// MARK: - CustomStringConvertible

extension OpenEnum: CustomStringConvertible {
    public var description: String {
        switch self {
        case let .known(value): "\(value)"
        case let .unknown(rawValue): "unknown(\(rawValue))"
        }
    }
}
