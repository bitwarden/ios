/// A protocol for an API service used to make config requests.
///
public protocol ConfigAPIService {
    /// Performs an API request to get the configuration from the backend.
    ///
    /// - Parameter isPreAuth: If true, the request is made before the user is authenticated or
    ///     when adding a new account, and is sent without account credentials.
    /// - Returns: The configuration response from the backend.
    ///
    func getConfig(isPreAuth: Bool) async throws -> ConfigResponseModel
}

public extension ConfigAPIService {
    /// Performs an API request to get the configuration from the backend for the current account.
    ///
    /// - Returns: The configuration response from the backend.
    ///
    func getConfig() async throws -> ConfigResponseModel {
        try await getConfig(isPreAuth: false)
    }
}
