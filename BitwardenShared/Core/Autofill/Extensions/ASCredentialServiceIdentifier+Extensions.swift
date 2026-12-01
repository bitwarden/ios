import AuthenticationServices
import BitwardenKit

public extension ASCredentialServiceIdentifier {
    /// Returns the identifier normalized to a URI string.
    var normalizedURI: String {
        switch type {
        case .domain: "https://" + identifier
        case .app, .URL: identifier
        @unknown default: identifier
        }
    }
}

extension ASCredentialServiceIdentifier {
    // MARK: Methods

    /// Returns whether a `.domain` identifier covers a host, the way the system matches it when
    /// suggesting credentials: the same host, or a subdomain of it. For example, `example.com` covers
    /// `www.example.com`, but `www.example.com` doesn't cover `example.com`.
    ///
    /// A domain that's a public suffix (e.g. `com` or `co.uk`) only covers the same host.
    ///
    /// - Parameter host: The host to check, without a scheme, port, or path.
    /// - Returns: `true` if this is a `.domain` identifier that covers the host.
    ///
    func covers(host: String) -> Bool {
        guard type == .domain else { return false }

        let domain = identifier.lowercased()
        let host = host.lowercased()
        if host == domain {
            return true
        }

        guard host.hasSuffix("." + domain),
              let domainURL = URL(string: "https://" + domain) else {
            return false
        }
        return DomainName.parseBaseDomain(url: domainURL) != nil
    }

    /// Returns whether a URI, such as the URI of a save-password request, refers to the service
    /// this identifier was registered for.
    ///
    /// - A `.domain` identifier matches a web URI whose host it covers (see `covers(host:)`),
    ///   regardless of its scheme, port, or path.
    /// - A `.URL` identifier matches the same URI, ignoring surrounding whitespace and compared with a
    ///   default `https://` scheme and without a trailing slash, so `www.example.com` matches
    ///   `https://www.example.com/`.
    /// - Any other identifier matches the same identifier string.
    ///
    /// - Parameter uri: The URI to compare with this identifier.
    /// - Returns: `true` if the URI refers to this identifier's service.
    ///
    func matches(uri: String) -> Bool {
        switch type {
        case .domain:
            uri.httpHost.map { covers(host: $0) } ?? false
        case .URL:
            identifier.httpsNormalized() == uri.trimmingCharacters(in: .whitespacesAndNewlines).httpsNormalized()
        case .app:
            identifier == uri
        @unknown default:
            identifier == uri
        }
    }
}
