// swiftlint:disable:this file_name

import BitwardenKit
import Networking

extension APIService: ConfigAPIService {
    func getConfig(isPreAuth: Bool) async throws -> ConfigResponseModel {
        try await apiUnauthenticatedService.send(ConfigRequest())
    }
}
