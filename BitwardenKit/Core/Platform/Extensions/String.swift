import CryptoKit
import Foundation
import SwiftUI

// MARK: - URLDecodingError

/// Errors that can be encountered when attempting to decode a string from it's url encoded format.
public enum URLDecodingError: Error, Equatable {
    /// The provided string is an invalid length.
    ///
    /// Base64 encoded strings are padded at the end with `=` characters to ensure that the length of the resulting
    /// value is divisible by `4`. However, Base64 encoded strings _cannot_ have a remainder of `1` when divided by
    /// `4`.
    ///
    /// Example: `YMFhY` is considered invalid, and attempting to decode this value from a url or header value will
    /// throw this error.
    ///
    case invalidLength
}

// MARK: - String

public extension String {
    // MARK: Type Properties

    /// En-dashes are used to represent number ranges. https://en.wikipedia.org/wiki/Dash#En_dash
    static let enDash = "\u{2013}"

    /// Double paragraph breaks to show the next line of text separated by a blank line.
    static let newLine = "\n\n"

    /// Matches a URI scheme at the start of a string: a letter followed by letters, digits, `+`,
    /// `-`, or `.` (RFC 3986), then `:`. A colon followed by a port (1 to 5 digits, then the end of
    /// the string or `/`, `?`, or `#`) isn't a scheme, so `localhost:8080` and `example.com:8443/login`
    /// are treated as a host and port. It's compiled once since `httpsNormalized()` is called for
    /// every login URI when matching ciphers.
    private static let schemeRegex = try? NSRegularExpression(
        pattern: "^[A-Za-z][A-Za-z0-9+.-]*:(?!\\d{1,5}(?:[/?#]|$))",
    )

    /// A word joiner. https://en.wikipedia.org/wiki/Word_joiner
    static let wordJoiner = "\u{2060}"

    /// A zero-width space. https://en.wikipedia.org/wiki/Zero-width_space
    static let zeroWidthSpace = "\u{200B}"

    // MARK: Properties

    /// Returns a color that's generated from the hash of the characters in the string. This can be
    /// used to create a consistent color based on the provided string.
    var hashColor: Color {
        let hash = unicodeScalars.reduce(into: 0) { result, scalar in
            result = Int(scalar.value) + ((result << 5) &- result)
        }

        let color = (0 ..< 3).reduce(into: "#") { result, index in
            let value = (hash >> (index * 8)) & 0xFF
            result += String(value, radix: 16).leftPadding(toLength: 2, withPad: "0")
        }

        return Color(hex: color)
    }

    /// Returns a SHA256-hashed version of this string as a hexadecimal string.
    var hexSHA256Hash: String {
        let hashedData = SHA256.hash(data: Data(utf8))
        return hashedData.map { String(format: "%02hhx", $0) }.joined()
    }

    /// The lowercased host of the string as an `http` or `https` URI, or `nil` if it isn't one.
    ///
    /// Surrounding whitespace is ignored, and a string without a scheme (e.g. `www.example.com`) is
    /// treated as an `https` URI. The host doesn't include the scheme, port, or path.
    ///
    /// # Examples
    /// ```swift
    /// "https://www.example.com/login".httpHost // "www.example.com"
    /// "WWW.Example.com:8080".httpHost          // "www.example.com"
    /// "iosapp://com.example.app".httpHost      // nil
    /// ```
    ///
    var httpHost: String? {
        // Add a scheme before parsing, since a URI without one (e.g. `192.168.1.1:8080`) may not be
        // parsed as a URL.
        guard let url = URL(string: trimmingCharacters(in: .whitespacesAndNewlines).httpsNormalized()),
              url.hasHTTPScheme,
              let host = url.host?.lowercased(), !host.isEmpty else {
            return nil
        }
        return host
    }

    /// A Boolean value indicating whether the string represents the "bitwarden" scheme for custom
    /// "bitwarden://" app URLs
    var isBitwardenAppScheme: Bool {
        self == "bitwarden"
    }

