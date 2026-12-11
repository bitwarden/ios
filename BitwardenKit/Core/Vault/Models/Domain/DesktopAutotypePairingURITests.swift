import BitwardenKitMocks
import BitwardenSdk
import Foundation
import Testing

@testable import BitwardenKit

// MARK: - DesktopAutotypePairingURITests

struct DesktopAutotypePairingURITests {
    // MARK: Private Static Methods

    /// Returns the unpadded base64url encoding of the JSON object.
    private static func encodedData(_ json: [String: Any]) throws -> String {
        try JSONSerialization.data(withJSONObject: json).base64urlEncodedString()
    }

    /// Returns valid pairing data, optionally setting or removing the value at a key path.
    private static func pairingData(setting path: [String] = [], to value: Any? = nil) -> [String: Any] {
        let json: [String: Any] = [
            "metadata": [
                "schemaVersion": ["major": 1, "minor": 0, "patch": 0],
                "pairingTimestamp": 1_796_328_603,
            ],
            "appData": [
                "name": "Teams",
                "normalizedPath": "C:\\Program Files\\Teams\\teams.exe",
            ],
            "clientData": [
                "packagingType": "windows-exe",
            ],
        ]
        guard !path.isEmpty else { return json }
        return setting(value, at: path[...], in: json)
    }

    /// Returns the JSON object with the value at the key path set, or removed if `value` is `nil`.
    private static func setting(_ value: Any?, at path: ArraySlice<String>, in json: [String: Any]) -> [String: Any] {
        var json = json
        guard let key = path.first else { return json }
        if path.count == 1 {
            json[key] = value
        } else {
            json[key] = setting(value, at: path.dropFirst(), in: json[key] as? [String: Any] ?? [:])
        }
        return json
    }

    /// Returns a pairing URI with the version and pairing data.
    private static func uri(version: String = "1.0.0", json: [String: Any] = pairingData()) throws -> String {
        try "desktopapp://autotype?version=\(version)&data=\(encodedData(json))"
    }

    // MARK: init(uri:)

    /// `init(uri:)` reads the app name from a valid pairing URI saved by the desktop app.
    @Test
    func init_validURI() {
        #expect(DesktopAutotypePairingURI(uri: DesktopAutotypePairingURI.fixtureURI)?.appName == "Microsoft Teams")
    }

    /// `init(uri:)` accepts any 1.x.y version of the URI format and schema, with unknown query
    /// parameters and JSON properties.
    @Test
    func init_validLaterMinorVersions() throws {
        var json = Self.pairingData()
        json["unknown"] = "value"
        json["metadata"] = [
            "schemaVersion": ["major": 1, "minor": 4, "patch": 2],
            "pairingTimestamp": 0,
            "extra": true,
        ]
        json["clientData"] = ["packagingType": "linux-flatpak"]
        let uri = try Self.uri(version: "1.12.3", json: json) + "&future=param"
        #expect(DesktopAutotypePairingURI(uri: uri)?.appName == "Teams")
    }

    /// `init(uri:)` accepts the data before the version, and only reads the first of each.
    @Test
    func init_validParameterOrder() throws {
        let data = try Self.encodedData(Self.pairingData())
        let uri = "desktopapp://autotype?data=\(data)&version=1.0.0&version=2.0.0"
        #expect(DesktopAutotypePairingURI(uri: uri)?.appName == "Teams")
    }

    /// `init(uri:)` returns `nil` for URIs that aren't pairing URIs of a supported version.
    @Test(arguments: [
        "",
        "https://bitwarden.com",
        "desktopapp://",
        "desktopapp://autotype",
        "desktopapp://autotype?",
        "desktopapp://other?version=1.0.0",
        "desktopapp://autotype?version=1.0.0",
        "desktopapp://autotype?version=1.0.0&data=",
        "desktopapp://autotype?version=1.0.0&data=not-base64!",
        "desktopapp://autotype?version=1.0.0&data=eyJ9",
    ])
    func init_invalidURI(uri: String) {
        #expect(DesktopAutotypePairingURI(uri: uri) == nil)
    }

    /// `init(uri:)` returns `nil` for unsupported versions of the URI format.
    @Test(arguments: ["", "1", "1.0", "1.0.0.0", "2.0.0", "0.1.0", "v1.0.0", "1.0.0-beta", "1.0.0\n"])
    func init_invalidVersion(version: String) throws {
        let uri = try Self.uri(version: version.addingPercentEncoding(withAllowedCharacters: .alphanumerics) ?? "")
        #expect(DesktopAutotypePairingURI(uri: uri) == nil)
    }

