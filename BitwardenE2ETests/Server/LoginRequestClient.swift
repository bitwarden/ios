import Foundation

// MARK: - ServerLoginRequest

/// A login request created on the server by a device that wants to log in.
///
struct ServerLoginRequest {
    /// The code the requesting device uses to read the answer.
    let accessCode: String

    /// The request's ID.
    let id: String

    /// The ID of the user the request is for.
    let userId: String
}

// MARK: - LoginRequestClientError

/// The reasons a login request call fails.
///
enum LoginRequestClientError: LocalizedError, CustomStringConvertible {
    /// The RSA key pair of the requesting device couldn't be generated.
    case keyGenerationFailed

    /// The request didn't finish or returned a status code other than 2xx.
    case requestFailed(method: String, path: String, detail: String)

    var description: String {
        switch self {
        case .keyGenerationFailed:
            "The login request's RSA key pair couldn't be generated."
        case let .requestFailed(method, path, detail):
            "Login request \(method) \(path) failed: \(detail)"
        }
    }

    var errorDescription: String? { description }
}

// MARK: - LoginRequestClient

/// Acts as the device that asks to log in: creates a login request and reads its answer.
///
final class LoginRequestClient {
    // MARK: Types

    private struct CreateBody: Encodable {
        let email: String
        let publicKey: String
        let deviceIdentifier: String
        let accessCode: String
        let type: Int
    }

    private struct CreateResponse: Decodable {
        let id: String
    }

    private struct AnswerResponse: Decodable {
        let requestApproved: Bool?
        let responseDate: String?
    }

    // MARK: Type Properties

    /// The longest access code the server accepts.
    private static let accessCodeLength = 25

    /// How often the answer is polled.
    private static let answerPollInterval: TimeInterval = 0.5

    /// The server's `AuthRequestType` value for a request that logs in and unlocks.
    private static let authenticateAndUnlockType = 0

    /// The ASN.1 header that wraps a PKCS#1 RSA 2048 public key into the SubjectPublicKeyInfo
    /// structure the server expects.
    private static let rsa2048SubjectPublicKeyInfoHeader: [UInt8] = [
        0x30, 0x82, 0x01, 0x22, 0x30, 0x0D, 0x06, 0x09, 0x2A, 0x86, 0x48, 0x86,
        0xF7, 0x0D, 0x01, 0x01, 0x01, 0x05, 0x00, 0x03, 0x82, 0x01, 0x0F, 0x00,
    ]

    /// The size of a PKCS#1 RSA 2048 public key with the default exponent, which the header assumes.
    private static let rsa2048PublicKeyByteCount = 270

    // MARK: Properties

    private let apiURL: URL
    private let session: URLSession

    // MARK: Initialization

    /// Creates a client for the server under test.
    ///
    init(configuration: E2EConfiguration) {
        apiURL = configuration.serverURL.appendingPathComponent("api")
        let sessionConfiguration = URLSessionConfiguration.ephemeral
        sessionConfiguration.timeoutIntervalForRequest = E2ETimeouts.seederRequest
        session = URLSession(configuration: sessionConfiguration)
    }

    // MARK: Type Methods

    /// Generates an RSA 2048 key pair and returns its public key, base64 encoded. The private key
    /// is discarded: the suite never decrypts the answer.
    ///
    private static func makePublicKey() throws -> String {
        let attributes: [CFString: Any] = [kSecAttrKeyType: kSecAttrKeyTypeRSA, kSecAttrKeySizeInBits: 2048]
        var error: Unmanaged<CFError>?
        guard let privateKey = SecKeyCreateRandomKey(attributes as CFDictionary, &error),
              let publicKey = SecKeyCopyPublicKey(privateKey),
              let pkcs1 = SecKeyCopyExternalRepresentation(publicKey, &error) as Data?,
              pkcs1.count == rsa2048PublicKeyByteCount
        else {
            error?.release()
            throw LoginRequestClientError.keyGenerationFailed
        }
        return (Data(rsa2048SubjectPublicKeyInfoHeader) + pkcs1).base64EncodedString()
    }

    // MARK: Methods

    /// Creates a login request for an account from one of its known devices.
    ///
    func createLoginRequest(for account: SeededAccount, from device: SeededDevice) throws -> ServerLoginRequest {
        let accessCode = String(UUID().uuidString.replacingOccurrences(of: "-", with: "").prefix(Self.accessCodeLength))
        let body = try JSONEncoder().encode(CreateBody(
            email: account.email,
            publicKey: Self.makePublicKey(),
            deviceIdentifier: device.identifier,
            accessCode: accessCode,
            type: Self.authenticateAndUnlockType,
        ))
        let data = try send(
            method: "POST",
            path: "auth-requests",
            body: body,
            headers: ["Device-Identifier": device.identifier, "Device-Type": String(device.type)],
        )
        let response = try JSONDecoder().decode(CreateResponse.self, from: data)
        return ServerLoginRequest(accessCode: accessCode, id: response.id, userId: account.userId)
    }

    /// Whether the request was approved, or `nil` while it hasn't been answered.
    ///
    func answer(to request: ServerLoginRequest) throws -> Bool? {
        let data = try send(
            method: "GET",
            path: "auth-requests/\(request.id)/response",
            query: [URLQueryItem(name: "code", value: request.accessCode)],
        )
        let response = try JSONDecoder().decode(AnswerResponse.self, from: data)
        return response.responseDate == nil ? nil : response.requestApproved
    }

    /// Polls until the request is answered and returns whether it was approved.
    ///
    func waitForAnswer(to request: ServerLoginRequest, timeout: TimeInterval = E2ETimeouts.screen) throws -> Bool? {
        let deadline = Date().addingTimeInterval(timeout)
        repeat {
            if let approved = try answer(to: request) { return approved }
            Thread.sleep(forTimeInterval: Self.answerPollInterval)
        } while Date() < deadline
        return nil
    }

    // MARK: Private

    private func send(
        method: String,
        path: String,
        body: Data? = nil,
        query: [URLQueryItem] = [],
        headers: [String: String] = [:],
    ) throws -> Data {
        var components = URLComponents(url: apiURL.appendingPathComponent(path), resolvingAgainstBaseURL: false)!
        if !query.isEmpty { components.queryItems = query }
        var request = URLRequest(url: components.url!)
        request.httpMethod = method
        request.httpBody = body
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        for (field, value) in headers {
            request.setValue(value, forHTTPHeaderField: field)
        }

        let finished = DispatchSemaphore(value: 0)
        var outcome: Result<(Data, URLResponse), Error>?
        session.dataTask(with: request) { data, response, error in
            if let data, let response {
                outcome = .success((data, response))
            } else {
                outcome = .failure(error ?? URLError(.unknown))
            }
            finished.signal()
        }.resume()
        guard finished.wait(timeout: .now() + E2ETimeouts.seederRequest + 5) == .success, let outcome else {
            throw LoginRequestClientError.requestFailed(method: method, path: path, detail: "timed out")
        }
        switch outcome {
        case let .success((data, response)):
            let statusCode = (response as? HTTPURLResponse)?.statusCode ?? -1
            guard (200 ..< 300).contains(statusCode) else {
                throw LoginRequestClientError.requestFailed(method: method, path: path, detail: "status \(statusCode)")
            }
            return data
        case let .failure(error as NSError):
            throw LoginRequestClientError.requestFailed(
                method: method,
                path: path,
                detail: "\(error.domain) \(error.code)",
            )
        }
    }
}
