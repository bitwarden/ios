# Testing Guide

## Table of Contents

- [Testing Philosophy](#testing-philosophy)
- [Test File Naming and Location](#test-file-naming-and-location)
- [Decision Tree: What Tests to Write](#decision-tree-what-tests-to-write)
- [Testing Strategies](#testing-strategies)
- [Testing by Component Type](#testing-by-component-type)
  - [Testing Processors](#testing-processors)
  - [Testing Services](#testing-services)
  - [Testing Repositories](#testing-repositories)
  - [Testing Views](#testing-views)
  - [Testing Coordinators](#testing-coordinators)
- [Common Testing Patterns](#common-testing-patterns)
- [Mock Generation and Usage](#mock-generation-and-usage)
- [Running Tests](#running-tests)
  - [Test Plans](#test-plans)
  - [Running Tests from Command Line](#running-tests-from-command-line)
  - [Running Tests from Xcode](#running-tests-from-xcode)
  - [Simulator Configuration](#simulator-configuration)
  - [Recording New Snapshots](#recording-new-snapshots)
- [Test Maintenance](#test-maintenance)
  - [When to Update Tests](#when-to-update-tests)
  - [Test Smells to Avoid](#test-smells-to-avoid)
  - [Test Coverage Guidelines](#test-coverage-guidelines)
  - [Debugging Failing Tests](#debugging-failing-tests)
  - [Continuous Integration](#continuous-integration)
- [Quick Reference for AI Agents](#quick-reference-for-ai-agents)
  - [Decision Matrix: Test Type Selection](#decision-matrix-test-type-selection)
  - [Common Test Patterns Quick Reference](#common-test-patterns-quick-reference)
  - [Test Checklist for AI Agents](#test-checklist-for-ai-agents)
  - [Test Ordering Guidelines](#test-ordering-guidelines)

## Testing Philosophy

Every type containing logic **must** be tested. The test suite should:

1. Validate business logic and state management
2. Verify user interactions trigger correct behaviors
3. Catch visual regressions across display modes
4. Enable confident refactoring through comprehensive coverage

## Test File Naming and Location

### Naming Conventions

- **Unit tests**: `<TypeToTest>Tests.swift`
- **Snapshot tests**: `<TypeToTest>+SnapshotTests.swift`
- **View Inspector tests**: `<TypeToTest>+ViewInspectorTests.swift`

### File Location

Test files **must** be co-located with the implementation file in the same folder:

```
BitwardenShared/UI/Platform/Application/
├── AppProcessor.swift
├── AppProcessorTests.swift          # Unit tests
├── AppView.swift
├── AppView+SnapshotTests.swift      # Snapshot tests
└── AppView+ViewInspectorTests.swift # View inspector tests
```

This makes it easy to:
- Find tests for a specific type
- Open implementation and tests side-by-side
- Ensure tests evolve with the code

## Decision Tree: What Tests to Write

Use this decision tree to determine which tests to write for a new or modified component:

```
┌─────────────────────────────────────┐
│ What type of component is this?     │
└─────────────────────────────────────┘
                 │
    ┌────────────┼────────────┐
    │            │            │
┌───▼────┐  ┌────▼───┐  ┌─────▼──┐
│ Model  │  │ Logic  │  │  View  │
└───┬────┘  └───┬────┘  └────┬───┘

┌──────────────────────────────────────┐
│ Model (Domain/Request/Response)      │
│ ✓ Unit tests for:                    │
│   - Codable conformance              │
│   - Custom init logic                │
│   - Computed properties              │
│   - Validation methods               │
└──────────────────────────────────────┘

┌──────────────────────────────────────┐
│ Logic Component                      │
│ (Processor/Service/Repository/Store) │
│ ✓ Unit tests for:                    │
│   - All public methods               │
│   - State mutations                  │
│   - Error handling                   │
│   - Async operations                 │
│   - Edge cases                       │
└──────────────────────────────────────┘

┌──────────────────────────────────────┐
│ View (SwiftUI)                       │
│ ✓ ViewInspector tests for:           │
│   - Button taps send actions         │
│   - Toggle changes send actions      │
│   - TextField bindings work          │
│   - Navigation triggers              │
│ ✓ Snapshot tests for:                │
│   - Light mode                       │
│   - Dark mode                        │
│   - Large dynamic type               │
│   - Loading/error/empty states       │
└──────────────────────────────────────┘

┌──────────────────────────────────────┐
│ Coordinator                          │
│ ✓ Unit tests for:                    │
│   - Route navigation                 │
│   - Child coordinator creation       │
│   - Event handling                   │
│   - Context passing                  │
└──────────────────────────────────────┘
```

## Testing Strategies

### 1. Unit Tests (XCTest / Swift Testing)

**Purpose**: Validate business logic, state management, and data transformations

**Tools**:
- [XCTest](https://developer.apple.com/documentation/xctest) (legacy, still widely used)
- [Swift Testing Framework](https://developer.apple.com/xcode/swift-testing/) (preferred for new tests)

**Framework Selection**:
- **New test files**: Use Swift Testing (`import Testing`, `@Test`, `#expect`)
- **Existing XCTest files**: Keep as XCTest — do not mix frameworks in the same file
- **Fallback to XCTest**: When the test requires `BitwardenTestCase` subclassing, ViewInspector, SnapshotTesting, or other XCTest-only features

**Use for**:
- Processors (state mutations, action handling, effects)
- Services (business logic, data transformations)
- Repositories (data synthesis, error handling)
- Data Stores (persistence operations)
- Models (codable, computed properties, validation)
- Coordinators (navigation logic)

### 2. ViewInspector Tests

**Purpose**: Verify user interactions send correct actions/effects through the Store

**Tool**: [ViewInspector](https://github.com/nalexn/ViewInspector)

**Use for**:
- Button taps trigger actions
- Toggle changes send state updates
- TextField bindings work correctly
- Sheet/alert presentations
- Navigation link triggers

### 3. Snapshot Tests

**Purpose**: Catch visual regressions across different display modes

**Tool**: [SnapshotTesting](https://github.com/pointfreeco/swift-snapshot-testing)

**Use for**:
- All user-facing views
- Different states (loading, error, empty, populated)
- Accessibility configurations

**Required Snapshots**:
- ✅ Light mode
- ✅ Dark mode
- ✅ Large dynamic type (accessibility)

**Important**: Snapshot tests **must** run on the specific simulator defined in:
- Device: [.test-simulator-device-name](../.test-simulator-device-name)
- iOS Version: [.test-simulator-ios-version](../.test-simulator-ios-version)

Otherwise, tests will fail due to rendering differences between iOS versions.

### 4. End-to-End UI Tests

**Purpose**: Verify complete user flows in the real app against a real test server

**Tool**: Swift Testing with [XCUIAutomation](https://developer.apple.com/documentation/xcuiautomation), in the `BitwardenE2ETests` target (Password Manager only)

**Use for**:
- Flows that cross the app, the SDK and the server (log in, sync, view or edit vault data)
- Behavior no unit test can prove because the collaborators are mocked

**Do not use for**: anything a unit or ViewInspector test can cover. These tests are slow and need a server.

**How a test is built**:
- Every suite is a struct declared in an `extension E2ETests` (`Support/E2ETests.swift`). The parent suite is serialized and carries the `.e2eSession` trait: before each test it launches the app with all stored state erased (`-BWResetAppState YES`) and pointed at the server under test (`-BWPreAuthEnvironmentBaseURL`), then checks the intro carousel is shown. After each test, passed or failed, it deletes the seeder play and then terminates the app. A test reads its app and seeder from `try E2ESession.require()`. A suite declared outside `E2ETests` gets no session and isn't serialized with the rest. Tests never launch the app themselves; SwiftLint rejects `.launch()` and `.activate()` outside `XCUIApplication+Launch.swift`.
- Server data comes from the seeder API through `SeederClient`. Each test gets its own play ID, deleted when the test ends, so tests share nothing. Swift Testing runs them in declaration order; the test plan's random ordering doesn't apply to it.
- Screens are driven through robots (`BitwardenE2ETests/Robots`): one robot per screen, holding that screen's actions and assertions. A robot waits for its screen when created and doesn't return other robots. Flows that span screens live in `RobotFlows`.
- Elements are found by accessibility identifier, declared as private properties of the robot. System UI and web pages have no identifiers of ours and are found by label.
- Timeouts come from `E2ETimeouts`. No sleeps, retries or optional steps.
- XCUITest's waits check once a second, the first time about a second after the call, even when their condition already holds. Assertions and screen anchors check the current state first and then every `E2ETimeouts.pollInterval` (`XCUIElement+Waits.swift`, `Robot.waitFor`). That polling loop is the suite's only pause; it is not a fixed sleep, because it ends as soon as the condition holds. Taps and typing keep XCUITest's own wait (`Robot.tap`, `Robot.type`, `Robot.waitToActOn`): a tap sent the moment a control appears, or right after typing, is sometimes dropped.
- Nothing a test prints may name the server under test: CI logs are public. Errors carry paths and status codes, never hosts, and the test plan sets `OS_ACTIVITY_MODE=disable` so the system's networking logs, which do name hosts, stay out of the output.
- A robot never taps, types or reads a value without a preceding wait and `try #require` (`Robot.tap`, `Robot.type` and `Robot.text(of:)` do both). Swift Testing doesn't stop a test at a failed tap: the test keeps running and the next UI call ends the test runner. Use `#require` for anything the next step depends on and `#expect` for value assertions on a screen that stays the same.
- XCTest isn't used: no `import XCTest` and no `XCTAssert`. An XCTest assertion inside a `@Test` can pass silently, so SwiftLint rejects both (`e2e_no_xctest`) and the test plan sets `SWIFT_TESTING_XCTEST_INTEROP_MODE=complete`.
- Test functions are synchronous (`func ...() throws`, not `async`): robots and `SeederClient` block.
- The app is terminated after every test because, with Swift Testing, an app left running makes a later `launch()` return while the app isn't running (FB25692723).
- The parent suite gives each test 4 minutes (`.timeLimit`), below the test plan's 300-second allowance. Robot waits check for cancellation, so a test past the limit stops at its next robot step and its seeder play is still deleted. A test blocked outside a robot is ended together with the test runner and leaves its play behind.
- Traits must not record issues outside a test. An issue recorded in a suite-level scope ends the test runner (Xcode 27.3), so per-suite preparation such as `.safariPrivateBrowsing` runs inside the first test's session.
- Name tests `<function>_<behavior>`, without a `test_` prefix, and put the Testmo case ID in the doc comment.

**Flows that leave the app** (AutoFill, passkeys):
- Other apps are reached through `SystemApps` (Settings, Safari, SpringBoard). The AutoFill extension has no application of its own in XCUITest: its screens are in the element tree of the app that hosts them. That is the requesting app (Safari) for password AutoFill and SpringBoard for passkeys, which is also where the system passkey sheets are. `ExtensionUnlockRobot` and `ExtensionItemListRobot` take the hosting app.
- A test makes Bitwarden the only AutoFill provider itself, with `IOSAutoFillSettingsRobot.useBitwardenAsOnlyProvider()`: Apple Passwords off, Bitwarden on. A freshly booted simulator needs no preparation. With a single provider the keyboard's Passwords key opens Bitwarden directly; with two, iOS first asks which one to use. **Log in first**: turning Bitwarden on starts the extension, and a Debug build of it crashes when there is no account.
- AutoFill starts from the software keyboard, which carries the Passwords key. A test fails when the keyboard doesn't appear; it never works around a missing one.
- Web pages are opened in a freshly started Safari that is in Private Browsing. A suite that uses Safari carries the `.safariPrivateBrowsing` trait; the session then calls `SafariRobot.switchToPrivateBrowsing()` once, before the suite's first test launches the app; Safari stays in Private Browsing across restarts, so every page a test opens afterwards gets a new private tab. A private tab starts without the data sites stored earlier, such as the username webauthn.io remembers. Tabs aren't closed and pile up on a simulator that is reused. Each page has a `SafariRobot` subclass. Password forms use webtests.dev, the public host of [test-the-web](https://github.com/bitwarden/test-the-web). It has no passkey page, so passkeys use webauthn.io, the suite's only third-party site; each run leaves one registered username there.
- `-BWResetAppState` erases the app's state, not the device's. Three things outlive a test: the AutoFill provider settings, Safari's own data, and the passkey sheet's behavior (see `PasskeySheetRobot`). Tests must not depend on any of them: they set the providers every time and restart Safari. Bitwarden's setting lasts until the simulator restarts; **Apple Passwords stays off on that simulator** until it's turned back on in Settings > General > AutoFill & Passwords.
- iOS 27 simulators drop typing until the keyboard is up, and a tap where a minimized keyboard used to be reopens the keyboard instead of reaching the page. `SafariRobot` waits for the keyboard before typing and closes it with its Done button before a page button is tapped.

**Debug builds only**: both launch arguments are compiled out of Release builds. The reset doesn't clear the iOS notification permission (the login flow handles its prompts) or the app group data shared with Authenticator; keychain items shared with Authenticator are erased, as on a fresh install.

## Testing by Component Type

### Testing Processors

Processors manage state and handle actions/effects. Focus on:

#### What to Test
- ✅ Initial state is correct
- ✅ Actions update state correctly
- ✅ Effects perform async work and update state
- ✅ Navigation requests are sent to coordinator
- ✅ Error handling updates state appropriately

#### Example Test Structure

```swift
@testable import BitwardenShared
import XCTest

class ExampleProcessorTests: BitwardenTestCase {
    var subject: ExampleProcessor!
    var coordinator: MockCoordinator<ExampleRoute, Void>!
    var exampleRepository: MockExampleRepository!

    override func setUp() {
        super.setUp()
        coordinator = MockCoordinator()
        exampleRepository = MockExampleRepository()

        subject = ExampleProcessor(
            coordinator: coordinator.asAnyCoordinator(),
            services: ServiceContainer.withMocks(
                exampleRepository: exampleRepository
            ),
            state: ExampleState()
        )
    }

    override func tearDown() {
        super.tearDown()
        subject = nil
        coordinator = nil
        exampleRepository = nil
    }

    // Test action handling
    func test_receive_toggleAction_updatesState() {
        subject.state.isToggleOn = false

        subject.receive(.toggleChanged(true))

        XCTAssertTrue(subject.state.isToggleOn)
    }

    // Test effect handling
    func test_perform_loadData_success_updatesState() async {
        exampleRepository.loadDataResult = .success("Test Data")

        await subject.perform(.loadData)

        XCTAssertEqual(subject.state.data, "Test Data")
        XCTAssertFalse(subject.state.isLoading)
    }

    // Test navigation
    func test_receive_nextAction_navigatesToNextScreen() {
        subject.receive(.next)

        XCTAssertEqual(coordinator.routes.last, .nextExample)
    }

    // Test error handling
    func test_perform_loadData_failure_showsError() async {
        exampleRepository.loadDataResult = .failure(BitwardenTestError.example)

        await subject.perform(.loadData)

        XCTAssertNotNil(subject.state.errorAlert)
    }
}
```

#### Swift Testing Example

```swift
import BitwardenKit
import BitwardenKitMocks
import Testing

@testable import BitwardenShared
@testable import BitwardenSharedMocks

// MARK: - ExampleProcessorTests

@MainActor
struct ExampleProcessorTests {
    // MARK: Properties

    let coordinator: MockCoordinator<ExampleRoute, Void>
    let exampleRepository: MockExampleRepository
    let subject: ExampleProcessor

    // MARK: Initialization

    init() {
        coordinator = MockCoordinator()
        exampleRepository = MockExampleRepository()

        subject = ExampleProcessor(
            coordinator: coordinator.asAnyCoordinator(),
            services: ServiceContainer.withMocks(
                exampleRepository: exampleRepository,
            ),
            state: ExampleState(),
        )
    }

    // MARK: Tests

    /// `receive(.toggleChanged)` updates state with the new value.
    @Test
    func receive_toggleAction_updatesState() {
        subject.state.isToggleOn = false

        subject.receive(.toggleChanged(true))

        #expect(subject.state.isToggleOn == true)
    }

    /// `perform(.loadData)` loads data and updates state on success.
    @Test
    func perform_loadData_success_updatesState() async {
        exampleRepository.loadDataResult = .success("Test Data")

        await subject.perform(.loadData)

        #expect(subject.state.data == "Test Data")
        #expect(subject.state.isLoading == false)
    }

    /// `perform(.loadData)` shows an error alert when loading fails.
    @Test
    func perform_loadData_failure_showsError() async {
        exampleRepository.loadDataResult = .failure(BitwardenTestError.example)

        await subject.perform(.loadData)

        #expect(subject.state.errorAlert != nil)
    }
}
```

**Key differences from XCTest**:
- `struct` with `init()` instead of `class` with `setUp()`/`tearDown()` — no teardown needed, value types are discarded after each test
- `@Test` attribute instead of `test_` prefix on function names
- `#expect()` instead of `XCTAssert*()` — supports inline expressions with clear failure messages
- `#require()` instead of `XCTUnwrap()` — for force-unwrapping with test failure
- `@MainActor` on the struct rather than individual methods when all tests need it
- No `BitwardenTestCase` subclass — Swift Testing uses structs, not class inheritance

### Testing Services

Services have discrete responsibilities. Focus on:

#### What to Test
- ✅ All public method signatures
- ✅ Data transformations
- ✅ Error propagation
- ✅ Interaction with dependencies (use mocks)
- ✅ Edge cases and boundary conditions

#### Example Pattern

```swift
class ExampleServiceTests: BitwardenTestCase {
    var subject: DefaultExampleService!
    var dataStore: MockDataStore!
    var apiService: MockAPIService!

    override func setUp() {
        super.setUp()
        dataStore = MockDataStore()
        apiService = MockAPIService()
        subject = DefaultExampleService(
            dataStore: dataStore,
            apiService: apiService
        )
    }

    func test_fetchData_returnsMergedData() async throws {
        // Arrange
        dataStore.fetchResult = [/* local data */]
        apiService.fetchResult = .success(/* remote data */)

        // Act
        let result = try await subject.fetchData()

        // Assert
        XCTAssertEqual(result.count, expectedCount)
        XCTAssertTrue(dataStore.fetchCalled)
        XCTAssertTrue(apiService.fetchCalled)
    }
}
```

### Testing Repositories

Repositories synthesize data from multiple sources. Focus on:

#### What to Test
- ✅ Data synthesis from multiple services
- ✅ Async operation coordination
- ✅ Error handling from various sources
- ✅ Publisher streams emit correct values
- ✅ State synchronization

#### Example Pattern

```swift
class ExampleRepositoryTests: BitwardenTestCase {
    var subject: DefaultExampleRepository!
    var exampleService: MockExampleService!
    var otherService: MockOtherService!

    func test_loadData_combinesMultipleSources() async throws {
        exampleService.dataResult = .success(data1)
        otherService.dataResult = .success(data2)

        let result = try await subject.loadData()

        // Verify data was combined correctly
        XCTAssertEqual(result.combinedField, expectedValue)
    }
}
```

### Testing Views

Views render state and send actions. Focus on:

#### ViewInspector Tests: User Interactions

```swift
@testable import BitwardenShared
import ViewInspector
import XCTest

class ExampleViewTests: BitwardenTestCase {
    var processor: MockProcessor<ExampleState, ExampleAction, ExampleEffect>!
    var subject: ExampleView!

    override func setUp() {
        super.setUp()
        processor = MockProcessor(state: ExampleState())
        subject = ExampleView(store: Store(processor: processor))
    }

    // Test button tap
    func test_nextButton_tapped_sendsAction() throws {
        let button = try subject.inspect().find(button: "Next")
        try button.tap()

        XCTAssertEqual(processor.actions.last, .next)
    }

    // Test toggle
    func test_toggle_changed_sendsAction() throws {
        let toggle = try subject.inspect().find(ViewType.Toggle.self)
        try toggle.tap()

        XCTAssertEqual(processor.actions.last, .toggleChanged(true))
    }
}
```

#### Snapshot Tests: Visual Verification

```swift
@testable import BitwardenShared
import SnapshotTesting
import XCTest

class ExampleView_SnapshotTests: BitwardenTestCase {
    var subject: ExampleView!

    override func setUp() {
        super.setUp()
        subject = ExampleView(
            store: Store(
                processor: StateProcessor(
                    state: ExampleState(/* configure state */)
                )
            )
        )
    }

    // Test all required modes
    func test_snapshot_lightMode() {
        assertSnapshot(of: subject, as: .defaultPortrait)
    }

    func test_snapshot_darkMode() {
        assertSnapshot(of: subject, as: .defaultPortraitDark)
    }

    func test_snapshot_largeDynamicType() {
        assertSnapshot(of: subject, as: .defaultPortraitAX5)
    }

    // Test different states
    func test_snapshot_loadingState() {
        subject.store.state.isLoading = true
        assertSnapshot(of: subject, as: .defaultPortrait)
    }

    func test_snapshot_errorState() {
        subject.store.state.errorMessage = "Something went wrong"
        assertSnapshot(of: subject, as: .defaultPortrait)
    }
}
```

### Testing Coordinators

Coordinators handle navigation. Focus on:

#### What to Test
- ✅ Route navigation creates correct views/coordinators
- ✅ Child coordinators are created with correct dependencies
- ✅ Event handling triggers correct routes
- ✅ Context is passed correctly

#### Example Pattern

```swift
class ExampleCoordinatorTests: BitwardenTestCase {
    var subject: ExampleCoordinator!
    var module: MockAppModule!
    var stackNavigator: MockStackNavigator!

    override func setUp() {
        super.setUp()
        module = MockAppModule()
        stackNavigator = MockStackNavigator()
        subject = ExampleCoordinator(
            module: module,
            services: ServiceContainer.withMocks(),
            stackNavigator: stackNavigator
        )
    }

    func test_navigate_example_showsView() {
        subject.navigate(to: .example)

        XCTAssertTrue(stackNavigator.pushed)
        XCTAssertTrue(stackNavigator.pushedView is ExampleView)
    }

    func test_navigate_nextExample_createsChildCoordinator() {
        subject.navigate(to: .nextExample)

        XCTAssertTrue(module.makeNextExampleCoordinatorCalled)
    }
}
```

#### Swift Testing Example

```swift
import BitwardenKit
import BitwardenKitMocks
import Testing

@testable import BitwardenShared
@testable import BitwardenSharedMocks

// MARK: - ExampleCoordinatorTests

@MainActor
struct ExampleCoordinatorTests {
    // MARK: Properties

    let module: MockAppModule
    let stackNavigator: MockStackNavigator
    let subject: ExampleCoordinator

    // MARK: Initialization

    init() {
        module = MockAppModule()
        stackNavigator = MockStackNavigator()
        subject = ExampleCoordinator(
            module: module,
            services: ServiceContainer.withMocks(),
            stackNavigator: stackNavigator,
        )
    }

    // MARK: Tests

    /// `navigate(to: .someScreen)` pushes the correct view.
    @Test
    func navigate_someScreen_pushesView() throws {
        subject.navigate(to: .someScreen)

        let action = try #require(stackNavigator.actions.last)
        #expect(action.type == .pushed)
        #expect(action.view is SomeView)
    }

    /// `navigate(to: .dismiss)` dismisses the current screen.
    @Test
    func navigate_dismiss_dismisses() {
        subject.navigate(to: .dismiss)

        #expect(stackNavigator.actions.last?.type == .dismissed)
    }
}
```

## Common Testing Patterns

### Pattern 1: Testing Async Operations

```swift
func test_asyncOperation_updatesState() async {
    // Setup mock result
    mockService.result = .success(expectedData)

    // Perform async effect
    await subject.perform(.loadData)

    // Assert state was updated
    XCTAssertEqual(subject.state.data, expectedData)
    XCTAssertFalse(subject.state.isLoading)
}
```

### Pattern 2: Testing Error Handling

```swift
func test_operation_failure_showsAlert() async {
    mockService.result = .failure(TestError.example)

    await subject.perform(.loadData)

    XCTAssertNotNil(subject.state.alert)
    XCTAssertEqual(subject.state.alert?.title, "Error")
}
```

### Pattern 3: Testing Publisher Streams

```swift
func test_publisher_emitsCorrectValues() async throws {
    var receivedValues: [String] = []

    let cancellable = subject.dataPublisher
        .sink { value in
            receivedValues.append(value)
        }

    // Trigger updates
    await subject.updateData("Value1")
    await subject.updateData("Value2")

    XCTAssertEqual(receivedValues, ["Value1", "Value2"])
    cancellable.cancel()
}
```

### Pattern 4: Testing State Equality

```swift
func test_state_equality() {
    let state1 = ExampleState(data: "test", isLoading: false)
    let state2 = ExampleState(data: "test", isLoading: false)
    let state3 = ExampleState(data: "other", isLoading: false)

    XCTAssertEqual(state1, state2)
    XCTAssertNotEqual(state1, state3)
}
```

## Mock Generation and Usage

### Generating Mocks with Sourcery

The codebase uses [Sourcery](https://github.com/krzysztofzablocki/Sourcery) to auto-generate mocks.

#### Mark a Protocol for Mocking

```swift
protocol ExampleService { // sourcery: AutoMockable
    func fetchData() async throws -> [String]
    var dataPublisher: AnyPublisher<[String], Never> { get }
}
```

#### Generated Mock Location

Mocks are generated in:
- `AuthenticatorBridgeKit/Sourcery/Generated/AutoMockable.generated.swift`
- `AuthenticatorShared/Sourcery/Generated/AutoMockable.generated.swift`
- `BitwardenKit/Sourcery/Generated/AutoMockable.generated.swift`
- `BitwardenShared/Sourcery/Generated/AutoMockable.generated.swift`

#### Using Generated Mocks

```swift
class ExampleTests: BitwardenTestCase {
    var mockService: MockExampleService!

    override func setUp() {
        super.setUp()
        mockService = MockExampleService()
    }

    func test_example() async throws {
        // Setup mock behavior
        mockService.fetchDataResult = .success(["data1", "data2"])

        // Use in system under test
        let result = try await mockService.fetchData()

        // Verify
        XCTAssertEqual(result.count, 2)
        XCTAssertTrue(mockService.fetchDataCalled)
    }
}
```

### ServiceContainer with Mocks

Use `ServiceContainer.withMocks()` to inject dependencies:

```swift
let services = ServiceContainer.withMocks(
    exampleRepository: mockExampleRepository,
    exampleService: mockExampleService
)

let processor = ExampleProcessor(
    coordinator: coordinator.asAnyCoordinator(),
    services: services,
    state: ExampleState()
)
```

## Running Tests

### Test Plans

Test plans are organized in the `TestPlans` folder. Each project has multiple test plans to allow running specific subsets of tests:

#### Test Plan Structure

- `{ProjectName}-Default.xctestplan`: All tests (unit, snapshot, view inspector)
- `{ProjectName}-Unit.xctestplan`: Unit tests only (any simulator)
- `{ProjectName}-Snapshot.xctestplan`: Snapshot tests only (specific simulator required)
- `{ProjectName}-ViewInspector.xctestplan`: View inspector tests only
- `Bitwarden-E2E.xctestplan`: End-to-end UI tests (`BitwardenE2ETests` scheme only; never part of the `Bitwarden` scheme)

#### Available Projects

- `Bitwarden`: Password Manager app
- `Authenticator`: Authenticator app
- `BitwardenKit`: Shared framework

### Running Tests from Command Line

#### Run All Tests

```bash
xcodebuild test \
  -project Bitwarden.xcodeproj \
  -scheme Bitwarden \
  -testPlan Bitwarden-Default \
  -destination 'platform=iOS Simulator,name=iPhone 15 Pro'
```

#### Run Unit Tests Only

```bash
xcodebuild test \
  -project Bitwarden.xcodeproj \
  -scheme Bitwarden \
  -testPlan Bitwarden-Unit \
  -destination 'platform=iOS Simulator,name=iPhone 15 Pro'
```

#### Run Snapshot Tests Only

**Important**: Must use the specific simulator from configuration files:

```bash
# Read the required simulator configuration
DEVICE=$(cat .test-simulator-device-name)
IOS_VERSION=$(cat .test-simulator-ios-version)

xcodebuild test \
  -project Bitwarden.xcodeproj \
  -scheme Bitwarden \
  -testPlan Bitwarden-Snapshot \
  -destination "platform=iOS Simulator,name=$DEVICE,OS=$IOS_VERSION"
```

#### Run a Specific Test

```bash
xcodebuild test \
  -project Bitwarden.xcodeproj \
  -scheme Bitwarden \
  -only-testing:BitwardenShared-Tests/ExampleProcessorTests/test_receive_action_updatesState
```

#### Run End-to-End UI Tests

The tests need a test server with the seeder API.

**This repository is public, so the server under test is never named in it.** Locally the values come from a gitignored `.e2e.env` file; in CI from workflow inputs or secrets. Don't put real hosts in code, docs, commit messages or PR descriptions.

| Variable | Meaning |
|----------|---------|
| `BW_TEST_SERVER_URL` | Base URL of the server under test |
| `BW_SEEDER_URL` | Base URL of that server's seeder API |
| `BW_SEEDER_SELF_HOSTED` | `true` or `false` |
| `BW_SEEDER_USERNAME` | Seeder basic-auth username |
| `BW_SEEDER_PASSWORD` | Seeder basic-auth password |

1. Copy `.e2e.env.example` to `.e2e.env` in the repository root and fill in the five values. The tests read it for any variable that isn't in their environment. A missing or invalid value fails the test with the variable's name.
2. Run `./Scripts/bootstrap.sh`, select the `BitwardenE2ETests` scheme and press Cmd+U. The suite needs Xcode 27.3 or later: earlier versions don't build Swift Testing in a UI test bundle. A single test is selected with `-only-testing:BitwardenE2ETests/E2ETests/<Suite>/<function>()`.

Production servers are rejected. The run also fails if `~/.bitwarden/debug-environment.json` exists, because the app reads it before the launch argument and would connect to a different server.

The first login on an install shows the app's notification alert and the system permission prompt. XCUITest's default interruption handler accepts both at the next interaction, so a fresh simulator needs no preparation.

The result bundle records the server URL in the app's launch arguments, so don't attach it to public issues or PRs.

The AutoFill and passkey tests add four local requirements:

- **The software keyboard.** In Simulator, turn off I/O > Keyboard > Connect Hardware Keyboard. With a hardware keyboard connected the software keyboard, and with it the Passwords key, never appears.
- **One Bitwarden app on the simulator.** A second install, for example one built with another bundle identifier, adds a second provider that is also named Bitwarden. The tests then open the wrong one and fail with "Invalid master password".
- **Network access to webtests.dev and webauthn.io** from the simulator.
- **A trusted root certificate if your network inspects TLS.** A new simulator doesn't trust the proxy's certificate and Safari shows "This Connection Is Not Private". Add it once per simulator: `xcrun simctl keychain <device> add-root-cert <certificate.pem>`.

A physical iPhone adds these:

- **Configuration.** A device can't read the Mac's file system, so a device build copies `.e2e.env` into the test bundle. Rebuild after editing the file. `TEST_RUNNER_BW_*` variables passed to `xcodebuild` still take precedence.
- **Signing.** Build with `-allowProvisioningUpdates`. The phone has to be registered in the team, in Developer Mode, unlocked and awake.
- **Safari.** In Safari's settings, turn off Require Face ID to Unlock Private Browsing.
- **Push notifications.** The login request tests need the server under test to deliver to sandbox APNs for the build's bundle identifier.

### Running Tests from Xcode

1. **Select Test Plan**: Product → Scheme → Edit Scheme → Test → Select Test Plan
2. **Run All Tests**: Cmd+U
3. **Run Specific Test**: Click the diamond icon next to the test method
4. **Run Test Class**: Click the diamond icon next to the class name

### Simulator Configuration

#### Unit Tests

Unit tests can run on **any simulator** thanks to the `SKIP_SIMULATOR_CHECK_FOR_TESTS` environment variable enabled in all Unit test plans.

#### Snapshot Tests

Snapshot tests **must** run on the specific simulator to avoid false failures:

- **Device**: Defined in [.test-simulator-device-name](../.test-simulator-device-name)
- **iOS Version**: Defined in [.test-simulator-ios-version](../.test-simulator-ios-version)

To verify you're using the correct simulator:

```bash
cat .test-simulator-device-name  # e.g., "iPhone 15 Pro"
cat .test-simulator-ios-version   # e.g., "17.0"
```

### Recording New Snapshots

When creating new snapshot tests or updating UI:

1. Run snapshot tests with recording enabled:
   ```bash
   # Set environment variable to record new snapshots
   RECORD_MODE=1 xcodebuild test -testPlan Bitwarden-Snapshot ...
   ```

2. Or in Xcode, edit the test scheme and add environment variable:
   - Key: `RECORD_MODE`
   - Value: `1`

3. Run the tests to record snapshots

4. Remove the environment variable and run tests again to verify

5. Commit the new snapshot images with your changes

## Test Maintenance

### When to Update Tests

#### After Changing Logic
- ✅ Update tests immediately after changing business logic
- ✅ Ensure all affected test cases pass
- ✅ Add new test cases for new branches/edge cases

#### After Changing UI
- ✅ Update ViewInspector tests if interactions changed
- ✅ Re-record snapshots if visual changes are intentional
- ✅ Verify snapshots in all modes (light, dark, accessibility)

#### After Refactoring
- ✅ Update test setup if dependencies changed
- ✅ Ensure tests still cover the same scenarios
- ✅ Remove obsolete tests for deleted code

### Test Smells to Avoid

#### ❌ Flaky Tests

**Symptoms**:
- Tests pass sometimes, fail other times
- Tests depend on timing or order
- Tests depend on external state

**Solutions**:
- Use async/await properly with proper waits
- Mock time-dependent operations
- Reset state in `setUp()` and `tearDown()`
- Avoid shared mutable state between tests

#### ❌ Testing Multiple Concerns

**Bad**: One test validates multiple unrelated things

```swift
// Bad: Testing too much in one test
func test_everything() async {
    await subject.perform(.loadData)
    XCTAssertFalse(subject.state.isLoading)
    XCTAssertNotNil(subject.state.data)

    subject.receive(.toggleChanged(true))
    XCTAssertTrue(subject.state.isToggleOn)

    subject.receive(.next)
    XCTAssertEqual(coordinator.routes.last, .next)
}
```

**Good**: Separate tests for separate concerns

```swift
// Good: One test, one concern
func test_perform_loadData_updatesState() async {
    await subject.perform(.loadData)
    XCTAssertEqual(subject.state.data, expectedData)
}

func test_receive_toggleChanged_updatesToggle() {
    subject.receive(.toggleChanged(true))
    XCTAssertTrue(subject.state.isToggleOn)
}

func test_receive_next_navigates() {
    subject.receive(.next)
    XCTAssertEqual(coordinator.routes.last, .next)
}
```

#### ❌ Not Using Mocks

**Bad**: Tests that depend on real services/network

```swift
// Bad: Using real repository
func test_loadData() async {
    let repository = DefaultExampleRepository(/* real dependencies */)
    // This makes real API calls!
}
```

**Good**: Tests that use mocks for isolation

```swift
// Good: Using mocked repository
func test_loadData() async {
    mockRepository.loadDataResult = .success(testData)
    await subject.perform(.loadData)
    XCTAssertEqual(subject.state.data, testData)
}
```

### Test Coverage Guidelines

#### Aim for High Coverage

- **Processors**: 100% coverage of actions, effects, state mutations
- **Services**: 90%+ coverage of public methods
- **Repositories**: 90%+ coverage of public methods
- **Coordinators**: 80%+ coverage of routes
- **Views**: All user interactions tested with ViewInspector
- **Models**: Test custom logic, computed properties, validation

#### What NOT to Test

- ❌ Third-party framework internals
- ❌ Apple SDK behaviors
- ❌ Simple getters/setters without logic
- ❌ Trivial computed properties that delegate to another property

### Debugging Failing Tests

#### Step 1: Isolate the Failure

```bash
# Run only the failing test
xcodebuild test -only-testing:Target/TestClass/testMethod
```

#### Step 2: Check Test Output

- Read the failure message carefully
- Check expected vs actual values
- Look for assertion failures

#### Step 3: Add Debugging

```swift
func test_example() async {
    print("State before: \(subject.state)")
    await subject.perform(.loadData)
    print("State after: \(subject.state)")
    print("Mock was called: \(mockService.fetchDataCalled)")

    XCTAssertEqual(subject.state.data, expectedData)
}
```

#### Step 4: Check Mock Setup

```swift
// Verify mock is configured correctly
func test_example() async {
    // Explicitly verify mock result is set
    XCTAssertNotNil(mockService.fetchDataResult)

    await subject.perform(.loadData)

    // Verify mock was called
    XCTAssertTrue(mockService.fetchDataCalled)
}
```

#### Step 5: Snapshot Test Failures

For snapshot test failures:

1. Check if you're using the correct simulator
2. Review the failure diff images in the test results
3. If visual changes are intentional, re-record the snapshot
4. If unintentional, fix the UI bug

### Continuous Integration

Tests run automatically on CI for:
- ✅ Pull requests to `main`
- ✅ Commits to `main`
- ✅ Release branches

CI runs all test plans:
- Unit tests (fast feedback)
- Snapshot tests (visual regression detection)
- View inspector tests (interaction validation)

Ensure all tests pass locally before pushing to prevent CI failures.

End-to-end UI tests don't run on pull requests. `test-e2e.yml` runs them on a weekday schedule against the server in the repository's secrets, and on manual dispatch against the server given in the inputs (or the secrets when the inputs are empty). It uploads the build result bundle only; the tests result bundle records the server URL and is never uploaded.

## Quick Reference for AI Agents

### Decision Matrix: Test Type Selection

| Component Type | Unit Tests | ViewInspector | Snapshots |
|---------------|------------|---------------|-----------|
| Processor     | ✅ Required | ❌ N/A        | ❌ N/A    |
| Service       | ✅ Required | ❌ N/A        | ❌ N/A    |
| Repository    | ✅ Required | ❌ N/A        | ❌ N/A    |
| Store         | ✅ Required | ❌ N/A        | ❌ N/A    |
| Coordinator   | ✅ Required | ❌ N/A        | ❌ N/A    |
| Model         | ✅ If logic | ❌ N/A        | ❌ N/A    |
| View          | ❌ N/A     | ✅ Required   | ✅ Required |

### Common Test Patterns Quick Reference

#### XCTest Patterns

```swift
// 1. Processor Test Template
func test_action_behavior() {
    subject.receive(.action)
    XCTAssertEqual(subject.state.property, expected)
}

// 2. Async Effect Test Template
func test_effect_behavior() async {
    mockService.result = .success(data)
    await subject.perform(.effect)
    XCTAssertEqual(subject.state.data, data)
}

// 3. Navigation Test Template
func test_action_navigates() {
    subject.receive(.action)
    XCTAssertEqual(coordinator.routes.last, .expectedRoute)
}

// 4. ViewInspector Test Template
func test_button_sendsAction() throws {
    let button = try subject.inspect().find(button: "Title")
    try button.tap()
    XCTAssertEqual(processor.actions.last, .expectedAction)
}

// 5. Snapshot Test Template
func test_snapshot_mode() {
    assertSnapshot(of: subject, as: .defaultPortrait)
}
```

#### Swift Testing Patterns

```swift
// 1. Processor Test Template
@Test func action_behavior() {
    subject.receive(.action)
    #expect(subject.state.property == expected)
}

// 2. Async Effect Test Template
@Test func effect_behavior() async {
    mockService.result = .success(data)
    await subject.perform(.effect)
    #expect(subject.state.data == data)
}

// 3. Navigation Test Template
@Test func action_navigates() {
    subject.receive(.action)
    #expect(coordinator.routes.last == .expectedRoute)
}

// 4. Force-Unwrap Template (replaces XCTUnwrap)
@Test func navigate_pushesView() throws {
    subject.navigate(to: .someScreen)
    let action = try #require(stackNavigator.actions.last)
    #expect(action.view is SomeView)
}
```

### Test Checklist for AI Agents

When writing tests for a component, ensure:

**General (both frameworks)**:
- [ ] Test file named correctly (`ComponentTests.swift`)
- [ ] Test file in same folder as implementation
- [ ] All public methods tested
- [ ] Error cases tested
- [ ] Edge cases tested
- [ ] Mocks used for dependencies
- [ ] Assertions are specific (not just "not nil")
- [ ] Tests ordered by function name (see ordering guidelines below)
- [ ] Async tests use `async`/`await`
- [ ] Views tested with ViewInspector AND Snapshots
- [ ] Snapshots include light/dark/accessibility modes

**XCTest-specific** (existing test files, ViewInspector, snapshot tests):
- [ ] Inherits from `BitwardenTestCase`
- [ ] `setUp()` creates fresh instances
- [ ] `tearDown()` cleans up (sets to `nil`)
- [ ] Test names use `test_action_outcome` pattern

**Swift Testing-specific** (new test files):
- [ ] `struct` with `init()` for setup (no teardown needed)
- [ ] `@Test` attribute on each test function
- [ ] `#expect()` for assertions, `#require()` for unwrapping
- [ ] `@MainActor` on the struct when all tests need main actor isolation
- [ ] Test names use `action_outcome` pattern (no `test_` prefix — `@Test` provides it)

### Test Ordering Guidelines

Tests should be organized to maximize readability and maintainability:

#### Ordering Principle

**Primary Sort**: Alphabetically by the function/method being tested (second part of test name)
**Secondary Sort**: Logically by behavior cluster (not strictly alphabetical)

#### Test Naming Pattern

```
test_<functionName>_<behaviorDescription>
```

- **Part 1**: Always `test_`
- **Part 2**: The function/method/action being tested (e.g., `receive`, `perform`, `loadData`)
- **Part 3**: The behavior being verified (e.g., `updatesState`, `showsError`, `navigates`)

#### Ordering Examples

**✅ Correct Ordering**:

```swift
class ExampleProcessorTests: BitwardenTestCase {
    // Tests for loadData() - grouped together, ordered logically
    func test_loadData_success_updatesState() async { }
    func test_loadData_failure_showsError() async { }
    func test_loadData_emptyResponse_setsEmptyState() async { }

    // Tests for receive(_:) with different actions - grouped by action
    func test_receive_cancelAction_dismissesView() { }
    func test_receive_nextAction_navigates() { }
    func test_receive_nextAction_whenInvalid_showsError() { }
    func test_receive_toggleAction_updatesState() { }
    func test_receive_toggleAction_whenDisabled_doesNothing() { }

    // Tests for saveData() - grouped together
    func test_saveData_success_showsConfirmation() async { }
    func test_saveData_failure_showsError() async { }

    // Tests for validateInput() - grouped together
    func test_validateInput_validEmail_returnsTrue() { }
    func test_validateInput_invalidEmail_returnsFalse() { }
}
```

**❌ Incorrect Ordering**:

```swift
class ExampleProcessorTests: BitwardenTestCase {
    // Bad: Tests scattered, not grouped by function
    func test_loadData_success_updatesState() async { }
    func test_receive_toggleAction_updatesState() { }
    func test_saveData_failure_showsError() async { }
    func test_loadData_failure_showsError() async { }

    // Bad: Strictly alphabetical by behavior ignores logical clustering
    func test_receive_cancelAction_dismissesView() { }
    func test_receive_nextAction_navigates() { }
    func test_receive_toggleAction_updatesState() { }
    func test_receive_toggleAction_whenDisabled_doesNothing() { }
    func test_receive_nextAction_whenInvalid_showsError() { } // Should be with other nextAction tests
}
```

#### Rationale

**Why group by function name?**
- Related tests stay together
- Easy to find all tests for a specific function
- Makes gaps in test coverage obvious

**Why not strict alphabetical on behavior?**
- Logical flow is more important (success → failure → edge cases)
- Related behaviors should cluster together
- "Happy path" tests typically come before error cases

#### Common Grouping Patterns

1. **Success → Failure → Edge Cases**
   ```swift
   func test_fetchData_success_returnsData() async { }
   func test_fetchData_failure_throwsError() async { }
   func test_fetchData_emptyResponse_returnsEmptyArray() async { }
   func test_fetchData_timeout_throwsTimeoutError() async { }
   ```

2. **By Action Type (for receive/perform tests)**
   ```swift
   // Group all tests for the same action together
   func test_receive_submitAction_validInput_savesData() { }
   func test_receive_submitAction_invalidInput_showsError() { }
   func test_receive_submitAction_emptyInput_showsValidationError() { }
   ```

3. **By State Condition**
   ```swift
   func test_appear_authenticated_loadsData() async { }
   func test_appear_unauthenticated_showsLogin() async { }
   func test_appear_offline_showsOfflineMessage() async { }
   ```

#### Special Cases

**Lifecycle Methods**: Group together at the top
```swift
class ExampleTests: BitwardenTestCase {
    // Initialization tests first
    func test_init_setsInitialState() { }
    func test_init_withParameters_configuresCorrectly() { }

    // Then alphabetically by function
    func test_loadData_success() async { }
    // ...
}
```

**Computed Properties**: Group by property name
```swift
func test_isValid_whenAllFieldsPopulated_returnsTrue() { }
func test_isValid_whenMissingFields_returnsFalse() { }
```

#### Quick Reference for AI Agents

When adding a new test:
1. Find the group of tests for the same function/method
2. Add the new test within that group
3. Order within the group by logical flow (not strict alphabetical)
4. If testing a new function, insert the group alphabetically by function name
