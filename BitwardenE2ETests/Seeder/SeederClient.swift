import Foundation

// MARK: - SeederError

/// The errors thrown by `SeederClient`.
///
enum SeederError: LocalizedError, CustomStringConvertible {
    /// The request never got a response. Only the error's domain and code are kept, because its
    /// description names the host.
    case requestFailed(method: String, path: String, domain: String, code: Int)

    /// The seeder didn't answer within `E2ETimeouts.seederRequest`.
    case timedOut(method: String, path: String)

    /// The seeder didn't return a unique email for the one requested. Without it the play isn't
    /// tracked, so deleting the play would remove nothing.
    case emailNotMangled(requested: String)

    /// The seeder answered with a status code other than 2xx.
    case unexpectedStatus(method: String, path: String, statusCode: Int, body: String)

    var description: String {
        switch self {
        case let .emailNotMangled(requested):
            "The seeder's mangleMap has no entry for \(requested)."
        case let .requestFailed(method, path, domain, code):
            "Seeder \(method) \(path) failed: \(domain) \(code)."
        case let .timedOut(method, path):
            "Seeder \(method) \(path) didn't answer within \(Int(E2ETimeouts.seederRequest)) seconds."
        case let .unexpectedStatus(method, path, statusCode, body):
            "Seeder \(method) \(path) returned \(statusCode): \(body)"
        }
    }

    /// The message shown where an error is reported by its localized description.
    var errorDescription: String? { description }
}

// MARK: - SeederClient

/// A client for the seeder API that creates one test's server data and deletes it afterwards.
///
final class SeederClient {
    // MARK: Types

    /// The arguments of `SingleUserScene`. The server defaults cover the rest.
    private struct SingleUserArguments: Encodable {
        let email: String
        let password: String
        let emailVerified: Bool
        let premium: Bool
        let selfHosted: Bool
        let kdfIterations: Int
    }

    /// The result of `SingleUserScene`.
    private struct SingleUserResult: Decodable {
        enum CodingKeys: String, CodingKey { // swiftlint:disable:this nesting
            case base64EncodedUserKey = "decryptedKeyB64"
            case userId
        }

        let userId: String
        let base64EncodedUserKey: String
    }

    /// The arguments of `UserLoginCipherScene`. The server defaults cover the rest.
    private struct UserLoginCipherArguments: Encodable {
        enum CodingKeys: String, CodingKey { // swiftlint:disable:this nesting
            case base64EncodedUserKey = "userKeyB64"
            case name
            case password
            case uri
            case userId
            case username
        }

        let userId: String
        let base64EncodedUserKey: String
        let name: String
        let username: String
        let password: String
        let uri: String
    }

    /// The arguments of `UserDeviceScene`.
    private struct UserDeviceArguments: Encodable {
        let userId: String
        let type: Int
        let name: String
        let identifier: String
    }

    /// A scene result the client doesn't read.
    private struct IgnoredResult: Decodable {
        init(from decoder: Decoder) throws {}
    }

    // MARK: Type Properties

    /// The server's `DeviceType` value for a Chrome browser.
    private static let chromeBrowserDeviceType = 9

    /// The app's minimum PBKDF2 iterations. An account seeded below it makes the app upgrade the
    /// account's KDF on every login.
    private static let kdfIterations = 600_000

    /// The email requested for every seeded user. The seeder replaces it with a unique one.
    private static let requestedEmail = "bitwarden-e2e@example.com"

    // MARK: Properties

    /// The suite's configuration.
    private let configuration: E2EConfiguration

    /// The play ID the seeder tracks this client's data under.
    let playID: String

    /// The session used to perform the requests.
    private let session: URLSession

    // MARK: Initialization

    /// Creates a client for one test.
    ///
    /// - Parameters:
    ///   - configuration: The suite's configuration.
    ///   - playID: The play ID the seeder tracks this client's data under.
    ///
    init(configuration: E2EConfiguration, playID: String = UUID().uuidString) {
        self.configuration = configuration
        self.playID = playID

        let sessionConfiguration = URLSessionConfiguration.ephemeral
        sessionConfiguration.timeoutIntervalForRequest = E2ETimeouts.seederRequest
        session = URLSession(configuration: sessionConfiguration)
    }