    /// `init(uri:)` returns `nil` for a valid pairing URI with a fragment, a different case prefix, or
    /// leading whitespace.
    @Test(arguments: [
        DesktopAutotypePairingURI.fixtureURI + "#fragment",
        DesktopAutotypePairingURI.fixtureURI.replacingOccurrences(of: "desktopapp", with: "DesktopApp"),
        " " + DesktopAutotypePairingURI.fixtureURI,
    ])
    func init_invalidPrefixOrFragment(uri: String) {
        #expect(DesktopAutotypePairingURI(uri: uri) == nil)
    }

    /// `init(uri:)` returns `nil` for pairing data that doesn't adhere to the 1.x.y schema.
    @Test(arguments: [
        ["metadata"],
        ["appData"],
        ["clientData"],
        ["metadata", "schemaVersion"],
        ["metadata", "pairingTimestamp"],
        ["metadata", "schemaVersion", "major"],
        ["metadata", "schemaVersion", "minor"],
        ["metadata", "schemaVersion", "patch"],
        ["appData", "name"],
        ["appData", "normalizedPath"],
        ["clientData", "packagingType"],
    ])
    func init_invalidDataMissingProperty(path: [String]) throws {
        let json = Self.pairingData(setting: path, to: nil)
        #expect(try DesktopAutotypePairingURI(uri: Self.uri(json: json)) == nil)
    }

    /// `init(uri:)` returns `nil` for pairing data with property values that don't match the schema.
    /// Each value is a JSON literal, so the values are decoded the same way as the pairing data.
    @Test(arguments: [
        (["metadata", "schemaVersion", "major"], "2"),
        (["metadata", "schemaVersion", "major"], "0"),
        (["metadata", "schemaVersion", "major"], #""1""#),
        (["metadata", "schemaVersion", "major"], "true"),
        (["metadata", "schemaVersion", "minor"], "-1"),
        (["metadata", "schemaVersion", "minor"], "1.5"),
        (["metadata", "schemaVersion", "patch"], "null"),
        (["metadata", "pairingTimestamp"], "-1"),
        (["metadata", "pairingTimestamp"], "1.5"),
        (["metadata", "pairingTimestamp"], #""1796328603""#),
        (["metadata", "pairingTimestamp"], "false"),
        (["metadata", "schemaVersion"], "[1, 0, 0]"),
        (["appData", "name"], #""""#),
        (["appData", "name"], "1"),
        (["appData", "normalizedPath"], #""""#),
        (["clientData", "packagingType"], #""""#),
        (["clientData"], #""windows-exe""#),
    ] as [([String], String)])
    func init_invalidDataValues(path: [String], jsonValue: String) throws {
        let value = try JSONSerialization.jsonObject(with: Data(jsonValue.utf8), options: .fragmentsAllowed)
        let json = Self.pairingData(setting: path, to: value)
        #expect(try DesktopAutotypePairingURI(uri: Self.uri(json: json)) == nil)
    }

    /// `init(uri:)` accepts integers written as whole decimal numbers, like JavaScript does.
    @Test
    func init_validWholeDecimalNumbers() throws {
        let json = Self.pairingData(setting: ["metadata", "pairingTimestamp"], to: 5.0)
        #expect(try DesktopAutotypePairingURI(uri: Self.uri(json: json))?.appName == "Teams")
    }

    // MARK: LoginUriView.isDesktopAppURI

    /// `isDesktopAppURI` returns `true` for URIs that start with the exact, lowercase
    /// `desktopapp://` prefix, whether or not they're valid pairings.
    @Test(arguments: [
        DesktopAutotypePairingURI.fixtureURI,
        "desktopapp://anything",
        "desktopapp://invalid",
    ])
    func isDesktopAppURI_desktopAppURIs(uri: String) {
        #expect(LoginUriView(uri: uri, match: nil, uriChecksum: nil).isDesktopAppURI)
    }

    /// `isDesktopAppURI` returns `false` for URIs that don't start with the exact, lowercase
    /// `desktopapp://` prefix.
    @Test(arguments: [
        nil,
        "",
        "https://bitwarden.com",
        "iosapp://com.bitwarden",
        "DesktopApp://autotype",
        " desktopapp://autotype",
        "desktopapp:autotype",
    ] as [String?])
    func isDesktopAppURI_otherURIs(uri: String?) {
        #expect(!LoginUriView(uri: uri, match: nil, uriChecksum: nil).isDesktopAppURI)
    }
}
