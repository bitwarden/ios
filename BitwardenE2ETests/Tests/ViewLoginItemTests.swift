import Testing

// MARK: - ViewLoginItemTests

extension E2ETests {
    /// End-to-end tests for viewing a login item.
    ///
    @MainActor
    @Suite
    struct ViewLoginItemTests {
        /// Testmo 22279: a seeded login item shows its username, password and URI.
        @Test
        func viewLoginItem_showsUsernamePasswordAndURI() throws {
            let session = try E2ESession.require()
            let account = try session.seeder.createFreeUser()
            let item = SeededLoginItem(
                name: "Cipher-22279",
                username: "Cipher-22279-User",
                password: "Cipher-22279-Password",
                uri: "www.test.com",
            )
            try session.seeder.addLoginItem(item, for: account)

            try RobotFlows.logIn(app: session.app, account: account)
            try VaultRobot(app: session.app).openItem(named: item.name)

            try ViewLoginItemRobot(app: session.app)
                .assertUsername(item.username)
                .assertPasswordIsHidden()
                .revealPassword()
                .assertPassword(item.password)
                .assertURIsContain(item.uri)
        }
    }
}