    /// Returns `true` if the URL is valid.
    var isValidURL: Bool {
        guard rangeOfCharacter(from: .whitespaces) == nil else { return false }

        let urlString: String = if starts(with: "https://") || starts(with: "http://") {
            self
        } else {
            "https://" + self
        }

        if #available(iOS 16, *) {
            return (try? URL(urlString, strategy: .url)) != nil
        } else {
            return URL(string: urlString) != nil
        }
    }

    /// Returns a new string that has been percent-encoded.
    /// This is aggressive compared to the W3C recommendations and percent-encodes
    /// all non-alphanumeric characters.
    var percentEncoded: String? {
        addingPercentEncoding(withAllowedCharacters: .alphanumerics)
    }

    // MARK: Methods

    /// Formats a credit card number by inserting spaces every 4 digits.
    /// Only formats if the string contains only digits, otherwise returns the original string.
    ///
    /// - Returns: A formatted credit card number with spaces every 4 digits,
    /// or the original string if not a valid card number.
    ///
    func formattedCreditCardNumber() -> String {
        // Only format if the string contains only digits and spaces
        let digitsOnly = replacingOccurrences(of: " ", with: "")
        guard digitsOnly.allSatisfy(\.isNumber) else {
            return self
        }

        // Insert spaces every 4 digits
        var result = ""
        for (index, character) in digitsOnly.enumerated() {
            if index > 0, index % 4 == 0 {
                result += " "
            }
            result += String(character)
        }

        return result
    }

    /// Validates whether the string is a valid email address.
    ///
    /// - Parameter useStrictValidation: If `true`, validates against a regex pattern requiring
    ///   a properly formatted email (e.g., `user@domain.com`). If `false`, only checks for
    ///   the presence of an `@` symbol. Defaults to `true`.
    /// - Returns: `true` if the string is a valid email according to the validation mode.
    ///
    func isValidEmail(useStrictValidation: Bool = true) -> Bool {
        if useStrictValidation {
            let emailRegex = "^[A-Za-z0-9._%+-/*]+@[A-Za-z0-9.-]+\\.[A-Za-z]{2,}$"
            return range(of: emailRegex, options: .regularExpression) != nil
        } else {
            return contains("@")
        }
    }

    /// Returns a copy of the string, padded to the specified length on the left side with the
    /// provided padding character.
    ///
    /// - Parameters:
    ///   - toLength: The length of the string to return. If the string's length is less than this,
    ///     it will be padded with the provided character on the left/leading side.
    ///   - character: The character to use for padding.
    /// - Returns: A copy of the string, padded to the specified length on the left side.
    ///
    func leftPadding(toLength: Int, withPad character: Character) -> String {
        if count < toLength {
            String(repeatElement(character, count: toLength - count)) + self
        } else {
            String(suffix(toLength))
        }
    }

    /// Returns a normalized URL string with a scheme and no trailing slash.
    ///
    /// This method performs two normalization operations:
    /// 1. Removes any trailing slash from the URL
    /// 2. Prefixes the URL with `https://` if it doesn't start with a scheme
    ///
    /// Any existing scheme is preserved as-is (after removing any trailing slash), including
    /// non-web schemes such as app URIs (e.g. `iosapp://`), schemes without `//` (e.g. `mailto:`),
    /// and schemes in uppercase. A host followed by a port (e.g. `localhost:8080`) isn't treated as a
    /// scheme, and neither is a `://` later in the string, such as in a query parameter.
    ///
    /// - Returns: A normalized URL string suitable for consistent URL matching and comparison.
    ///
    /// # Examples
    /// ```swift
    /// "example.com".httpsNormalized()              // "https://example.com"
    /// "example.com/".httpsNormalized()             // "https://example.com"
    /// "http://example.com".httpsNormalized()       // "http://example.com"
    /// "https://example.com/".httpsNormalized()     // "https://example.com"
    /// "iosapp://com.example.app".httpsNormalized() // "iosapp://com.example.app"
    /// "mailto:admin@example.com".httpsNormalized() // "mailto:admin@example.com"
    /// "localhost:8080".httpsNormalized()           // "https://localhost:8080"
    /// ```
    ///
    func httpsNormalized() -> String {
        let stringUrl = if hasSuffix("/") {
            String(dropLast())
        } else {
            self
        }

        let range = NSRange(stringUrl.startIndex..., in: stringUrl)
        guard Self.schemeRegex?.firstMatch(in: stringUrl, range: range) != nil else {
            return "https://" + stringUrl
        }
        return stringUrl
    }

    /// Creates a new string that has been encoded for use in a url or request header.
    ///
    /// - Returns: A `String` encoded for use in a url or request header.
    ///
    func urlEncoded() -> String {
        replacingOccurrences(of: "+", with: "-")
            .replacingOccurrences(of: "/", with: "_")
            .replacingOccurrences(of: "=", with: "")
    }

    /// Creates a new string that has been decoded from a url or request header.
    ///
    /// - Throws: `URLDecodingError.invalidLength` if the length of this string is invalid.
    ///
    /// - Returns: A `String` decoded from use in a url or request header.
    ///
    func urlDecoded() throws -> String {
        let remainder = count % 4
        guard remainder != 1 else { throw URLDecodingError.invalidLength }

        return replacingOccurrences(of: "-", with: "+")
            .replacingOccurrences(of: "_", with: "/")
            .appending(String(
                repeating: "=",
                count: remainder == 0 ? 0 : 4 - remainder,
            ))
    }

    /// Returns a copy of the string with all of the whitespace characters removed.
    ///
    /// - Returns: a copy of the string with all of the whitespace characters removed.
    ///
    func whitespaceRemoved() -> String {
        replacingOccurrences(of: "\\s", with: "", options: .regularExpression)
    }

    /// Creates a new string that prevents email addresses from being turned into tappable links
    /// when interpreted in a Markdown context. It does this by
    /// applying a Word Joiner character before the @, which is sufficient
    /// to break text autodetection. However, unlike using a zero-width
    /// space, this will not affect where very long lines would be broken.
    func withoutAutomaticEmailLinks() -> String {
        replacingOccurrences(of: "@", with: "\u{2060}@")
    }
}
