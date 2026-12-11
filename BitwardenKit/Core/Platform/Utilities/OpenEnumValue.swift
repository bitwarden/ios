// MARK: - OpenEnumValue

/// A property wrapper over `OpenEnum` for a required enum that has no sensible fallback value,
/// where an unrecognized value means the item should be dropped or an error thrown.
///
/// The value is required on the wire: a missing key or a `null` value fails decoding, like any
/// other required property. Only an unrecognized raw value is tolerated.
///
/// The wrapped value is the known enum value, or `nil` if the raw value is unrecognized. It is
/// never `nil` because the value was missing. The projected value (`$property`) is the underlying
/// `OpenEnum`, which preserves the original raw value for logging and encoding.
///
/// Unlike a bare `OpenEnum` property, the memberwise initializer takes the plain enum value, so
/// fixtures and tests don't need to wrap known values in `.known(...)`.
///
/// The wrapped value is read-only. To change the value, set the projected value instead (e.g.
/// `model.$type = .known(.login)` or `model.$type = .unknown(99)`).
///
/// ```swift
/// struct PolicyResponseModel: Codable {
///     @OpenEnumValue var type: PolicyType?
/// }
///
/// response.type           // PolicyType?, nil if the server sent an unrecognized value
/// response.$type          // OpenEnum<PolicyType>
/// response.$type.rawValue // 23
/// ```
///
@propertyWrapper
public struct OpenEnumValue<Known: RawRepresentable> where Known.RawValue: Codable {
    // MARK: Properties

    /// The underlying value, which preserves unrecognized raw values.
    ///
    /// - Precondition: The wrapper was given a value. Accessing this on a wrapper created with
    ///   `init(wrappedValue: nil)` and never assigned a value is a programmer error and traps,
    ///   since there's no value to return. This can only happen in code that creates a model
    ///   directly (e.g. a test fixture), never from decoding.
    ///
    public var projectedValue: OpenEnum<Known> {
        get {
            guard let value else {
                preconditionFailure("OpenEnumValue<\(Known.self)> requires a value, but was initialized with nil.")
            }
            return value
        }
        set {
            value = newValue
        }
    }

    /// The known enum value, or `nil` if the raw value is unrecognized (or if the wrapper was
    /// created with `init(wrappedValue: nil)` and never assigned a value).
    public var wrappedValue: Known? {
        value?.knownValue
    }

    /// The stored value. This is only `nil` for a placeholder created by `init(wrappedValue: nil)`.
    private var value: OpenEnum<Known>?

    // MARK: Initialization

    /// Initialize an `OpenEnumValue` with a known enum value.
    ///
    /// The parameter is optional only because a property wrapper's `init(wrappedValue:)` must take
    /// the same type as `wrappedValue`. The value is required, so `nil` is a programmer error: a
    /// wrapper created with `nil` (and not assigned a value since) has a `nil` wrapped value,
    /// throws when encoded, and traps if its projected value is accessed. Use `init(_:)` to
    /// create an unrecognized value.
    ///
    /// The trap is deferred to access rather than raised here because Swift implicitly
    /// initializes a property wrapper whose wrapped value is optional with `init(wrappedValue: nil)`,
    /// including in a synthesized `init(from:)` before the decoded value replaces it.
    ///
    /// - Parameter wrappedValue: The known enum value. Must not be `nil`.
    ///
    public init(wrappedValue: Known?) {
        value = wrappedValue.map(OpenEnum.known)
    }

    /// Initialize an `OpenEnumValue` with an `OpenEnum`, which may be unrecognized.
    ///
    /// - Parameter value: The underlying `OpenEnum` value.
    ///
    public init(_ value: OpenEnum<Known>) {
        self.value = value
    }
}

// MARK: - Decodable

extension OpenEnumValue: Decodable {
    public init(from decoder: any Decoder) throws {
        // A `null` value throws `DecodingError.valueNotFound`, and a missing key throws
        // `DecodingError.keyNotFound` via the synthesized `Decodable` conformance.
        value = try OpenEnum<Known>(from: decoder)
    }
}

// MARK: - Encodable

extension OpenEnumValue: Encodable {
    public func encode(to encoder: any Encoder) throws {
        // Throw rather than omit the value, since omitting it would produce JSON that fails to
        // decode, moving the failure further from its cause.
        guard let value else {
            throw EncodingError.invalidValue(
                Known?.none as Any,
                EncodingError.Context(
                    codingPath: encoder.codingPath,
                    debugDescription: "OpenEnumValue<\(Known.self)> requires a value, but was initialized with nil.",
                ),
            )
        }
        try value.encode(to: encoder)
    }
}

// MARK: - Equatable

extension OpenEnumValue: Equatable where Known: Equatable, Known.RawValue: Equatable {}

// MARK: - Hashable

extension OpenEnumValue: Hashable where Known: Hashable, Known.RawValue: Hashable {}

// MARK: - Sendable

extension OpenEnumValue: Sendable where Known: Sendable, Known.RawValue: Sendable {}
