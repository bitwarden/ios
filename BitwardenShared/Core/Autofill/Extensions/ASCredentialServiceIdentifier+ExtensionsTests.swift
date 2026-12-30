// swiftlint:disable:this file_name
import AuthenticationServices
import Testing

@testable import BitwardenShared

// MARK: - ASCredentialServiceIdentifierExtensionsTests

struct ASCredentialServiceIdentifierExtensionsTests {
    // MARK: Tests

    /// `covers(host:)` is `true` for a `.domain` identifier's own host and its subdomains, but not its
    /// parent domain or other hosts.
    @Test(arguments: [
        ("www.example.com", true),
        ("WWW.Example.com", true),
        ("login.www.example.com", true),
        ("example.com", false),
        ("mail.example.com", false),
        ("notwww.example.com", false),
    ])
    func covers_domain(host: String, expected: Bool) {
        let subject = ASCredentialServiceIdentifier(identifier: "www.example.com", type: .domain)
        #expect(subject.covers(host: host) == expected)
    }

    /// `covers(host:)` is only `true` for the same host when the `.domain` identifier is a public
    /// suffix.
    @Test(arguments: [
        ("com", "com", true),
        ("com", "example.com", false),
        ("co.uk", "example.co.uk", false),
    ])
    func covers_publicSuffix(domain: String, host: String, expected: Bool) {
        let subject = ASCredentialServiceIdentifier(identifier: domain, type: .domain)
        #expect(subject.covers(host: host) == expected)
    }

    /// `covers(host:)` is `false` for an identifier that isn't a `.domain` identifier.
    @Test
    func covers_url() {
        let subject = ASCredentialServiceIdentifier(identifier: "https://example.com", type: .URL)
        #expect(!subject.covers(host: "example.com"))
    }

    /// `matches(uri:)` matches a `.domain` identifier to a web URI whose host is the same or a
    /// subdomain, regardless of its scheme, port, path, or case.
    @Test(arguments: [
        ("https://www.example.com", true),
        ("http://WWW.EXAMPLE.COM:8080/login", true),
        ("www.example.com/login", true),
        ("https://login.www.example.com", true),
        ("https://example.com", false),
        ("https://notwww.example.com", false),
        ("iosapp://www.example.com", false),
    ])
    func matches_domain(uri: String, expected: Bool) {
        let subject = ASCredentialServiceIdentifier(identifier: "www.example.com", type: .domain)
        #expect(subject.matches(uri: uri) == expected)
    }

    /// `matches(uri:)` matches a `.URL` identifier to the same URI, ignoring surrounding whitespace
    /// and compared with a default `https://` scheme and without a trailing slash.
    @Test(arguments: [
        ("https://www.example.com/login", true),
        ("https://www.example.com/login/", true),
        ("www.example.com/login", true),
        (" https://www.example.com/login ", true),
        ("http://www.example.com/login", false),
        ("https://www.example.com", false),
    ])
    func matches_url(uri: String, expected: Bool) {
        let subject = ASCredentialServiceIdentifier(identifier: "https://www.example.com/login", type: .URL)
        #expect(subject.matches(uri: uri) == expected)
    }

    /// `normalizedURI` prepends "https://" for a domain identifier.
    @Test
    func normalizedURI_domain() {
        let subject = ASCredentialServiceIdentifier(identifier: "example.com", type: .domain)
        #expect(subject.normalizedURI == "https://example.com")
    }

    /// `normalizedURI` returns the identifier unchanged for an app identifier.
    @available(iOS 26.2, *)
    @Test
    func normalizedURI_app() {
        let subject = ASCredentialServiceIdentifier(identifier: "com.example.app", type: .app)
        #expect(subject.normalizedURI == "com.example.app")
    }

    /// `normalizedURI` returns the identifier unchanged for a URL identifier.
    @Test
    func normalizedURI_url() {
        let subject = ASCredentialServiceIdentifier(identifier: "https://example.com/login", type: .URL)
        #expect(subject.normalizedURI == "https://example.com/login")
    }
}
