import BitwardenKit
import BitwardenSdk
import CryptoKit
import Foundation

// MARK: - PasskeyService

/// A service that performs passkey registration and authentication directly through
/// `BitwardenSdk`'s Fido2 client.
///
public protocol PasskeyService: AnyObject { // sourcery: AutoMockable
    /// Asserts a passkey for `rpId` against previously registered credentials.
    ///
    /// - Parameters:
    ///   - credentialId: A specific credential to assert, e.g. one the user selected from
    ///     `registeredCredentials()`. When provided, only this credential is considered,
    ///     regardless of how many others are registered for `rpId`. When `nil`, the first
    ///     unambiguous match for `rpId` is used.
    ///   - rpId: The relying party identifier to assert a credential for.
    /// - Returns: The SDK's assertion result.
    ///
    func assertPasskey(credentialId: Data?, rpId: String) async throws -> GetAssertionResult

    /// Deletes a previously registered credential.
    ///
    /// - Parameter cipherId: The ID of the cipher — from `Fido2CredentialAutofillView.cipherId` —
    ///   backing the credential to delete.
    ///
    func deleteCredential(cipherId: String) async throws

    /// Lists the credentials registered so far, across app launches.
    ///
    /// - Returns: The registered credentials' autofill-ready metadata.
    ///
    func registeredCredentials() async throws -> [Fido2CredentialAutofillView]

    /// Registers a new passkey for `rpId`.
    ///
    /// - Parameters:
    ///   - rpId: The relying party identifier the credential is scoped to.
    ///   - userName: The username associated with the credential.
    ///   - displayName: The display name associated with the credential.
    /// - Returns: The SDK's registration result.
    ///
    func registerPasskey(rpId: String, userName: String, displayName: String) async throws -> MakeCredentialResult
}

// MARK: - DefaultPasskeyService

/// The default `PasskeyService` implementation. Drives the SDK client's Fido2 authenticator
/// directly for registration, assertion, and listing registered credentials, using a credential
/// store backed by `CipherStorageService` so registered passkeys survive app launches.
///
actor DefaultPasskeyService: PasskeyService {
    // MARK: Private Properties

    /// The service used to persist ciphers across app relaunches.
    private let cipherStorageService: CipherStorageService

    /// The service that provides the crypto-initialized SDK client.
    private let clientService: ClientService

    /// The in-flight or completed credential store setup, cached so concurrent callers share a
    /// single store instead of each loading their own copy of the persisted ciphers.
    private var credentialStoreTask: Task<DefaultFido2CredentialStore, Error>?

    /// The user interface driving `checkUser`/credential-picking callbacks from the SDK.
    private let userInterface = DefaultFido2UserInterface()

    // MARK: Initialization

    /// Initializes a `DefaultPasskeyService`.
    ///
    /// - Parameters:
    ///   - cipherStorageService: The service used to persist ciphers across app relaunches.
    ///   - clientService: The service that provides the crypto-initialized SDK client.
    ///
    init(
        cipherStorageService: CipherStorageService,
        clientService: ClientService,
    ) {
        self.cipherStorageService = cipherStorageService
        self.clientService = clientService
    }

    // MARK: Static Methods

    /// Builds a synthetic WebAuthn `clientDataJSON` for `type`/`rpId` and returns its SHA-256
    /// hash, since these scenarios simulate the relying party's browser step in-process rather
    /// than delegating to a real one.
    private static func clientDataHash(type: String, rpId: String) throws -> Data {
        let challenge = SymmetricKey(size: .bits256).withUnsafeBytes { Data($0) }
        let clientData = [
            "type": type,
            "challenge": challenge.base64EncodedString(),
            "origin": "https://\(rpId)",
        ]
        let clientDataJSON = try JSONSerialization.data(withJSONObject: clientData, options: [.sortedKeys])
        return Data(SHA256.hash(data: clientDataJSON))
    }

    // MARK: Methods

    func assertPasskey(credentialId: Data?, rpId: String) async throws -> GetAssertionResult {
        let allowList = credentialId.map { [PublicKeyCredentialDescriptor(ty: "public-key", id: $0, transports: nil)] }
        let clientDataHash = try Self.clientDataHash(type: "webauthn.get", rpId: rpId)
        let request = GetAssertionRequest(
            rpId: rpId,
            clientDataHash: clientDataHash,
            allowList: allowList,
            options: Options(rk: false, uv: .preferred),
            extensions: nil,
        )
        return try await authenticator().getAssertion(request: request)
    }

    func deleteCredential(cipherId: String) async throws {
        let (_, credentialStore) = try await session()
        await credentialStore.deleteCredential(cipherId: cipherId)
    }

    func registeredCredentials() async throws -> [Fido2CredentialAutofillView] {
        try await authenticator().credentialsForAutofill()
    }

    func registerPasskey(rpId: String, userName: String, displayName: String) async throws -> MakeCredentialResult {
        let clientDataHash = try Self.clientDataHash(type: "webauthn.create", rpId: rpId)
        let request = MakeCredentialRequest(
            clientDataHash: clientDataHash,
            rp: PublicKeyCredentialRpEntity(id: rpId, name: rpId),
            user: PublicKeyCredentialUserEntity(
                id: Data(UUID().uuidString.utf8),
                displayName: displayName.isEmpty ? userName : displayName,
                name: userName,
            ),
            pubKeyCredParams: [PublicKeyCredentialParameters(ty: "public-key", alg: -7)],
            excludeList: nil,
            options: Options(rk: true, uv: .preferred),
            extensions: nil,
        )
        return try await authenticator().makeCredential(request: request)
    }

    // MARK: Private

    /// Returns the SDK's Fido2 authenticator, wired to this service's user interface and
    /// credential store.
    private func authenticator() async throws -> ClientFido2AuthenticatorProtocol {
        let credentialStore = try await credentialStore()
        return try await clientService.platform().fido2()
            .vaultAuthenticator(userInterface: userInterface, credentialStore: credentialStore)
    }

    /// Returns this session's credential store, building it on first use so registered
    /// credentials remain visible to later assertions.
    private func credentialStore() async throws -> DefaultFido2CredentialStore {
        if let credentialStoreTask {
            return try await credentialStoreTask.value
        }

        let task = Task { try await makeCredentialStore() }
        credentialStoreTask = task
        do {
            return try await task.value
        } catch {
            credentialStoreTask = nil
            throw error
        }
    }

    /// Builds the credential store. The client services are fetched first so that, if this
    /// bootstraps a new synthetic identity, any undecryptable ciphers are discarded before the
    /// store loads them.
    private func makeCredentialStore() async throws -> DefaultFido2CredentialStore {
        let platformClientService = try await clientService.platform()
        let vaultClientService = try await clientService.vault()
        return DefaultFido2CredentialStore(
            cipherStorageService: cipherStorageService,
            platformClientService: platformClientService,
            vaultClientService: vaultClientService,
        )
    }
}
