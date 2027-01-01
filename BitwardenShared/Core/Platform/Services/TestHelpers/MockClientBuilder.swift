import BitwardenKit
import BitwardenKitMocks
import BitwardenSdk
import BitwardenSdkMocks

@testable import BitwardenShared

final class MockClientBuilder: ClientBuilder {
    var clients = [MockClient]()
    var setupClientOnCreation: ((MockClient) -> Void)?

    func buildClient() async -> BitwardenSdkClient {
        let client = MockClient()
        if let setupClientOnCreation {
            setupClientOnCreation(client)
        }
        clients.append(client)
        return client
    }
}

class MockClient: BitwardenSdkClient {
    var authClient = MockAuthClientService()
    var cryptoClient = MockCryptoClientProtocol()
    var cryptoSyncHandlerClient = MockCryptoSyncHandlerClientProtocol()
    var exporterClient = MockExporterClientProtocol()
    var generatorClient = MockGeneratorClientsProtocol()
    var kmStateBridgeClient = MockStateBridgeClientProtocol()
    var platformClient = MockPlatformClientService.withMocks()
    var policiesClient = MockPoliciesClientProtocol()
    var sendClient = MockSendClientProtocol()
    var userCryptoManagementClient = MockUserCryptoManagementClientService.withMocks()
    var vaultClient = MockVaultClientService()

    func auth() -> any AuthClientService {
        authClient
    }

    func crypto() -> CryptoClientProtocol {
        cryptoClient
    }

    func cryptoSyncHandler() -> any CryptoSyncHandlerClientProtocol {
        cryptoSyncHandlerClient
    }

    func echo(msg: String) -> String {
        ""
    }

    func exporters() -> any ExporterClientProtocol {
        exporterClient
    }

    func generators() -> any GeneratorClientsProtocol {
        generatorClient
    }

    func kmStateBridge() -> any StateBridgeClientProtocol {
        kmStateBridgeClient
    }

    func platform() -> any PlatformClientService {
        platformClient
    }

    func policies() -> any PoliciesClientProtocol {
        policiesClient
    }

    func sends() -> any SendClientProtocol {
        sendClient
    }

    func userCryptoManagement() -> any UserCryptoManagementClientService {
        userCryptoManagementClient
    }

    func vault() -> any VaultClientService {
        vaultClient
    }
}
