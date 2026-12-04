import BitwardenKit
import Foundation

// MARK: - DesktopAutotypePairingUri

/// A Desktop Autotype Pairing URI, saved as a login URI by the desktop app to pair the login with a
/// desktop app for Autotype:
///
/// `desktopapp://autotype?version=<version>&data=<data>`
///
/// - `version` is the SemVer version of this URI format. Only major version 1 is supported.
/// - `data` is the Autotype Pairing Data, stored as unpadded base64url encoded UTF-8 JSON.
///
/// This mirrors the source of truth in the clients repo:
/// `libs/common/src/desktop-native/models/desktop-autotype-pairing-uri.ts` and
/// `libs/common/src/desktop-native/models/autotype-pairing-data.ts`.
///
/// Mobile can't create or edit pairings, so this only reads the URI. The saved URI string must be
/// kept and written back unchanged.
///
/// The URI holds decrypted vault data (including the paired app's path), so it must never be logged.
///
struct DesktopAutotypePairingUri: Equatable {
    // MARK: Type Properties

    /// The prefix of every login URI that pairs the login with a desktop app.
    static let desktopAppUriPrefix = "desktopapp://"

    /// Everything before the query of a pairing URI.
    static let pairingUriBase = "\(desktopAppUriPrefix)autotype?"

    // MARK: Properties

    /// The name of the paired app. Never empty.
    let appName: String

    // MARK: Initialization

    /// Creates a `DesktopAutotypePairingUri` from a saved login URI string.
    ///
    /// - Parameter uri: The login URI string.
    /// - Returns: `nil` if the string is not a valid pairing URI of a supported version, with data
    ///   that adheres to a 1.x.y version of the Autotype Pairing Data Schema.
    ///
    init?(uri: String) {
        guard uri.hasPrefix(Self.pairingUriBase), !uri.contains("#") else { return nil }

        let params = Self.queryParameters(String(uri.dropFirst(Self.pairingUriBase.count)))
        guard let version = params.first(where: { $0.name == "version" })?.value,
              Self.isSupportedVersion(version),
              let encodedData = params.first(where: { $0.name == "data" })?.value,
              let data = try? Data(base64urlEncoded: encodedData),
              let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let appName = Self.validatedAppName(in: json)
        else {
            return nil
        }

        self.appName = appName
    }

    // MARK: Static Methods

    /// Whether a login URI is a desktop app URI, which starts with the exact, lowercase
    /// `desktopapp://` prefix. When the `windows-desktop-autotype-ga` feature flag is enabled,
    /// desktop app URIs are shown as desktop apps rather than websites, and aren't used to autofill.
    ///
    /// Unlike the clients, case and surrounding whitespace aren't ignored: the desktop app always
    /// writes the exact prefix, and users can't type desktop app URIs.
    ///
    /// - Parameter uri: The login URI string.
    /// - Returns: Whether the URI is a desktop app URI.
    ///
    static func isDesktopAppUri(_ uri: String?) -> Bool {
        uri?.hasPrefix(desktopAppUriPrefix) ?? false
    }

    // MARK: Private Static Methods

    /// Whether the value is a non-empty string.
    private static func isNonEmptyString(_ value: Any?) -> Bool {
        guard let string = value as? String else { return false }
        return !string.isEmpty
    }

    /// Whether the value is a JSON number that's an integer greater than or equal to zero.
    private static func isNonNegativeInteger(_ value: Any?) -> Bool {
        // `JSONSerialization` returns booleans as `NSNumber` too, so they're excluded explicitly.
        guard let number = value as? NSNumber,
              CFGetTypeID(number) != CFBooleanGetTypeID()
        else {
            return false
        }
        let double = number.doubleValue
        return double.isFinite && double >= 0 && double.rounded() == double
    }

    /// Whether the value is a 1.x.y Autotype Pairing Data Schema version.
    private static func isSchemaVersion(_ value: Any?) -> Bool {
        guard let schemaVersion = value as? [String: Any],
              isNonNegativeInteger(schemaVersion["major"]),
              (schemaVersion["major"] as? NSNumber)?.doubleValue == 1
        else {
            return false
        }
        return isNonNegativeInteger(schemaVersion["minor"]) && isNonNegativeInteger(schemaVersion["patch"])
    }

    /// Whether the pairing URI format version is supported (any 1.x.y version).
    private static func isSupportedVersion(_ version: String) -> Bool {
        // `\z` is used rather than `$`, which would also match before a trailing line break.
        version.range(of: #"^1\.[0-9]+\.[0-9]+\z"#, options: .regularExpression) != nil
    }

    /// Parses the query of a pairing URI into its name and value pairs, in their original order,
    /// decoding them the same way as `URLSearchParams` in the clients.
    ///
    /// - Parameter query: The query of the URI, without the leading `?`.
    /// - Returns: The decoded query parameters.
    ///
    private static func queryParameters(_ query: String) -> [(name: String, value: String)] {
        func decode(_ component: Substring) -> String {
            let string = component.replacingOccurrences(of: "+", with: " ")
            return string.removingPercentEncoding ?? string
        }

        return query.split(separator: "&", omittingEmptySubsequences: true).map { pair in
            guard let separatorIndex = pair.firstIndex(of: "=") else {
                return (decode(pair), "")
            }
            return (decode(pair[..<separatorIndex]), decode(pair[pair.index(after: separatorIndex)...]))
        }
    }

    /// Validates the Autotype Pairing Data and returns the paired app's name.
    ///
    /// Every object must have its required properties, and every property must have the type and
    /// value constraints of the 1.0.0 schema. Unknown properties are ignored.
    ///
    /// - Parameter json: The decoded pairing data JSON object.
    /// - Returns: The paired app's name, or `nil` if the data isn't valid.
    ///
    private static func validatedAppName(in json: [String: Any]) -> String? {
        guard let metadata = json["metadata"] as? [String: Any],
              isSchemaVersion(metadata["schemaVersion"]),
              isNonNegativeInteger(metadata["pairingTimestamp"]),
              let appData = json["appData"] as? [String: Any],
              isNonEmptyString(appData["normalizedPath"]),
              let appName = appData["name"] as? String, !appName.isEmpty,
              let clientData = json["clientData"] as? [String: Any],
              isNonEmptyString(clientData["packagingType"])
        else {
            return nil
        }
        return appName
    }
}
