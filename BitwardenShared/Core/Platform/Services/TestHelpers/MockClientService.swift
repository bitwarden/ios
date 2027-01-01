import BitwardenKit
import BitwardenKitMocks
import BitwardenSdk
import BitwardenSdkMocks

@testable import BitwardenShared

class MockClientService: ClientService {
    var mockAuth: MockAuthClientService
    var mockAuthIsPreAuth = false
    var mockAuthUserId: String?
    var mockCrypto: MockCryptoClientProtocol
    var mockCryptoSyncHandler: MockCryptoSyncHandlerClientProtocol
    var mockCryptoSyncHandlerUserId: String?
    var mockExporters: MockExporterClientProtocol
    var mockGenerators: MockGeneratorClientsProtocol
    var mockGeneratorsIsPreAuth = false
    var mockGeneratorsUserId: String?
    var mockPlatform: MockPlatformClientService
    var mockPlatformIsPreAuth = false
    var mockPolicies: MockPoliciesClientProtocol
    var mockSends: MockSendClientProtocol
    var mockUserCryptoManagement: MockUserCryptoManagementClientService
    var mockUserCryptoManagementUserId: String?
    var mockVault: MockVaultClientService
    var mockVaultUserId: String?
    var platformCallCount = 0
    var platformError: Error?
    var policiesError: Error?
    var userClientArray = [String: BitwardenSdkClient]()
    var userCryptoManagementError: Error?

    init(
        auth: MockAuthClientService = MockAuthClientService(),
        crypto: MockCryptoClientProtocol = MockCryptoClientProtocol(),
        cryptoSyncHandler: MockCryptoSyncHandlerClientProtocol = MockCryptoSyncHandlerClientProtocol(),
        exporters: MockExporterClientProtocol = MockExporterClientProtocol(),
        generators: MockGeneratorClientsProtocol = MockGeneratorClientsProtocol(),
        platform: MockPlatformClientService = MockPlatformClientService.withMocks(),
        policies: MockPoliciesClientProtocol = MockPoliciesClientProtocol(),
        sends: MockSendClientProtocol = {
            let mock = MockSendClientProtocol()
            mock.decryptClosure = { SendView(send: $0) }
            mock.encryptClosure = { Send(sendView: $0) }
            mock.encryptBufferClosure = { _, buffer in buffer }
            return mock
        }(),
        userCryptoManagement: MockUserCryptoManagementClientService = .withMocks(),
        vault: MockVaultClientService = MockVaultClientService(),
    ) {
        mockAuth = auth
        mockCrypto = crypto
        mockCryptoSyncHandler = cryptoSyncHandler
        mockExporters = exporters
        mockGenerators = generators
        mockPlatform = platform
        mockPolicies = policies
        mockSends = sends
        mockUserCryptoManagement = userCryptoManagement
        mockVault = vault
    }

    func auth(for userId: String?, isPreAuth: Bool) -> AuthClientService {
        mockAuthIsPreAuth = isPreAuth
        mockAuthUserId = userId
        return mockAuth
    }

    func crypto(for userId: String?) -> CryptoClientProtocol {
        mockCrypto
    }

    func cryptoSyncHandler(for userId: String?) -> CryptoSyncHandlerClientProtocol {
        mockCryptoSyncHandlerUserId = userId
        return mockCryptoSyncHandler
    }

    func exporters(for userId: String?) -> ExporterClientProtocol {
        mockExporters
    }

    func generators(for userId: String?, isPreAuth: Bool) -> GeneratorClientsProtocol {
        mockGeneratorsIsPreAuth = isPreAuth
        mockGeneratorsUserId = userId
        return mockGenerators
    }

    func platform(for userId: String?, isPreAuth: Bool) throws -> PlatformClientService {
        platformCallCount += 1
        if let platformError {
            throw platformError
        }
        mockPlatformIsPreAuth = isPreAuth
        return mockPlatform
    }

    func policies(for userId: String?) throws -> PoliciesClientProtocol {
        if let policiesError { throw policiesError }
        return mockPolicies
    }

    func removeClient(for userId: String?) async throws {
        guard let userId else { return }
        userClientArray.removeValue(forKey: userId)
    }

    func sends(for userId: String?) -> SendClientProtocol {
        mockSends
    }

    func userCryptoManagement(for userId: String?) throws -> UserCryptoManagementClientService {
        mockUserCryptoManagementUserId = userId
        if let userCryptoManagementError { throw userCryptoManagementError }
        return mockUserCryptoManagement
    }

    func vault(for userId: String?) -> VaultClientService {
        mockVaultUserId = userId
        return mockVault
    }
}
