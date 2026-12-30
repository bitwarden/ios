import BitwardenKitMocks
import XCTest

@testable import BitwardenShared
@testable import BitwardenSharedMocks

// MARK: - VaultListPreparedDataBuilderFactoryTests

class VaultListPreparedDataBuilderFactoryTests: BitwardenTestCase {
    // MARK: Properties

    var cipherService: MockCipherService!
    var clientService: MockClientService!
    var errorReporter: MockErrorReporter!
    var stateService: MockStateService!
    var timeProvider: MockTimeProvider!
    var totpService: MockTOTPService!
    var subject: VaultListPreparedDataBuilderFactory!

    // MARK: Setup & Teardown

    override func setUp() {
        super.setUp()

        cipherService = MockCipherService()
        clientService = MockClientService()
        errorReporter = MockErrorReporter()
        stateService = MockStateService()
        timeProvider = MockTimeProvider(.currentTime)
        totpService = MockTOTPService.withDefaults()
        subject = DefaultVaultListPreparedDataBuilderFactory(
            cipherService: cipherService,
            clientService: clientService,
            errorReporter: errorReporter,
            stateService: stateService,
            timeProvider: timeProvider,
            totpService: totpService,
        )
    }

    override func tearDown() {
        super.tearDown()

        cipherService = nil
        clientService = nil
        errorReporter = nil
        stateService = nil
        timeProvider = nil
        totpService = nil
        subject = nil
    }

    // MARK: Tests

    /// `make()` returns a new `DefaultVaultListPreparedDataBuilder`.
    func test_make() {
        let result = subject.make()
        XCTAssertTrue(result is DefaultVaultListPreparedDataBuilder)
    }
}
