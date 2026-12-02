import BitwardenKit
import Foundation
import Networking
import TestHelpers

public class MockConfigAPIService: ConfigAPIService {
    public var clientResult: Result<HTTPResponse, Error> = .httpSuccess(testData: .validServerConfig)
    public var clientRequestCount: Int = 0
    public var getConfigReceivedIsPreAuth: Bool?

    public init() {}

    public func getConfig(isPreAuth: Bool) async throws -> ConfigResponseModel {
        clientRequestCount += 1
        getConfigReceivedIsPreAuth = isPreAuth
        return try ConfigResponseModel(response: clientResult.get())
    }
}