    // MARK: Methods

    /// Registers a browser as a known device of an account.
    ///
    /// - Parameter account: The account that owns the device.
    /// - Returns: The registered device.
    ///
    func addDevice(for account: SeededAccount) throws -> SeededDevice {
        let device = SeededDevice(identifier: UUID().uuidString.lowercased(), type: Self.chromeBrowserDeviceType)
        let _: IgnoredResult = try runScene(
            "UserDeviceScene",
            arguments: UserDeviceArguments(
                userId: account.userId,
                type: device.type,
                name: "chrome",
                identifier: device.identifier,
            ),
        ).result
        return device
    }

    /// Adds a login item to an account's vault.
    ///
    /// - Parameters:
    ///   - item: The login item to add.
    ///   - account: The account that owns the item.
    ///
    func addLoginItem(_ item: SeededLoginItem, for account: SeededAccount) throws {
        let _: IgnoredResult = try runScene(
            "UserLoginCipherScene",
            arguments: UserLoginCipherArguments(
                userId: account.userId,
                base64EncodedUserKey: account.base64EncodedUserKey,
                name: item.name,
                username: item.username,
                password: item.password,
                uri: item.uri,
            ),
        ).result
    }

    /// Creates a free account with a verified email.
    ///
    /// - Returns: The account, with the email and master password to log in with.
    ///
    func createFreeUser() throws -> SeededAccount {
        let password = "E2e-\(UUID().uuidString)"
        let response: SeedResponse<SingleUserResult> = try runScene(
            "SingleUserScene",
            arguments: SingleUserArguments(
                email: Self.requestedEmail,
                password: password,
                emailVerified: true,
                premium: false,
                selfHosted: configuration.isSelfHosted,
                kdfIterations: Self.kdfIterations,
            ),
        )
        guard let email = response.mangleMap?[Self.requestedEmail] ?? nil else {
            throw SeederError.emailNotMangled(requested: Self.requestedEmail)
        }
        return SeededAccount(
            email: email,
            password: password,
            base64EncodedUserKey: response.result.base64EncodedUserKey,
            userId: response.result.userId,
        )
    }

    /// Removes everything created under this client's play ID.
    ///
    func deletePlayID() throws {
        _ = try send(method: "DELETE", path: "seed/\(playID)", body: nil)
    }

    // MARK: Private

    /// Runs a seeder scene, which creates server data from a template.
    ///
    /// - Parameters:
    ///   - template: The name of the scene to run.
    ///   - arguments: The scene's arguments.
    /// - Returns: The seeder's response.
    ///
    private func runScene<Arguments: Encodable, Result: Decodable>(
        _ template: String,
        arguments: Arguments,
    ) throws -> SeedResponse<Result> {
        let body = try JSONEncoder().encode(SeedRequest(template: template, arguments: arguments))
        let data = try send(method: "POST", path: "seed", body: body)
        return try JSONDecoder().decode(SeedResponse<Result>.self, from: data)
    }

    /// Performs a request against the seeder and returns the body of a 2xx response.
    ///
    private func send(method: String, path: String, body: Data?) throws -> Data {
        var request = URLRequest(url: configuration.seederURL.appendingPathComponent(path))
        request.httpMethod = method
        request.httpBody = body
        let credentials = Data("\(configuration.seederUsername):\(configuration.seederPassword)".utf8)
        request.setValue("Basic \(credentials.base64EncodedString())", forHTTPHeaderField: "Authorization")
        request.setValue(playID, forHTTPHeaderField: "x-play-id")
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")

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
            throw SeederError.timedOut(method: method, path: path)
        }

        let data: Data
        let response: URLResponse
        switch outcome {
        case let .success(success):
            (data, response) = success
        case let .failure(error as NSError):
            throw SeederError.requestFailed(method: method, path: path, domain: error.domain, code: error.code)
        }
        let statusCode = (response as? HTTPURLResponse)?.statusCode ?? -1
        guard (200 ..< 300).contains(statusCode) else {
            throw SeederError.unexpectedStatus(
                method: method,
                path: path,
                statusCode: statusCode,
                body: String(bytes: data, encoding: .utf8) ?? "",
            )
        }
        return data
    }
}
