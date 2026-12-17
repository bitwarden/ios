import Testing

// MARK: - LoginTests

extension E2ETests {
    /// End-to-end tests for logging in.
    ///
    @MainActor
    @Suite
    struct LoginTests {
        /// Testmo 22270: logging in with a master password reaches the vault.
        @Test
        func logIn_showsVault() throws {
            let session = try E2ESession.require()
            let account = try session.seeder.createFreeUser()

            try RobotFlows.logIn(app: session.app, account: account)
        }
    }
}
