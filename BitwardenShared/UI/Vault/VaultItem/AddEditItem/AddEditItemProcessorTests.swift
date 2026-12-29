import BitwardenKit
import BitwardenKitMocks
import BitwardenResources
import BitwardenSdk
import Networking
import TestHelpers
import XCTest

@testable import BitwardenShared
@testable import BitwardenSharedMocks

// MARK: - AddItemProcessorTests

// swiftlint:disable file_length
// swiftlint:disable:next type_body_length
class AddEditItemProcessorTests: BitwardenTestCase {
    // MARK: Properties

    var authRepository: MockAuthRepository!
    var appExtensionDelegate: MockAppExtensionDelegate!
    var billingRepository: MockBillingRepository!
    var billingService: MockBillingService!
    var cameraService: MockCameraService!
    var cardTextParser: MockCardTextParser!
    var client: MockHTTPClient!
    var configService: MockConfigService!
    var coordinator: MockCoordinator<VaultItemRoute, VaultItemEvent>!
    var defaultItemOwnershipStateService: MockDefaultItemOwnershipStateService!
    var delegate: MockCipherItemOperationDelegate!
    var errorReporter: MockErrorReporter!
    var eventService: MockEventService!
    var rehydrationHelper: MockRehydrationHelper!
    var reviewPromptService: MockReviewPromptService!
    var pasteboardService: MockPasteboardService!
    var policyService: MockPolicyService!
    var premiumUpgradeHelper: MockPremiumUpgradeHelper!
    var settingsRepository: MockSettingsRepository!
    var stateService: MockStateService!
    var totpService: MockTOTPService!
    var subject: AddEditItemProcessor!
    var vaultItemActionHelper: MockVaultItemActionHelper!
    var vaultRepository: MockVaultRepository!

    let step1Spotlight = CGRect(x: 5, y: 5, width: 25, height: 25)

    // MARK: Setup & Teardown

    override func setUp() { // swiftlint:disable:this function_body_length
        super.setUp()

        authRepository = MockAuthRepository()
        appExtensionDelegate = MockAppExtensionDelegate()
        billingRepository = MockBillingRepository()
        billingService = MockBillingService()
        billingService.premiumTrialStateReturnValue = .noTrial
        cameraService = MockCameraService()
        cardTextParser = MockCardTextParser()
        client = MockHTTPClient()
        configService = MockConfigService()
        coordinator = MockCoordinator<VaultItemRoute, VaultItemEvent>()
        defaultItemOwnershipStateService = MockDefaultItemOwnershipStateService()
        delegate = MockCipherItemOperationDelegate()
        errorReporter = MockErrorReporter()
        eventService = MockEventService()
        pasteboardService = MockPasteboardService()
        policyService = MockPolicyService()
        rehydrationHelper = MockRehydrationHelper()
        reviewPromptService = MockReviewPromptService()
        settingsRepository = MockSettingsRepository()
        stateService = MockStateService()
        totpService = MockTOTPService.withDefaults()
        premiumUpgradeHelper = MockPremiumUpgradeHelper()
        vaultItemActionHelper = MockVaultItemActionHelper()
        vaultRepository = MockVaultRepository()
        subject = AddEditItemProcessor(
            appExtensionDelegate: appExtensionDelegate,
            coordinator: coordinator.asAnyCoordinator(),
            delegate: delegate,
            services: ServiceContainer.withMocks(
                authRepository: authRepository,
                billingRepository: billingRepository,
                billingService: billingService,
                cameraService: cameraService,
                cardTextParser: cardTextParser,
                configService: configService,
                defaultItemOwnershipStateService: defaultItemOwnershipStateService,
                errorReporter: errorReporter,
                eventService: eventService,
                httpClient: client,
                pasteboardService: pasteboardService,
                policyService: policyService,
                rehydrationHelper: rehydrationHelper,
                reviewPromptService: reviewPromptService,
                settingsRepository: settingsRepository,
                stateService: stateService,
                totpService: totpService,
                vaultRepository: vaultRepository,
            ),
            state: CipherItemState(
                customFields: [
                    CustomFieldState(
                        name: "fieldName1",
                        type: .hidden,
                        value: "old",
                    ),
                ],
                hasPremium: true,
            ),
            vaultItemActionHelper: vaultItemActionHelper,
        )
        subject.premiumUpgradeHelper = premiumUpgradeHelper
    }

    override func tearDown() {
        super.tearDown()
        authRepository = nil
        appExtensionDelegate = nil
        billingRepository = nil
        billingService = nil
        cameraService = nil
        cardTextParser = nil
        client = nil
        configService = nil
        coordinator = nil
        defaultItemOwnershipStateService = nil
        errorReporter = nil
        eventService = nil
        pasteboardService = nil
        rehydrationHelper = nil
        reviewPromptService = nil
        settingsRepository = nil
        stateService = nil
        subject = nil
        totpService = nil
        vaultItemActionHelper = nil
        vaultRepository = nil
    }

    // MARK: Private

    /// Recreates the subject for a fresh add-login session so one-shot initialization guards
    /// start unset.
    @MainActor
    private func setUpSubjectForAddLogin() {
        subject = AddEditItemProcessor(
            appExtensionDelegate: appExtensionDelegate,
            coordinator: coordinator.asAnyCoordinator(),
            delegate: delegate,
            services: ServiceContainer.withMocks(
                authRepository: authRepository,
                billingRepository: billingRepository,
                billingService: billingService,
                cameraService: cameraService,
                cardTextParser: cardTextParser,
                configService: configService,
                defaultItemOwnershipStateService: defaultItemOwnershipStateService,
                errorReporter: errorReporter,
                eventService: eventService,
                httpClient: client,
                pasteboardService: pasteboardService,
                policyService: policyService,
                rehydrationHelper: rehydrationHelper,
                reviewPromptService: reviewPromptService,
                settingsRepository: settingsRepository,
                stateService: stateService,
                totpService: totpService,
                vaultRepository: vaultRepository,
            ),
            state: CipherItemState(addItem: .login, hasPremium: false),
            vaultItemActionHelper: vaultItemActionHelper,
        )
    }

    /// Recreates the subject in the add login configuration, set to navigate to the new item's
    /// view screen in the same navigation stack when saved.
    @MainActor
    private func setUpSubjectNavigatingToViewItemOnSave() {
        subject = AddEditItemProcessor(
            appExtensionDelegate: appExtensionDelegate,
            coordinator: coordinator.asAnyCoordinator(),
            delegate: delegate,
            services: ServiceContainer.withMocks(
                billingService: billingService,
                errorReporter: errorReporter,
                eventService: eventService,
                policyService: policyService,
                reviewPromptService: reviewPromptService,
                stateService: stateService,
                vaultRepository: vaultRepository,
            ),
            state: CipherItemState(addItem: .login, hasPremium: true),
            vaultItemActionHelper: vaultItemActionHelper,
            navigatesToViewItemOnSave: true,
        )
    }

    // MARK: Tests

    /// `receive(_:)` with `.customField(.booleanFieldChanged)` changes
    /// the boolean value of the custom field.
    @MainActor
    func test_customField_booleanFieldChanged() {
        subject.state.customFieldsState.customFields = [
            CustomFieldState(
                name: "fieldName1",
                type: .boolean,
                value: "true",
            ),
        ]
        XCTAssertEqual(subject.state.customFieldsState.customFields.first?.name, "fieldName1")
        XCTAssertEqual(subject.state.customFieldsState.customFields.first?.type, .boolean)
        XCTAssertEqual(subject.state.customFieldsState.customFields.first?.booleanValue, true)
        subject.receive(.customField(.booleanFieldChanged(false, 0)))
        XCTAssertEqual(subject.state.customFieldsState.customFields.first?.booleanValue, false)
    }

    /// `receive(_:)` with `.customField(.customFieldAdded)` adds a new custom field view.
    @MainActor
    func test_customField_customFieldAdded() {
        XCTAssertEqual(subject.state.customFieldsState.customFields.count, 1)
        subject.receive(.customField(.customFieldAdded(.text, "fieldName2")))
        XCTAssertEqual(subject.state.customFieldsState.customFields.count, 2)
        XCTAssertEqual(subject.state.customFieldsState.customFields[1].name, "fieldName2")
        XCTAssertEqual(subject.state.customFieldsState.customFields[1].type, .text)
        XCTAssertNil(subject.state.customFieldsState.customFields[1].value)
    }

    /// `receive(_:)` with `.customField(.customFieldAdded)` adds a new linked custom field view and selects
    /// default `LinkedIdType`.
    @MainActor
    func test_customField_customFieldAdded_linked() {
        XCTAssertEqual(subject.state.customFieldsState.customFields.count, 1)
        subject.receive(.customField(.customFieldAdded(.linked, "linked field")))
        XCTAssertEqual(subject.state.customFieldsState.customFields.count, 2)
        XCTAssertEqual(subject.state.customFieldsState.customFields[1].name, "linked field")
        XCTAssertEqual(subject.state.customFieldsState.customFields[1].type, .linked)
        XCTAssertNil(subject.state.customFieldsState.customFields[1].value)
        XCTAssertEqual(
            subject.state.customFieldsState.customFields[1].linkedIdType,
            LinkedIdType.getLinkedIdType(for: subject.state.customFieldsState.cipherType).first,
        )
    }

    /// `receive(_:)` with `.customField(.customFieldChanged(newValue:,index:))` changes
    /// the value of the custom field.
    @MainActor
    func test_customField_customFieldChanged() {
        subject.receive(.customField(.customFieldChanged("newValue", index: 0)))
        XCTAssertEqual(subject.state.customFieldsState.customFields.count, 1)
        XCTAssertEqual(subject.state.customFieldsState.customFields.first?.name, "fieldName1")
        XCTAssertEqual(subject.state.customFieldsState.customFields.first?.type, .hidden)
        XCTAssertEqual(subject.state.customFieldsState.customFields.first?.value, "newValue")
    }

    /// `receive(_:)` with `.customField(.customFieldNameChanged)` changes the name of the custom field.
    @MainActor
    func test_customField_customFieldNameChanged() {
        subject.receive(.customField(.customFieldNameChanged(index: 0, newValue: "newFieldName")))
        XCTAssertEqual(subject.state.customFieldsState.customFields.count, 1)
        XCTAssertEqual(subject.state.customFieldsState.customFields.first?.name, "newFieldName")
        XCTAssertEqual(subject.state.customFieldsState.customFields.first?.type, .hidden)
        XCTAssertEqual(subject.state.customFieldsState.customFields.first?.value, "old")
    }

    /// `receive(_:)` with `customField(.editCustomFieldNamePressed(index:))` navigates
    /// to the `.alert` route to edit the existing custom field name .
    @MainActor
    func test_receive_editCustomFieldNamePressed() async throws {
        XCTAssertEqual(subject.state.customFieldsState.customFields.last?.name, "fieldName1")
        subject.receive(.customField(.editCustomFieldNamePressed(index: 0)))
        let alert = try XCTUnwrap(coordinator.alertShown.last)
        XCTAssertEqual(alert, .nameCustomFieldAlert { _ in })
        var textField = try XCTUnwrap(alert.alertTextFields.first)
        textField = AlertTextField(id: "name", text: "new field name")
        let okAction = try XCTUnwrap(alert.alertActions.first(where: { $0.title == Localizations.ok }))
        await okAction.handler?(okAction, [textField])
        // validate a new custom field was added to the state.
        XCTAssertEqual(subject.state.customFieldsState.customFields.count, 1)
        XCTAssertEqual(subject.state.customFieldsState.customFields.last?.name, "new field name")
    }

    /// `receive(_:)` with `.customField(.moveDownCustomFieldPressed(index:))` move down
    /// the index of the given custom field.
    @MainActor
    func test_customField_moveDownCustomFieldPressed() {
        let originalCustomFields = [
            CustomFieldState(
                name: "fieldName1",
                type: .hidden,
                value: "value1",
            ),
            CustomFieldState(
                name: "fieldName2",
                type: .text,
                value: "value2",
            ),
        ]

        subject.state.customFieldsState.customFields = originalCustomFields
        XCTAssertEqual(subject.state.customFieldsState.customFields.count, 2)
        XCTAssertEqual(subject.state.customFieldsState.customFields.first?.name, "fieldName1")
        XCTAssertEqual(subject.state.customFieldsState.customFields.first?.type, .hidden)
        XCTAssertEqual(subject.state.customFieldsState.customFields.first?.value, "value1")

        // move down the first custom field and validate the state change.
        subject.receive(.customField(.moveDownCustomFieldPressed(index: 0)))
        XCTAssertEqual(subject.state.customFieldsState.customFields, originalCustomFields.reversed())
    }

    /// `receive(_:)` with `.customField(.moveDownCustomFieldPressed(index:))` will not
    ///  change anything if the the given index to move down was wrong.
    @MainActor
    func test_customField_moveDownCustomFieldPressed_wrongIndexes() {
        let originalCustomFields = [
            CustomFieldState(
                name: "fieldName1",
                type: .hidden,
                value: "value1",
            ),
            CustomFieldState(
                name: "fieldName2",
                type: .text,
                value: "value2",
            ),
        ]

        subject.state.customFieldsState.customFields = originalCustomFields
        XCTAssertEqual(subject.state.customFieldsState.customFields.count, 2)
        XCTAssertEqual(subject.state.customFieldsState.customFields.first?.name, "fieldName1")
        XCTAssertEqual(subject.state.customFieldsState.customFields.first?.type, .hidden)
        XCTAssertEqual(subject.state.customFieldsState.customFields.first?.value, "value1")

        // test wrong indexes for move down custom field.
        subject.receive(.customField(.moveDownCustomFieldPressed(index: 2)))
        XCTAssertEqual(subject.state.customFieldsState.customFields, originalCustomFields)

        subject.receive(.customField(.moveDownCustomFieldPressed(index: 1)))
        XCTAssertEqual(subject.state.customFieldsState.customFields, originalCustomFields)

        subject.receive(.customField(.moveDownCustomFieldPressed(index: -1)))
        XCTAssertEqual(subject.state.customFieldsState.customFields, originalCustomFields)
    }

    /// `receive(_:)` with `.customField(.moveUpCustomFieldPressed(index:))` move up
    /// the index of the given custom field.
    @MainActor
    func test_customField_moveUpCustomFieldPressed() {
        let originalCustomFields = [
            CustomFieldState(
                name: "fieldName1",
                type: .hidden,
                value: "value1",
            ),
            CustomFieldState(
                name: "fieldName2",
                type: .text,
                value: "value2",
            ),
        ]

        subject.state.customFieldsState.customFields = originalCustomFields
        XCTAssertEqual(subject.state.customFieldsState.customFields.count, 2)
        XCTAssertEqual(subject.state.customFieldsState.customFields[0].name, "fieldName1")
        XCTAssertEqual(subject.state.customFieldsState.customFields[0].type, .hidden)
        XCTAssertEqual(subject.state.customFieldsState.customFields[0].value, "value1")

        // move up the second custom field and validate the state change.
        subject.receive(.customField(.moveUpCustomFieldPressed(index: 1)))
        XCTAssertEqual(subject.state.customFieldsState.customFields, originalCustomFields.reversed())
    }

    /// `receive(_:)` with `.customField(.moveUpCustomFieldPressed(index:))` will not change anything if
    /// the the given index to move up was wrong.
    @MainActor
    func test_customField_moveUpCustomFieldPressed_wrongIndexes() {
        let originalCustomFields = [
            CustomFieldState(
                name: "fieldName1",
                type: .hidden,
                value: "value1",
            ),
            CustomFieldState(
                name: "fieldName2",
                type: .text,
                value: "value2",
            ),
        ]

        subject.state.customFieldsState.customFields = originalCustomFields
        XCTAssertEqual(subject.state.customFieldsState.customFields.count, 2)
        XCTAssertEqual(subject.state.customFieldsState.customFields.first?.name, "fieldName1")
        XCTAssertEqual(subject.state.customFieldsState.customFields.first?.type, .hidden)
        XCTAssertEqual(subject.state.customFieldsState.customFields.first?.value, "value1")

        // test wrong indexes for move down custom field.
        subject.receive(.customField(.moveUpCustomFieldPressed(index: 2)))
        XCTAssertEqual(subject.state.customFieldsState.customFields, originalCustomFields)

        subject.receive(.customField(.moveUpCustomFieldPressed(index: 0)))
        XCTAssertEqual(subject.state.customFieldsState.customFields, originalCustomFields)

        subject.receive(.customField(.moveUpCustomFieldPressed(index: -1)))
        XCTAssertEqual(subject.state.customFieldsState.customFields, originalCustomFields)
    }

    /// `receive(_:)` with `customField(.newCustomFieldPressed)` navigates to the `.alert` route
    /// to select the new custom field type.
    @MainActor
    func test_receive_newCustomFieldPressed() async throws {
        subject.receive(.customField(.newCustomFieldPressed))

        // Validate that select custom field type action sheet is shown.
        let alert = try XCTUnwrap(coordinator.alertShown.last)
        XCTAssertEqual(alert.alertActions.count, 5)
        XCTAssertEqual(alert.alertActions[0].title, Localizations.fieldTypeText)
        XCTAssertEqual(alert.alertActions[1].title, Localizations.fieldTypeHidden)
        XCTAssertEqual(alert.alertActions[2].title, Localizations.fieldTypeBoolean)
        XCTAssertEqual(alert.alertActions[3].title, Localizations.fieldTypeLinked)
        XCTAssertEqual(alert.alertActions[4].title, Localizations.cancel)
    }

    /// `receive(_:)` with `customField(.newCustomFieldPressed)` navigates to the `.alert` route
    /// to select the new custom field type for secure note.
    @MainActor
    func test_receive_newCustomFieldPressed_forSecureNote() async throws {
        subject.state.type = .secureNote
        subject.receive(.customField(.newCustomFieldPressed))

        // Validate that select custom field type action sheet is shown.
        let alert = try XCTUnwrap(coordinator.alertShown.last)
        XCTAssertEqual(alert.alertActions.count, 4)
        XCTAssertEqual(alert.alertActions[0].title, Localizations.fieldTypeText)
        XCTAssertEqual(alert.alertActions[1].title, Localizations.fieldTypeHidden)
        XCTAssertEqual(alert.alertActions[2].title, Localizations.fieldTypeBoolean)
        XCTAssertEqual(alert.alertActions[3].title, Localizations.cancel)
    }

    /// `receive(_:)` with `customField(.newCustomFieldPressed)` navigates to the `.alert` route
    /// to select the new custom field type for SSH key.
    @MainActor
    func test_receive_newCustomFieldPressed_forSSHKey() async throws {
        subject.state.type = .sshKey
        subject.receive(.customField(.newCustomFieldPressed))

        // Validate that select custom field type action sheet is shown.
        let alert = try XCTUnwrap(coordinator.alertShown.last)
        XCTAssertEqual(alert.alertActions.count, 4)
        XCTAssertEqual(alert.alertActions[0].title, Localizations.fieldTypeText)
        XCTAssertEqual(alert.alertActions[1].title, Localizations.fieldTypeHidden)
        XCTAssertEqual(alert.alertActions[2].title, Localizations.fieldTypeBoolean)
        XCTAssertEqual(alert.alertActions[3].title, Localizations.cancel)
    }

    /// `receive(_:)` with `.customField(.removeCustomFieldPressed(index:))` will remove
    /// the  custom field from given index.
    @MainActor
    func test_customField_removeCustomFieldPressed() {
        let originalCustomFields = [
            CustomFieldState(
                name: "fieldName1",
                type: .hidden,
                value: "value1",
            ),
            CustomFieldState(
                name: "fieldName2",
                type: .text,
                value: "value2",
            ),
        ]

        subject.state.customFieldsState.customFields = originalCustomFields
        XCTAssertEqual(subject.state.customFieldsState.customFields.count, 2)
        XCTAssertEqual(subject.state.customFieldsState.customFields.first?.name, "fieldName1")
        XCTAssertEqual(subject.state.customFieldsState.customFields.first?.type, .hidden)
        XCTAssertEqual(subject.state.customFieldsState.customFields.first?.value, "value1")

        subject.receive(.customField(.removeCustomFieldPressed(index: 1)))
        XCTAssertEqual(subject.state.customFieldsState.customFields, [originalCustomFields[0]])

        subject.receive(.customField(.removeCustomFieldPressed(index: 0)))
        XCTAssertEqual(subject.state.customFieldsState.customFields, [])
    }

    /// `receive(_:)` with `.customField(.removeCustomFieldPressed(index:))` will not change anything
    /// if  given index was wrong.
    @MainActor
    func test_customField_removeCustomFieldPressed_wrongIndexes() {
        let originalCustomFields = [
            CustomFieldState(
                name: "fieldName1",
                type: .hidden,
                value: "value1",
            ),
            CustomFieldState(
                name: "fieldName2",
                type: .text,
                value: "value2",
            ),
        ]

        subject.state.customFieldsState.customFields = originalCustomFields
        XCTAssertEqual(subject.state.customFieldsState.customFields.count, 2)
        XCTAssertEqual(subject.state.customFieldsState.customFields.first?.name, "fieldName1")
        XCTAssertEqual(subject.state.customFieldsState.customFields.first?.type, .hidden)
        XCTAssertEqual(subject.state.customFieldsState.customFields.first?.value, "value1")

        subject.receive(.customField(.removeCustomFieldPressed(index: -1)))
        XCTAssertEqual(subject.state.customFieldsState.customFields, originalCustomFields)

        subject.receive(.customField(.removeCustomFieldPressed(index: 2)))
        XCTAssertEqual(subject.state.customFieldsState.customFields, originalCustomFields)

        subject.receive(.customField(.removeCustomFieldPressed(index: 3)))
        XCTAssertEqual(subject.state.customFieldsState.customFields, originalCustomFields)
    }

    /// `receive(_:)` with `customField(.selectedCustomFieldType)` navigates to the `.alert` route
    /// to name the new custom field.
    @MainActor
    func test_customField_selectedCustomFieldType() async throws {
        subject.receive(.customField(.selectedCustomFieldType(.boolean)))

        // Validate that the new custom field name alert is shown.
        let alert = try XCTUnwrap(coordinator.alertShown.last)
        XCTAssertEqual(alert, .nameCustomFieldAlert { _ in })
        var textField = try XCTUnwrap(alert.alertTextFields.first)
        textField = AlertTextField(id: "name", text: "field name")
        let okAction = try XCTUnwrap(alert.alertActions.first(where: { $0.title == Localizations.ok }))
        await okAction.handler?(okAction, [textField])
        // validate a new custom field was added to the state.
        XCTAssertEqual(subject.state.customFieldsState.customFields.count, 2)
        XCTAssertEqual(subject.state.customFieldsState.customFields.last?.name, "field name")
        XCTAssertEqual(subject.state.customFieldsState.customFields.last?.type, .boolean)
    }

    /// `receive(_:)` with `customField(.selectedLinkedIdType)` updates
    /// the `.linkedIdType` of the custom field.
    @MainActor
    func test_customField_selectedLinkedIdType() async throws {
        let originalCustomFields = [
            CustomFieldState(
                linkedIdType: .loginPassword,
                name: "fieldName1",
                type: .linked,
                value: nil,
            ),
        ]
        subject.state.customFieldsState.customFields = originalCustomFields
        XCTAssertEqual(subject.state.customFieldsState.customFields.count, 1)
        XCTAssertEqual(subject.state.customFieldsState.customFields.last?.name, "fieldName1")
        XCTAssertEqual(subject.state.customFieldsState.customFields.last?.type, .linked)
        XCTAssertNil(subject.state.customFieldsState.customFields.last?.value)
        XCTAssertEqual(subject.state.customFieldsState.customFields.last?.linkedIdType, .loginPassword)

        subject.receive(.customField(.selectedLinkedIdType(0, .loginUsername)))
        XCTAssertEqual(subject.state.customFieldsState.customFields.last?.linkedIdType, .loginUsername)
    }

    /// `receive(_:)` with `customField(.togglePasswordVisibilityChanged)`  only changes
    /// the `isPasswordVisible` of the custom field.
    @MainActor
    func test_customField_togglePasswordVisibilityChanged() async throws {
        XCTAssertEqual(subject.state.customFieldsState.customFields[0].isPasswordVisible, false)
        subject.receive(.customField(.togglePasswordVisibilityChanged(true, 0)))
        XCTAssertEqual(subject.state.customFieldsState.customFields.count, 1)
        XCTAssertEqual(subject.state.customFieldsState.customFields.first?.name, "fieldName1")
        XCTAssertEqual(subject.state.customFieldsState.customFields.first?.type, .hidden)
        XCTAssertEqual(subject.state.customFieldsState.customFields[0].isPasswordVisible, true)
    }

    /// `didCancelGenerator()` navigates to the `.dismiss()` route.
    @MainActor
    func test_didCancelGenerator() {
        subject.didCancelGenerator()
        XCTAssertEqual(coordinator.routes.last, .dismiss())
    }

    /// `didCompleteGenerator` with a passphrase value updates the state with the new password value
    /// and navigates to the `.dismiss()` route.
    @MainActor
    func test_didCompleteGenerator_withPassphrase() {
        subject.state.loginState.username = "username123"
        subject.state.loginState.password = "password123"
        subject.didCompleteGenerator(for: .passphrase, with: "passphrase")
        XCTAssertEqual(coordinator.routes.last, .dismiss())
        XCTAssertEqual(subject.state.loginState.password, "passphrase")
        XCTAssertEqual(subject.state.loginState.username, "username123")
    }

    /// `didCompleteGenerator` with a password value updates the state with the new password value
    /// and navigates to the `.dismiss()` route.
    @MainActor
    func test_didCompleteGenerator_withPassword() {
        subject.state.loginState.username = "username123"
        subject.state.loginState.password = "password123"
        subject.didCompleteGenerator(for: .password, with: "password")
        XCTAssertEqual(coordinator.routes.last, .dismiss())
        XCTAssertEqual(subject.state.loginState.password, "password")
        XCTAssertEqual(subject.state.loginState.username, "username123")
    }

    /// `didCompleteGenerator` with a username value updates the state with the new username value
    /// and navigates to the `.dismiss()` route.
    @MainActor
    func test_didCompleteGenerator_withUsername() {
        subject.state.loginState.username = "username123"
        subject.state.loginState.password = "password123"
        subject.didCompleteGenerator(for: .username, with: "email@example.com")
        XCTAssertEqual(coordinator.routes.last, .dismiss())
        XCTAssertEqual(subject.state.loginState.username, "email@example.com")
        XCTAssertEqual(subject.state.loginState.password, "password123")
    }

    /// `didCompleteCapture` with a value updates the state with the new auth key value
    /// and navigates to the `.dismiss` route.
    @MainActor
    func test_didCompleteCapture_failure() {
        subject.state.loginState.totpState = .none
        totpService.getTOTPConfigurationThrowableError = TOTPKeyError.invalidKeyFormat
        let captureCoordinator = MockCoordinator<AuthenticatorKeyCaptureRoute, AuthenticatorKeyCaptureEvent>()
        subject.didCompleteCapture(captureCoordinator.asAnyCoordinator(), with: "1234")
        var dismissAction: DismissAction?
        if case let .dismiss(onDismiss) = captureCoordinator.routes.last {
            dismissAction = onDismiss
        }
        XCTAssertNotNil(dismissAction)
        dismissAction?.action()
        XCTAssertEqual(
            coordinator.alertShown.last,
            Alert(
                title: Localizations.authenticatorKeyReadError,
                message: nil,
                alertActions: [
                    AlertAction(title: Localizations.ok, style: .default),
                ],
            ),
        )
        XCTAssertEqual(subject.state.loginState.authenticatorKey, "")
        XCTAssertNil(subject.state.toast)
    }

    /// `didCompleteCapture` with a value updates the state with the new auth key value
    /// and navigates to the `.dismiss()` route.
    @MainActor
    func test_didCompleteCapture_success() throws {
        subject.state.loginState.totpState = .none
        let key = String.standardTotpKey
        let keyConfig = TOTPKeyModel(authenticatorKey: key)
        totpService.getTOTPConfigurationReturnValue = keyConfig
        totpService.getTOTPConfigurationThrowableError = nil
        let captureCoordinator = MockCoordinator<AuthenticatorKeyCaptureRoute, AuthenticatorKeyCaptureEvent>()
        subject.didCompleteCapture(captureCoordinator.asAnyCoordinator(), with: key)
        var dismissAction: DismissAction?
        if case let .dismiss(onDismiss) = captureCoordinator.routes.last {
            dismissAction = onDismiss
        }
        XCTAssertNotNil(dismissAction)
        dismissAction?.action()
        XCTAssertEqual(subject.state.loginState.authenticatorKey, .standardTotpKey)
        XCTAssertEqual(subject.state.toast, Toast(title: Localizations.authenticatorKeyAdded))
    }

    /// `didMoveCipher(_:to:)` displays a toast after the cipher is moved to the organization.
    @MainActor
    func test_didMoveCipher() {
        subject.didMoveCipher(.fixture(name: "Bitwarden Password"), to: .organization(id: "1", name: "Organization"))

        waitFor { subject.state.toast != nil }

        XCTAssertEqual(
            subject.state.toast,
            Toast(title: Localizations.movedItemToOrg("Bitwarden Password", "Organization")),
        )
    }

    /// `didUpdateCipher()` displays the toast for the item's type after the cipher is updated.
    @MainActor
    func test_didUpdateCipher() {
        subject.state.type = .driversLicense

        subject.didUpdateCipher()

        waitFor { subject.state.toast != nil }

        XCTAssertEqual(subject.state.toast, Toast(title: Localizations.licenseSaved))
    }

    /// `folderAdded(_:)` sets the selected folder to the folder that was added without showing a
    /// toast.
    @MainActor
    func test_folderAdded() {
        let newFolder = FolderView.fixture(name: "New folder")
        subject.state.folders = [.default, .custom(newFolder)]
        XCTAssertNil(subject.state.toast)

        subject.folderAdded(newFolder)

        XCTAssertEqual(subject.state.folder, .custom(newFolder))
        XCTAssertNil(subject.state.toast)
    }

    /// `init(appExtensionDelegate:coordinator:delegate:services:state:)` with adding configuration
    /// doesn't add itself as a rehydratable target.
    @MainActor
    func test_init_addingConfiguration() {
        rehydrationHelper.rehydratableTargets.removeAll()

        subject = AddEditItemProcessor(
            appExtensionDelegate: appExtensionDelegate,
            coordinator: coordinator.asAnyCoordinator(),
            delegate: delegate,
            services: ServiceContainer.withMocks(
                authRepository: authRepository,
                billingService: billingService,
                cameraService: cameraService,
                errorReporter: errorReporter,
                eventService: eventService,
                httpClient: client,
                pasteboardService: pasteboardService,
                policyService: policyService,
                stateService: stateService,
                totpService: totpService,
                vaultRepository: vaultRepository,
            ),
            state: CipherItemState(
                addItem: .login,
                hasPremium: false,
            ),
            vaultItemActionHelper: vaultItemActionHelper,
        )
        XCTAssertTrue(rehydrationHelper.rehydratableTargets.isEmpty)
    }

    /// `init(appExtensionDelegate:coordinator:delegate:services:state:)` with editing configuration
    /// doesn't add itself as a rehydratable target.
    @MainActor
    func test_init_editingConfiguration() {
        rehydrationHelper.rehydratableTargets.removeAll()

        subject = AddEditItemProcessor(
            appExtensionDelegate: appExtensionDelegate,
            coordinator: coordinator.asAnyCoordinator(),
            delegate: delegate,
            services: ServiceContainer.withMocks(
                authRepository: authRepository,
                billingService: billingService,
                cameraService: cameraService,
                errorReporter: errorReporter,
                eventService: eventService,
                httpClient: client,
                pasteboardService: pasteboardService,
                policyService: policyService,
                rehydrationHelper: rehydrationHelper,
                stateService: stateService,
                totpService: totpService,
                vaultRepository: vaultRepository,
            ),
            state: CipherItemState(
                existing: CipherView.fixture(),
                hasPremium: false,
            )!,
            vaultItemActionHelper: vaultItemActionHelper,
        )
        waitFor(
            !rehydrationHelper.rehydratableTargets.isEmpty
                && rehydrationHelper.rehydratableTargets[0] is AddEditItemProcessor,
        )
    }

    /// `perform(_:)` with `.appeared` loads the card scanner feature flag.
    @MainActor
    func test_perform_appeared_featureFlags_cardScanner() async {
        configService.featureFlagsBool[.cardScanner] = true
        await subject.perform(.appeared)
        XCTAssertTrue(subject.state.cardItemState.cardScannerEnabled)
    }

    /// `perform(_:)` with `.appeared` sets `isPremiumTrialActive` while the user's reverse Premium
    /// trial is running.
    @MainActor
    func test_perform_appeared_premiumTrial() async {
        await subject.perform(.appeared)
        XCTAssertFalse(subject.state.isPremiumTrialActive)

        billingService.premiumTrialStateReturnValue = .active(
            daysLeft: 30,
            endDate: Date(year: 2027, month: 1, day: 2),
        )
        await subject.perform(.appeared)
        XCTAssertTrue(subject.state.isPremiumTrialActive)
    }

    /// `perform(_:)` with `.appeared` loads the windows-desktop-autotype-ga feature flag.
    @MainActor
    func test_perform_appeared_featureFlags_windowsDesktopAutotypeGA() async {
        configService.featureFlagsBool[.windowsDesktopAutotypeGA] = true
        await subject.perform(.appeared)
        XCTAssertTrue(subject.state.loginState.isAutotypeGAFeatureFlagEnabled)
    }

    /// `perform(_:)` with `.appeared` doesn't show the password autofill alert if it has already been shown.
    @MainActor
    func test_perform_appeared_showPasswordAutofill_alreadyShown() async {
        stateService.addSitePromptShown = true
        await subject.perform(.appeared)
        XCTAssertTrue(coordinator.alertShown.isEmpty)
    }

    /// `perform(_:)` with `.appeared` doesn't show the password autofill alert if it's in the extension.
    @MainActor
    func test_perform_appeared_showPasswordAutofill_extension() async {
        appExtensionDelegate.isInAppExtension = true
        await subject.perform(.appeared)
        XCTAssertTrue(coordinator.alertShown.isEmpty)
    }

    /// `perform(_:)` with `.appeared` doesn't show the password autofill alert if the user isn't adding a login.
    @MainActor
    func test_perform_appeared_showPasswordAutofill_nonLoginType() async {
        subject.state.type = .card
        await subject.perform(.appeared)
        XCTAssertTrue(coordinator.alertShown.isEmpty)
    }

    /// `perform(_:)` with `.appeared` shows the password autofill alert.
    @MainActor
    func test_perform_appeared_showPasswordAutofill_notShown() async {
        await subject.perform(.appeared)
        XCTAssertEqual(coordinator.alertShown.last, .passwordAutofillInformation())
        XCTAssertTrue(stateService.addSitePromptShown)
    }

    /// `perform(_:)` with `.archivedPressed` calls the vault item action helper to archive the item.
    @MainActor
    func test_perform_archivedPressed() async {
        subject.state = CipherItemState(
            existing: .loginFixture(id: "123"),
            hasPremium: false,
        )!

        await subject.perform(.archivedPressed)

        XCTAssertEqual(vaultItemActionHelper.archiveCalled, true)
        XCTAssertEqual(vaultItemActionHelper.archiveReceivedArguments?.cipher.id, "123")
    }

    /// `perform(_:)` with `.archivedPressed` delegates to the Premium upgrade helper.
    @MainActor
    func test_perform_archivedPressed_navigateToPremiumUpgrade() async {
        subject.state = CipherItemState(
            existing: .loginFixture(id: "123"),
            hasPremium: false,
        )!

        await subject.perform(.archivedPressed)

        XCTAssertEqual(vaultItemActionHelper.archiveCalled, true)
        XCTAssertNotNil(vaultItemActionHelper.archiveReceivedArguments?.handleNavigateToPremiumUpgrade)

        await vaultItemActionHelper.archiveReceivedArguments?.handleNavigateToPremiumUpgrade()
        XCTAssertTrue(premiumUpgradeHelper.navigateToPremiumUpgradeCalled)
    }

    /// `perform(_:)` with `.archivedPressed` handles completion.
    @MainActor
    func test_perform_archivedPressed_withCompletion() async {
        subject.state = CipherItemState(
            existing: .loginFixture(id: "123"),
            hasPremium: false,
        )!

        await subject.perform(.archivedPressed)

        XCTAssertEqual(vaultItemActionHelper.archiveCalled, true)
        XCTAssertNotNil(vaultItemActionHelper.archiveReceivedArguments?.completionHandler)

        vaultItemActionHelper.archiveReceivedArguments?.completionHandler()

        var dismissAction: DismissAction?
        if case let .dismiss(onDismiss) = coordinator.routes.last {
            dismissAction = onDismiss
        }
        XCTAssertNotNil(dismissAction)
        dismissAction?.action()
        XCTAssertTrue(delegate.itemArchivedCalled)
    }

    /// `perform(:)` with `.appeared` should set the `isLearnNewLoginActionCardEligible` to `true`
    /// if the `learnNewLoginActionCardStatus` is `incomplete`.
    @MainActor
    func test_perform_checkLearnNewLoginActionCardEligibility() async {
        stateService.learnNewLoginActionCardStatus = .incomplete
        subject = AddEditItemProcessor(
            appExtensionDelegate: nil,
            coordinator: coordinator.asAnyCoordinator(),
            delegate: delegate,
            services: ServiceContainer.withMocks(
                authRepository: authRepository,
                billingService: billingService,
                cameraService: cameraService,
                configService: configService,
                defaultItemOwnershipStateService: defaultItemOwnershipStateService,
                errorReporter: errorReporter,
                eventService: eventService,
                httpClient: client,
                pasteboardService: pasteboardService,
                policyService: policyService,
                rehydrationHelper: rehydrationHelper,
                reviewPromptService: reviewPromptService,
                stateService: stateService,
                totpService: totpService,
                vaultRepository: vaultRepository,
            ),
            state: CipherItemState(
                customFields: [
                    CustomFieldState(
                        name: "fieldName1",
                        type: .hidden,
                        value: "old",
                    ),
                ],
                hasPremium: true,
            ),
            vaultItemActionHelper: vaultItemActionHelper,
        )
        await subject.perform(.appeared)
        XCTAssertTrue(subject.state.isLearnNewLoginActionCardEligible)
    }

    /// `perform(:)` with `.appeared` should not set the `isLearnNewLoginActionCardEligible` to `true`
    /// if app is in iOS extension flow.
    @MainActor
    func test_perform_checkLearnNewLoginActionCardEligibility_false_iOSExtension() async {
        stateService.learnNewLoginActionCardStatus = .incomplete
        subject = AddEditItemProcessor(
            appExtensionDelegate: appExtensionDelegate,
            coordinator: coordinator.asAnyCoordinator(),
            delegate: delegate,
            services: ServiceContainer.withMocks(
                authRepository: authRepository,
                billingService: billingService,
                cameraService: cameraService,
                configService: configService,
                defaultItemOwnershipStateService: defaultItemOwnershipStateService,
                errorReporter: errorReporter,
                eventService: eventService,
                httpClient: client,
                pasteboardService: pasteboardService,
                policyService: policyService,
                rehydrationHelper: rehydrationHelper,
                reviewPromptService: reviewPromptService,
                stateService: stateService,
                totpService: totpService,
                vaultRepository: vaultRepository,
            ),
            state: CipherItemState(
                customFields: [
                    CustomFieldState(
                        name: "fieldName1",
                        type: .hidden,
                        value: "old",
                    ),
                ],
                hasPremium: true,
            ),
            vaultItemActionHelper: vaultItemActionHelper,
        )
        await subject.perform(.appeared)
        XCTAssertFalse(subject.state.isLearnNewLoginActionCardEligible)
    }

    /// `perform(_:)` with `.appeared` checks if user has masterpassword.
    @MainActor
    func test_perform_appeared_checkUserHasMasterPassword_true() async {
        authRepository.hasMasterPasswordResult = .success(true)
        await subject.perform(.appeared)
        XCTAssertTrue(subject.state.showMasterPasswordReprompt)
    }

    /// `perform(_:)` with `.appeared` checks if user has masterpassword.
    @MainActor
    func test_perform_appeared_checkUserHasMasterPassword_false() async {
        authRepository.hasMasterPasswordResult = .success(false)
        await subject.perform(.appeared)
        XCTAssertFalse(subject.state.showMasterPasswordReprompt)
    }

    /// `perform` with `.checkPasswordPressed` checks the password with the HIBP service.
    @MainActor
    func test_perform_checkPasswordPressed_exposedPassword() async throws {
        subject.state.loginState.password = "password1234"
        client.result = .httpSuccess(testData: .hibpLeakedPasswords)

        await subject.perform(.checkPasswordPressed)

        XCTAssertEqual(client.requests.count, 1)
        XCTAssertEqual(client.requests[0].url, URL(string: "https://api.pwnedpasswords.com/range/e6b6a"))
        XCTAssertEqual(coordinator.alertShown.last, Alert(
            title: Localizations.thisPasswordHasBeenExposedXTimesDescriptionLong(1957),
            message: nil,
            alertActions: [
                AlertAction(title: Localizations.ok, style: .default),
            ],
        ))
    }

    /// `perform` with `.checkPasswordPressed` checks the password with the HIBP service.
    @MainActor
    func test_perform_checkPasswordPressed_safePassword() async throws {
        subject.state.loginState.password = "iqpeor,kmn!JO8932jldfasd"
        client.result = .httpSuccess(testData: .hibpLeakedPasswords)

        await subject.perform(.checkPasswordPressed)

        XCTAssertEqual(client.requests.count, 1)
        XCTAssertEqual(client.requests[0].url, URL(string: "https://api.pwnedpasswords.com/range/c3ed8"))
        XCTAssertEqual(coordinator.alertShown.last, Alert(
            title: Localizations.passwordSafe,
            message: nil,
            alertActions: [
                AlertAction(title: Localizations.ok, style: .default),
            ],
        ))
    }

    /// Tapping the copy button on the auth key row dispatches the `.copyPassword` action.
    @MainActor
    func test_perform_copyTotp() async throws {
        subject.state.loginState.totpState = LoginTOTPState("JBSWY3DPEHPK3PXP")

        await subject.perform(.copyTotpPressed)
        XCTAssertEqual(
            subject.state.loginState.authenticatorKey,
            pasteboardService.copyReceivedString,
        )
    }

    /// `perform(_:)` with `.deletePressed` presents the confirmation alert before delete the item and displays
    /// generic error alert if soft deleting fails.
    @MainActor
    func test_perform_deletePressed_genericError() async throws {
        subject.state = CipherItemState(existing: .fixture(id: "123"), hasPremium: false)!
        struct TestError: Error, Equatable {}
        vaultRepository.softDeleteCipherResult = .failure(TestError())
        await subject.perform(.deletePressed)
        // Ensure the alert is shown.
        let alert = coordinator.alertShown.last
        XCTAssertEqual(alert, .deleteCipherConfirmation(isSoftDelete: true) {})

        // Tap the "Yes" button on the alert.
        let action = try XCTUnwrap(alert?.alertActions.first(where: { $0.title == Localizations.yes }))
        await action.handler?(action, [])

        // Ensure the generic error alert is displayed.
        XCTAssertEqual(coordinator.errorAlertsShown as? [TestError], [TestError()])
        XCTAssertEqual(errorReporter.errors.first as? TestError, TestError())
    }

    /// `perform(_:)` with `.deletePressed` presents the confirmation alert before delete the item and displays
    /// toast if soft deleting succeeds.
    @MainActor
    func test_perform_deletePressed_success() async throws {
        subject.state = CipherItemState(
            existing: .fixture(id: "123"),
            hasPremium: false,
        )!
        vaultRepository.softDeleteCipherResult = .success(())
        await subject.perform(.deletePressed)
        // Ensure the alert is shown.
        let alert = coordinator.alertShown.last
        XCTAssertEqual(alert, .deleteCipherConfirmation(isSoftDelete: true) {})

        // Tap the "Yes" button on the alert.
        let action = try XCTUnwrap(alert?.alertActions.first(where: { $0.title == Localizations.yes }))
        await action.handler?(action, [])

        XCTAssertNil(errorReporter.errors.first)
        // Ensure the cipher is deleted and the view is dismissed.
        let deletedCipher: CipherView = .fixture(id: "123")
        XCTAssertEqual(
            vaultRepository.softDeletedCipher.last?.id,
            deletedCipher.id,
        )
        XCTAssertEqual(
            vaultRepository.softDeletedCipher.last,
            deletedCipher,
        )
        var dismissAction: DismissAction?
        if case let .dismiss(onDismiss) = coordinator.routes.last {
            dismissAction = onDismiss
        }
        XCTAssertNotNil(dismissAction)
        dismissAction?.action()
        XCTAssertTrue(delegate.itemSoftDeletedCalled)
    }

    /// `perform(_:)` with `.dismissNewLoginActionCard` will set `.showLearnNewLoginActionCard` to false
    /// and updates `.learnNewLoginActionCardShown` via  stateService.
    @MainActor
    func test_perform_dismissNewLoginActionCard() async {
        subject.state.isLearnNewLoginActionCardEligible = true
        await subject.perform(.dismissNewLoginActionCard)
        XCTAssertFalse(subject.state.isLearnNewLoginActionCardEligible)
        XCTAssertEqual(stateService.learnNewLoginActionCardStatus, .complete)
    }

    /// `perform(_:)` with `.fetchCipherOptions` fetches the ownership options for a cipher from the repository.
    @MainActor
    func test_perform_fetchCipherOptions() async {
        let collections: [CollectionView] = [
            .fixture(id: "1", name: "Design"),
            .fixture(id: "2", name: "Engineering"),
        ]

        vaultRepository.fetchCipherOwnershipOptions = [.personal(displayName: "user@bitwarden.com")]
        vaultRepository.fetchCollectionsResult = .success(collections)

        await subject.perform(.fetchCipherOptions)

        XCTAssertEqual(subject.state.allUserCollections, collections)
        XCTAssertEqual(subject.state.ownershipOptions, [.personal(displayName: "user@bitwarden.com")])
        try XCTAssertTrue(XCTUnwrap(vaultRepository.fetchCollectionsIncludeReadOnly))

        XCTAssertNil(eventService.collectCipherId)
        XCTAssertNil(eventService.collectEventType)
    }

    /// `perform(_:)` with `.fetchCipherOptions` handles errors.
    @MainActor
    func test_perform_fetchCipherOptions_error() async {
        vaultRepository.fetchCipherOwnershipOptions = [.personal(displayName: "user@bitwarden.com")]
        vaultRepository.fetchCollectionsResult = .failure(BitwardenTestError.example)
        vaultRepository.fetchFoldersResult = .failure(BitwardenTestError.example)

        await subject.perform(.fetchCipherOptions)

        XCTAssertEqual(subject.state.allUserCollections, [])
        XCTAssertEqual(subject.state.folders, [])
        XCTAssertEqual(subject.state.ownershipOptions, [])

        XCTAssertEqual(errorReporter.errors as? [BitwardenTestError], [.example])
    }

    /// `perform(_:)` with `.fetchCipherOptions` sends events on edit.
    @MainActor
    func test_perform_fetchCipherOptions_events() async {
        subject = AddEditItemProcessor(
            appExtensionDelegate: appExtensionDelegate,
            coordinator: coordinator.asAnyCoordinator(),
            delegate: delegate,
            services: ServiceContainer.withMocks(
                authRepository: authRepository,
                billingService: billingService,
                cameraService: cameraService,
                errorReporter: errorReporter,
                eventService: eventService,
                httpClient: client,
                pasteboardService: pasteboardService,
                policyService: policyService,
                stateService: stateService,
                totpService: totpService,
                vaultRepository: vaultRepository,
            ),
            state: CipherItemState(
                existing: CipherView.fixture(id: "100"),
                hasPremium: true,
            )!,
            vaultItemActionHelper: vaultItemActionHelper,
        )
        let collections: [CollectionView] = [
            .fixture(id: "1", name: "Design"),
            .fixture(id: "2", name: "Engineering"),
        ]

        vaultRepository.fetchCipherOwnershipOptions = [.personal(displayName: "user@bitwarden.com")]
        vaultRepository.fetchCollectionsResult = .success(collections)

        await subject.perform(.fetchCipherOptions)

        XCTAssertEqual(subject.state.allUserCollections, collections)
        XCTAssertEqual(subject.state.ownershipOptions, [.personal(displayName: "user@bitwarden.com")])
        try XCTAssertTrue(XCTUnwrap(vaultRepository.fetchCollectionsIncludeReadOnly))

        XCTAssertEqual(eventService.collectCipherId, "100")
        XCTAssertEqual(eventService.collectEventType, .cipherClientViewed)
    }

    /// `perform(_:)` with `.fetchCipherOptions` fetches the ownership options for a cipher and
    /// filters out any preset collections that the user doesn't have access to.
    @MainActor
    func test_perform_fetchCipherOptions_filtersUnavailableCollections() async {
        let owner = CipherOwner.organization(id: "123", name: "Test Org 1")
        subject.state = CipherItemState(
            collectionIds: ["1", "2"],
            hasPremium: false,
            organizationId: owner.organizationId,
        )
        vaultRepository.fetchCipherOwnershipOptions = [owner]
        vaultRepository.fetchCollectionsResult = .success([
            .fixture(id: "2", name: "Engineering"),
        ])

        await subject.perform(.fetchCipherOptions)

        XCTAssertEqual(subject.state.collectionIds, ["2"])
        XCTAssertEqual(subject.state.owner, owner)
    }

    /// `perform(_:)` with `.fetchCipherOptions` fetches the ownership options for a cipher and
    /// filters out any preset collections that the user only has read-only access to.
    @MainActor
    func test_perform_fetchCipherOptions_filtersReadOnlyCollections() async {
        let owner = CipherOwner.organization(id: "123", name: "Test Org 1")
        subject.state = CipherItemState(
            collectionIds: ["1", "2"],
            hasPremium: false,
            organizationId: owner.organizationId,
        )
        vaultRepository.fetchCipherOwnershipOptions = [owner]
        vaultRepository.fetchCollectionsResult = .success([
            .fixture(id: "1", name: "Design", readOnly: true),
            .fixture(id: "2", name: "Engineering"),
        ])

        await subject.perform(.fetchCipherOptions)

        XCTAssertEqual(subject.state.collectionIds, ["2"])
        XCTAssertEqual(subject.state.owner, owner)
    }

    /// `perform(_:)` with `.fetchCipherOptions` fetches the ownership options for a cipher from the repository
    /// when the personal ownership policy is in place.
    @MainActor
    func test_perform_fetchCipherOptions_personalOwnershipPolicy_enabled() async throws {
        let collections: [CollectionView] = [
            .fixture(id: "1", name: "Design"),
            .fixture(id: "2", name: "Engineering"),
        ]

        vaultRepository.fetchCipherOwnershipOptions = [
            .organization(id: "123", name: "Test Org 1"),
            .organization(id: "987", name: "Test Org 2"),
        ]
        vaultRepository.fetchCollectionsResult = .success(collections)

        policyService.organizationsApplyingPolicyToUserResult[.personalOwnership] = ["1"]

        await subject.perform(.fetchCipherOptions)

        XCTAssertEqual(subject.state.collectionIds, [])
        XCTAssertEqual(subject.state.allUserCollections, collections)
        XCTAssertEqual(subject.state.organizationId, "123")
        XCTAssertEqual(subject.state.ownershipOptions, [
            .organization(id: "123", name: "Test Org 1"),
            .organization(id: "987", name: "Test Org 2"),
        ])
        try XCTAssertTrue(XCTUnwrap(vaultRepository.fetchCollectionsIncludeReadOnly))
        try XCTAssertFalse(XCTUnwrap(vaultRepository.fetchCipherOwnershipOptionsIncludePersonal))
    }

    /// `perform(_:)` with `.fetchCipherOptions` fetches the ownership and policy options for a
    /// cipher, but doesn't overwrite the owner if it was previously set to an organization and the
    /// personal ownership policy is in effect.
    @MainActor
    func test_perform_fetchCipherOptions_personalOwnershipPolicy_doesNotOverrideOwner() async {
        let owner = CipherOwner.organization(id: "987", name: "Test Org 2")
        subject.state = CipherItemState(
            collectionIds: ["1"],
            hasPremium: false,
            organizationId: owner.organizationId,
        )

        vaultRepository.fetchCipherOwnershipOptions = [
            .organization(id: "123", name: "Test Org 1"),
            .organization(id: "987", name: "Test Org 2"),
        ]
        vaultRepository.fetchCollectionsResult = .success([
            .fixture(id: "1", name: "Design"),
            .fixture(id: "2", name: "Engineering"),
        ])

        policyService.organizationsApplyingPolicyToUserResult[.personalOwnership] = ["1"]

        await subject.perform(.fetchCipherOptions)

        XCTAssertEqual(subject.state.collectionIds, ["1"])
        XCTAssertEqual(subject.state.owner, owner)
    }

    /// `perform(_:)` with `.fetchCipherOptions` includes read-only collections
    /// so that the state can properly compute if it's deletable
    @MainActor
    func test_perform_fetchCipherOptions_readonly() async {
        let owner = CipherOwner.organization(id: "123", name: "Test Org")
        subject.state = CipherItemState(
            collectionIds: ["1"],
            hasPremium: false,
            organizationId: owner.organizationId,
        )

        vaultRepository.fetchCipherOwnershipOptions = [
            .organization(id: "123", name: "Test Org"),
        ]
        vaultRepository.fetchCollectionsResult = .success([
            .fixture(id: "1", name: "Design", manage: false),
        ])

        await subject.perform(.fetchCipherOptions)

        try XCTAssertTrue(XCTUnwrap(vaultRepository.fetchCollectionsIncludeReadOnly))
        XCTAssertEqual(subject.state.allUserCollections.map(\.id), ["1"])
        XCTAssertEqual(subject.state.collectionIds, ["1"])
        XCTAssertEqual(subject.state.owner, owner)
        XCTAssertFalse(subject.state.canBeDeleted)
        XCTAssertTrue(subject.state.canAssignToCollection)
    }

    /// `perform(_:)` with `.fetchCipherOptions` fetches the ownership options for a cipher from the repository
    /// and selects the default user collection when there's any on adding mode.
    @MainActor
    func test_perform_fetchCipherOptions_defaultUserCollection() async {
        let collections: [CollectionView] = [
            .fixture(id: "1", name: "Design", organizationId: "1"),
            .fixture(id: "2", name: "Engineering", organizationId: "1", type: .defaultUserCollection),
            .fixture(id: "3", name: "Platform", organizationId: "1"),
        ]

        policyService.organizationsApplyingPolicyToUserResult[.personalOwnership] = ["1"]
        vaultRepository.fetchCipherOwnershipOptions = [.organization(id: "1", name: "OrgTest")]
        vaultRepository.fetchCollectionsResult = .success(collections)

        await subject.perform(.fetchCipherOptions)

        XCTAssertEqual(subject.state.allUserCollections, collections)
        XCTAssertEqual(subject.state.ownershipOptions, [.organization(id: "1", name: "OrgTest")])
        XCTAssertEqual(subject.state.collectionIds, ["2"])
    }

    /// `perform(_:)` with `.fetchCipherOptions` fetches the ownership options for a cipher from the repository
    /// and selects the first default user collection when there are multiple on adding mode.
    /// This shouldn't actually happen, but just in case check that the first one is selected.
    @MainActor
    func test_perform_fetchCipherOptions_defaultUserCollectionMultiple() async {
        let collections: [CollectionView] = [
            .fixture(id: "1", name: "Design", organizationId: "1"),
            .fixture(id: "2", name: "Engineering", organizationId: "1", type: .defaultUserCollection),
            .fixture(id: "3", name: "Platform", organizationId: "1", type: .defaultUserCollection),
        ]

        policyService.organizationsApplyingPolicyToUserResult[.personalOwnership] = ["1"]
        vaultRepository.fetchCipherOwnershipOptions = [.organization(id: "1", name: "OrgTest")]
        vaultRepository.fetchCollectionsResult = .success(collections)

        await subject.perform(.fetchCipherOptions)

        XCTAssertEqual(subject.state.allUserCollections, collections)
        XCTAssertEqual(subject.state.ownershipOptions, [.organization(id: "1", name: "OrgTest")])
        XCTAssertEqual(subject.state.collectionIds, ["2"])
    }

    /// `perform(_:)` with `.fetchCipherOptions` fetches the ownership options for a cipher from the repository
    /// and doesn't select the default user collection when there isn't any on adding mode.
    @MainActor
    func test_perform_fetchCipherOptions_defaultUserCollectionNotFound() async {
        let collections: [CollectionView] = [
            .fixture(id: "1", name: "Design", organizationId: "1", type: .sharedCollection),
            .fixture(id: "2", name: "Engineering", organizationId: "1", type: .sharedCollection),
        ]

        policyService.organizationsApplyingPolicyToUserResult[.personalOwnership] = ["1"]
        vaultRepository.fetchCipherOwnershipOptions = [.organization(id: "1", name: "OrgTest")]
        vaultRepository.fetchCollectionsResult = .success(collections)

        await subject.perform(.fetchCipherOptions)

        XCTAssertEqual(subject.state.allUserCollections, collections)
        XCTAssertEqual(subject.state.ownershipOptions, [.organization(id: "1", name: "OrgTest")])
        XCTAssertEqual(subject.state.collectionIds, [])
    }

    /// `perform(_:)` with `.fetchCipherOptions` fetches the ownership options for a cipher from the repository
    /// and doesn't select the default user collection when personal ownership policy is disabled.
    @MainActor
    func test_perform_fetchCipherOptions_defaultUserCollectionPersonalOwnershipDisabled() async {
        let collections: [CollectionView] = [
            .fixture(id: "1", name: "Design", organizationId: "1", type: .defaultUserCollection),
            .fixture(id: "2", name: "Engineering", organizationId: "1", type: .sharedCollection),
        ]

        policyService.organizationsApplyingPolicyToUserResult[.personalOwnership] = []
        vaultRepository.fetchCipherOwnershipOptions = [.organization(id: "1", name: "OrgTest")]
        vaultRepository.fetchCollectionsResult = .success(collections)

        await subject.perform(.fetchCipherOptions)

        XCTAssertEqual(subject.state.allUserCollections, collections)
        XCTAssertEqual(subject.state.ownershipOptions, [.organization(id: "1", name: "OrgTest")])
        XCTAssertEqual(subject.state.collectionIds, [])
    }

    /// `perform(_:)` with `.fetchCipherOptions` fetches the ownership options for a cipher from the repository
    /// and doesn't select the default user collection when it has `nil` ID.
    @MainActor
    func test_perform_fetchCipherOptions_defaultUserCollectionIDNil() async {
        let collections: [CollectionView] = [
            .fixture(id: nil, name: "Design", organizationId: "1", type: .defaultUserCollection),
            .fixture(id: "2", name: "Engineering", organizationId: "1"),
        ]

        policyService.organizationsApplyingPolicyToUserResult[.personalOwnership] = ["1"]
        vaultRepository.fetchCipherOwnershipOptions = [.organization(id: "1", name: "OrgTest")]
        vaultRepository.fetchCollectionsResult = .success(collections)

        await subject.perform(.fetchCipherOptions)

        XCTAssertEqual(subject.state.allUserCollections, collections)
        XCTAssertEqual(subject.state.ownershipOptions, [.organization(id: "1", name: "OrgTest")])
        XCTAssertEqual(subject.state.collectionIds, [])
    }

    /// `perform(_:)` with `.fetchCipherOptions` fetches the ownership options for a cipher from the repository
    /// and doesn't select the default user collection when it's editing a cipher instead of adding.
    @MainActor
    func test_perform_fetchCipherOptions_defaultUserCollectionEditing() async throws {
        subject.state = try XCTUnwrap(CipherItemState(
            existing: CipherView.fixture(),
            hasPremium: false,
        ))

        let collections: [CollectionView] = [
            .fixture(id: "1", name: "Design", organizationId: "1", type: .defaultUserCollection),
            .fixture(id: "2", name: "Engineering", organizationId: "1"),
        ]

        policyService.organizationsApplyingPolicyToUserResult[.personalOwnership] = ["1"]
        vaultRepository.fetchCipherOwnershipOptions = [.organization(id: "1", name: "OrgTest")]
        vaultRepository.fetchCollectionsResult = .success(collections)

        await subject.perform(.fetchCipherOptions)

        XCTAssertEqual(subject.state.allUserCollections, collections)
        XCTAssertEqual(subject.state.ownershipOptions, [.organization(id: "1", name: "OrgTest")])
        XCTAssertEqual(subject.state.collectionIds, [])
    }

    /// `perform(_:)` with `.fetchCipherOptions` skips saved defaults when cloning an item.
    @MainActor
    func test_perform_fetchCipherOptions_cloningSkipsDefaults() async {
        let org1 = CipherOwner.organization(id: "org-1", name: "Org 1")
        subject.state = CipherItemState(
            cloneItem: .fixture(collectionIds: [], organizationId: nil),
            hasPremium: false,
        )
        stateService.activeAccount = .fixture()
        defaultItemOwnershipStateService.getDefaultItemOrganizationIdReturnValue = "org-1"
        defaultItemOwnershipStateService.getDefaultItemCollectionIdReturnValue = "col-1"
        vaultRepository.fetchCipherOwnershipOptions = [.personal(displayName: "My vault"), org1]
        vaultRepository.fetchCollectionsResult = .success([
            .fixture(id: "col-1", name: "Engineering", organizationId: "org-1"),
        ])

        await subject.perform(.fetchCipherOptions)

        XCTAssertNil(subject.state.organizationId)
        XCTAssertEqual(subject.state.collectionIds, [])
    }

    /// `perform(_:)` with `.fetchCipherOptions` preserves contextual collection IDs without
    /// overriding them with the saved default collection.
    @MainActor
    func test_perform_fetchCipherOptions_contextualCollectionTakesPrecedence() async {
        let org1 = CipherOwner.organization(id: "org-1", name: "Org 1")
        subject.state = CipherItemState(collectionIds: ["col-context"], hasPremium: false, organizationId: "org-1")
        stateService.activeAccount = .fixture()
        defaultItemOwnershipStateService.getDefaultItemOrganizationIdReturnValue = "org-1"
        defaultItemOwnershipStateService.getDefaultItemCollectionIdReturnValue = "col-default"
        vaultRepository.fetchCipherOwnershipOptions = [.personal(displayName: "My vault"), org1]
        vaultRepository.fetchCollectionsResult = .success([
            .fixture(id: "col-context", name: "Context", organizationId: "org-1"),
            .fixture(id: "col-default", name: "Default", organizationId: "org-1"),
        ])

        await subject.perform(.fetchCipherOptions)

        XCTAssertEqual(subject.state.owner, org1)
        XCTAssertEqual(subject.state.collectionIds, ["col-context"])
    }

    /// `perform(_:)` with `.fetchCipherOptions` does not assign a default owner when contextual
    /// collection IDs are preset and `organizationId` is `nil`, preventing `owner.didSet` from
    /// clearing the contextual collections.
    @MainActor
    func test_perform_fetchCipherOptions_contextualCollectionsWithNilOrgDoesNotClearCollections() async {
        let org1 = CipherOwner.organization(id: "org-1", name: "Org 1")
        subject.state = CipherItemState(collectionIds: ["col-context"], hasPremium: false, organizationId: nil)
        stateService.activeAccount = .fixture()
        defaultItemOwnershipStateService.getDefaultItemOrganizationIdReturnValue = "org-1"
        vaultRepository.fetchCipherOwnershipOptions = [.personal(displayName: "My vault"), org1]
        vaultRepository.fetchCollectionsResult = .success([
            .fixture(id: "col-context", name: "Context", organizationId: "org-1"),
            .fixture(id: "col-other", name: "Other", organizationId: "org-1"),
        ])

        await subject.perform(.fetchCipherOptions)

        XCTAssertNil(subject.state.organizationId)
        XCTAssertEqual(subject.state.collectionIds, ["col-context"])
    }

    /// `perform(_:)` with `.fetchCipherOptions` keeps an explicit contextual organization instead
    /// of overriding it with the saved default organization.
    @MainActor
    func test_perform_fetchCipherOptions_contextualOrgTakesPrecedence() async {
        let org1 = CipherOwner.organization(id: "org-1", name: "Org 1")
        let org2 = CipherOwner.organization(id: "org-2", name: "Org 2")
        subject.state = CipherItemState(hasPremium: false, organizationId: "org-2")
        stateService.activeAccount = .fixture()
        defaultItemOwnershipStateService.getDefaultItemOrganizationIdReturnValue = "org-1"
        defaultItemOwnershipStateService.getDefaultItemCollectionIdReturnValue = "col-1"
        stateService.hasPerformedSyncAfterLogin["1"] = true
        vaultRepository.fetchCipherOwnershipOptions = [.personal(displayName: "My vault"), org1, org2]
        vaultRepository.fetchCollectionsResult = .success([
            .fixture(id: "col-1", name: "Org 1 Col", organizationId: "org-1"),
            .fixture(id: "col-2a", name: "Org 2 A", organizationId: "org-2"),
            .fixture(id: "col-2b", name: "Org 2 B", organizationId: "org-2"),
        ])

        await subject.perform(.fetchCipherOptions)

        XCTAssertEqual(subject.state.owner, org2)
        XCTAssertEqual(subject.state.collectionIds, [])
        XCTAssertFalse(defaultItemOwnershipStateService.setDefaultItemOrganizationIdCalled)
        XCTAssertFalse(defaultItemOwnershipStateService.setDefaultItemCollectionIdCalled)
    }

    /// `perform(_:)` with `.fetchCipherOptions` applies the saved default owner and collection in
    /// add mode, prioritizing the saved default collection over the policy's default user
    /// collection even after `owner.didSet` runs.
    @MainActor
    func test_perform_fetchCipherOptions_defaultOrgAndCollection() async {
        let org1 = CipherOwner.organization(id: "org-1", name: "Org 1")
        let org2 = CipherOwner.organization(id: "org-2", name: "Org 2")
        let collections: [CollectionView] = [
            .fixture(id: "col-default", name: "Default", organizationId: "org-1", type: .defaultUserCollection),
            .fixture(id: "col-shared", name: "Shared", organizationId: "org-1", type: .sharedCollection),
        ]
        stateService.activeAccount = .fixture()
        defaultItemOwnershipStateService.getDefaultItemOrganizationIdReturnValue = "org-1"
        defaultItemOwnershipStateService.getDefaultItemCollectionIdReturnValue = "col-shared"
        policyService.organizationsApplyingPolicyToUserResult[.personalOwnership] = ["org-1"]
        vaultRepository.fetchCipherOwnershipOptions = [org1, org2]
        vaultRepository.fetchCollectionsResult = .success(collections)

        await subject.perform(.fetchCipherOptions)

        XCTAssertEqual(subject.state.owner, org1)
        XCTAssertEqual(subject.state.organizationId, "org-1")
        XCTAssertEqual(subject.state.collectionIds, ["col-shared"])
    }

    /// `perform(_:)` with `.fetchCipherOptions` does not apply a saved collection when adding in a
    /// different contextual organization, even if a collection with the same ID exists there.
    @MainActor
    func test_perform_fetchCipherOptions_differentContextualOrgIgnoresSavedCollection() async {
        let org1 = CipherOwner.organization(id: "org-1", name: "Org 1")
        let org2 = CipherOwner.organization(id: "org-2", name: "Org 2")
        subject.state = CipherItemState(hasPremium: false, organizationId: "org-2")
        stateService.activeAccount = .fixture()
        defaultItemOwnershipStateService.getDefaultItemOrganizationIdReturnValue = "org-1"
        defaultItemOwnershipStateService.getDefaultItemCollectionIdReturnValue = "col-shared"
        stateService.hasPerformedSyncAfterLogin["1"] = true
        vaultRepository.fetchCipherOwnershipOptions = [.personal(displayName: "My vault"), org1, org2]
        vaultRepository.fetchCollectionsResult = .success([
            .fixture(id: "col-shared", name: "Org 2 Shared", organizationId: "org-2"),
            .fixture(id: "col-other", name: "Org 2 Other", organizationId: "org-2"),
        ])

        await subject.perform(.fetchCipherOptions)

        XCTAssertEqual(subject.state.owner, org2)
        XCTAssertEqual(subject.state.collectionIds, [])
        XCTAssertFalse(defaultItemOwnershipStateService.setDefaultItemOrganizationIdCalled)
        XCTAssertFalse(defaultItemOwnershipStateService.setDefaultItemCollectionIdCalled)
    }

    /// `perform(_:)` with `.fetchCipherOptions` applies default ownership only once per add
    /// session so re-running it after the user manually switches back to personal preserves the
    /// user's selection while still refreshing ownership options and collections.
    @MainActor
    func test_perform_fetchCipherOptions_doesNotReapplyDefaultsAfterManualOwnerChange() async {
        let personal = CipherOwner.personal(displayName: "My vault")
        let org1 = CipherOwner.organization(id: "org-1", name: "Org 1")
        let org2 = CipherOwner.organization(id: "org-2", name: "Org 2")
        let initialCollections: [CollectionView] = [
            .fixture(id: "col-1", name: "Org 1 Col", organizationId: "org-1"),
        ]
        let refreshedCollections: [CollectionView] = [
            .fixture(id: "col-1", name: "Org 1 Col", organizationId: "org-1"),
            .fixture(id: "col-2", name: "Org 2 Col", organizationId: "org-2"),
        ]
        stateService.activeAccount = .fixture()
        defaultItemOwnershipStateService.getDefaultItemOrganizationIdReturnValue = "org-1"
        defaultItemOwnershipStateService.getDefaultItemCollectionIdReturnValue = "col-1"
        vaultRepository.fetchCipherOwnershipOptions = [personal, org1]
        vaultRepository.fetchCollectionsResult = .success(initialCollections)

        await subject.perform(.fetchCipherOptions)

        XCTAssertEqual(subject.state.owner, org1)
        XCTAssertEqual(subject.state.organizationId, "org-1")
        XCTAssertEqual(subject.state.collectionIds, ["col-1"])

        subject.receive(.ownerChanged(personal))
        XCTAssertEqual(subject.state.owner, personal)
        XCTAssertNil(subject.state.organizationId)
        XCTAssertEqual(subject.state.collectionIds, [])

        vaultRepository.fetchCipherOwnershipOptions = [personal, org1, org2]
        vaultRepository.fetchCollectionsResult = .success(refreshedCollections)

        await subject.perform(.fetchCipherOptions)

        XCTAssertEqual(subject.state.owner, personal)
        XCTAssertNil(subject.state.organizationId)
        XCTAssertEqual(subject.state.collectionIds, [])
        XCTAssertEqual(subject.state.ownershipOptions, [personal, org1, org2])
        XCTAssertEqual(subject.state.allUserCollections, refreshedCollections)
    }

    /// `perform(_:)` with `.fetchCipherOptions` ignores saved defaults when editing an existing
    /// item and preserves the cipher's existing owner and collections.
    @MainActor
    func test_perform_fetchCipherOptions_editingIgnoresDefaults() async throws {
        let org1 = CipherOwner.organization(id: "org-1", name: "Org 1")
        let org2 = CipherOwner.organization(id: "org-2", name: "Org 2")
        subject.state = try XCTUnwrap(CipherItemState(
            existing: .fixture(collectionIds: ["col-2"], id: "cipher-1", organizationId: "org-2"),
            hasPremium: false,
        ))
        stateService.activeAccount = .fixture()
        defaultItemOwnershipStateService.getDefaultItemOrganizationIdReturnValue = "org-1"
        defaultItemOwnershipStateService.getDefaultItemCollectionIdReturnValue = "col-1"
        vaultRepository.fetchCipherOwnershipOptions = [.personal(displayName: "My vault"), org1, org2]
        vaultRepository.fetchCollectionsResult = .success([
            .fixture(id: "col-1", name: "Org 1 Col", organizationId: "org-1"),
            .fixture(id: "col-2", name: "Org 2 Col", organizationId: "org-2"),
        ])

        await subject.perform(.fetchCipherOptions)

        XCTAssertEqual(subject.state.owner, org2)
        XCTAssertEqual(subject.state.collectionIds, ["col-2"])
        XCTAssertFalse(defaultItemOwnershipStateService.setDefaultItemOrganizationIdCalled)
        XCTAssertFalse(defaultItemOwnershipStateService.setDefaultItemCollectionIdCalled)
    }

    /// `perform(_:)` with `.fetchCipherOptions` prefers a policy organization over a non-policy
    /// organization when personal ownership is disabled.
    @MainActor
    func test_perform_fetchCipherOptions_personalOwnershipDisabled_prefersPolicyOrg() async {
        let orgOther = CipherOwner.organization(id: "org-other", name: "Other Org")
        let orgPolicy = CipherOwner.organization(id: "org-policy", name: "Policy Org")
        stateService.activeAccount = .fixture()
        defaultItemOwnershipStateService.getDefaultItemOrganizationIdReturnValue = "org-other"
        policyService.organizationsApplyingPolicyToUserResult[.personalOwnership] = ["org-policy"]
        vaultRepository.fetchCipherOwnershipOptions = [orgOther, orgPolicy]
        vaultRepository.fetchCollectionsResult = .success([
            .fixture(id: "col-policy", name: "Policy Col", organizationId: "org-policy"),
        ])

        await subject.perform(.fetchCipherOptions)

        XCTAssertEqual(subject.state.owner, orgPolicy)
        XCTAssertEqual(subject.state.collectionIds, ["col-policy"])
        XCTAssertFalse(defaultItemOwnershipStateService.setDefaultItemOrganizationIdCalled)
    }

    /// `perform(_:)` with `.fetchCipherOptions` selects the single writable collection for the
    /// default organization when other collections are read-only.
    @MainActor
    func test_perform_fetchCipherOptions_singleWritableCollectionSelected() async {
        let org1 = CipherOwner.organization(id: "org-1", name: "Org 1")
        stateService.activeAccount = .fixture()
        defaultItemOwnershipStateService.getDefaultItemOrganizationIdReturnValue = "org-1"
        vaultRepository.fetchCipherOwnershipOptions = [.personal(displayName: "My vault"), org1]
        vaultRepository.fetchCollectionsResult = .success([
            .fixture(id: "col-readonly", name: "Read Only", organizationId: "org-1", readOnly: true),
            .fixture(id: "col-writable", name: "Writable", organizationId: "org-1", readOnly: false),
        ])

        await subject.perform(.fetchCipherOptions)

        XCTAssertEqual(subject.state.owner, org1)
        XCTAssertEqual(subject.state.collectionIds, ["col-writable"])
    }

    /// `perform(_:)` with `.fetchCipherOptions` resets a stale default collection only after sync
    /// has occurred and falls back to the policy's default user collection when applicable.
    @MainActor
    func test_perform_fetchCipherOptions_staleDefaultCollection_resetGuard() async {
        let org1 = CipherOwner.organization(id: "org-1", name: "Org 1")
        let collections: [CollectionView] = [
            .fixture(id: "col-default", name: "Default", organizationId: "org-1", type: .defaultUserCollection),
            .fixture(id: "col-other", name: "Other", organizationId: "org-1", type: .sharedCollection),
        ]
        stateService.activeAccount = .fixture()
        defaultItemOwnershipStateService.getDefaultItemOrganizationIdReturnValue = "org-1"
        defaultItemOwnershipStateService.getDefaultItemCollectionIdReturnValue = "col-stale"
        stateService.hasPerformedSyncAfterLogin["1"] = false
        policyService.organizationsApplyingPolicyToUserResult[.personalOwnership] = ["org-1"]
        vaultRepository.fetchCipherOwnershipOptions = [org1]
        vaultRepository.fetchCollectionsResult = .success(collections)

        await subject.perform(.fetchCipherOptions)

        XCTAssertEqual(subject.state.collectionIds, ["col-default"])
        XCTAssertFalse(defaultItemOwnershipStateService.setDefaultItemCollectionIdCalled)

        stateService.hasPerformedSyncAfterLogin["1"] = true
        setUpSubjectForAddLogin()

        await subject.perform(.fetchCipherOptions)

        XCTAssertEqual(subject.state.collectionIds, ["col-default"])
        XCTAssertFalse(defaultItemOwnershipStateService.setDefaultItemOrganizationIdCalled)
        XCTAssertTrue(defaultItemOwnershipStateService.setDefaultItemCollectionIdCalled)
        XCTAssertNil(defaultItemOwnershipStateService.setDefaultItemCollectionIdReceivedArguments?.collectionId)
    }

    /// `perform(_:)` with `.fetchCipherOptions` resets a stale default organization only after sync
    /// has occurred.
    @MainActor
    func test_perform_fetchCipherOptions_staleDefaultOrg_resetGuard() async {
        let org1 = CipherOwner.organization(id: "org-1", name: "Org 1")
        stateService.activeAccount = .fixture()
        defaultItemOwnershipStateService.getDefaultItemOrganizationIdReturnValue = "org-stale"
        defaultItemOwnershipStateService.getDefaultItemCollectionIdReturnValue = "col-stale"
        stateService.hasPerformedSyncAfterLogin["1"] = false
        vaultRepository.fetchCipherOwnershipOptions = [.personal(displayName: "My vault"), org1]
        vaultRepository.fetchCollectionsResult = .success([])

        await subject.perform(.fetchCipherOptions)

        XCTAssertNil(subject.state.organizationId)
        XCTAssertFalse(defaultItemOwnershipStateService.setDefaultItemOrganizationIdCalled)

        stateService.hasPerformedSyncAfterLogin["1"] = true
        setUpSubjectForAddLogin()

        await subject.perform(.fetchCipherOptions)

        XCTAssertNil(subject.state.organizationId)
        XCTAssertTrue(defaultItemOwnershipStateService.setDefaultItemOrganizationIdCalled)
        XCTAssertNil(defaultItemOwnershipStateService.setDefaultItemOrganizationIdReceivedArguments?.organizationId)
    }

    /// `perform(_:)` with `.savePressed` displays an alert if name field is invalid.
    @MainActor
    func test_perform_savePressed_invalidName() async throws {
        subject.state.name = "    "

        await subject.perform(.savePressed)

        let alert = try XCTUnwrap(coordinator.alertShown.first)
        XCTAssertEqual(
            alert,
            Alert.defaultAlert(
                title: Localizations.anErrorHasOccurred,
                message: Localizations.validationFieldRequired(Localizations.name),
                alertActions: [AlertAction(title: Localizations.ok, style: .default)],
            ),
        )
    }

    /// `perform(_:)` with `.savePressed` displays an alert if saving or updating fails.
    @MainActor
    func test_perform_savePressed_genericErrorAlert() async throws {
        subject.state.name = "vault item"
        struct EncryptError: Error, Equatable {}
        vaultRepository.addCipherResult = .failure(EncryptError())

        await subject.perform(.savePressed)

        XCTAssertEqual(coordinator.errorAlertsShown as? [EncryptError], [EncryptError()])
    }

    /// `perform(_:)` with `.savePressed` shows an error if an organization but no collections have been selected.
    @MainActor
    func test_perform_savePressed_noCollection() async throws {
        subject.state.name = "Organization Item"
        subject.state.owner = CipherOwner.organization(id: "123", name: "Organization")

        await subject.perform(.savePressed)

        let alert = try XCTUnwrap(coordinator.alertShown.first)
        XCTAssertEqual(
            alert,
            Alert.defaultAlert(
                title: Localizations.anErrorHasOccurred,
                message: Localizations.youMustSelectAtLeastOneSharedFolder,
            ),
        )
    }

    /// `perform(_:)` with `.savePressed` succeeds if an organization and collection have been selected.
    @MainActor
    func test_perform_savePressed_organizationAndCollection() async throws {
        vaultRepository.addCipherResult = .success(.fixture(id: "1"))
        subject.state.name = "Organization Item"
        subject.state.owner = CipherOwner.organization(id: "123", name: "Organization")
        subject.state.collectionIds = ["1"]

        await subject.perform(.savePressed)

        XCTAssertNotNil(vaultRepository.addCipherCiphers.first)
        var dismissAction: DismissAction?
        if case let .dismiss(onDismiss) = coordinator.routes.last {
            dismissAction = onDismiss
        }
        XCTAssertNotNil(dismissAction)
        dismissAction?.action()
        XCTAssertEqual(delegate.didFinishAddingItemId, "1")
        XCTAssertEqual(delegate.didFinishAddingItemType, .login)
    }

    /// `perform(_:)` with `.savePressed` displays an alert containing the message returned by the
    /// server if saving fails.
    @MainActor
    func test_perform_savePressed_serverErrorAlert() async throws {
        let response = HTTPResponse.failure(statusCode: 400, body: APITestData.bitwardenErrorMessage.data)
        let error = try ServerError.error(errorResponse: ErrorResponseModel(response: response))
        vaultRepository.addCipherResult = .failure(error)
        subject.state.name = "vault item"
        await subject.perform(.savePressed)

        XCTAssertEqual(coordinator.errorAlertsShown as? [ServerError], [error])
    }

    /// `perform(_:)` with `.savePressed` logs a `BitwardenError.generalError` when saving
    /// fails with a `ServerError.error` carrying the targeted cipher-encryption message,
    /// allowing it to reach Crashlytics despite `ServerError` being a `NonLoggableError`.
    @MainActor
    func test_perform_savePressed_serverError_logsGeneralError() async throws {
        let body = #"{"Message":"Cipher was not encrypted for the current user","Object":"error"}"#
        let response = HTTPResponse.failure(statusCode: 400, body: Data(body.utf8))
        let error = try ServerError.error(errorResponse: ErrorResponseModel(response: response))
        vaultRepository.addCipherResult = .failure(error)
        subject.state.name = "vault item"

        await subject.perform(.savePressed)

        XCTAssertEqual(errorReporter.errors.count, 1)
        let generalError = try XCTUnwrap(errorReporter.errors.last as? NSError)
        XCTAssertEqual(generalError.domain, "General Error: Save item failed")
    }

    /// `perform(_:)` with `.savePressed` does not wrap the error in a `BitwardenError.generalError`
    /// when a `ServerError.error` carries a message other than the targeted cipher-encryption
    /// message. The raw `ServerError` is still sent to the reporter via the generic catch-all log.
    @MainActor
    func test_perform_savePressed_serverError_otherMessage_doesNotLog() async throws {
        let response = HTTPResponse.failure(statusCode: 400, body: APITestData.bitwardenErrorMessage.data)
        let error = try ServerError.error(errorResponse: ErrorResponseModel(response: response))
        vaultRepository.addCipherResult = .failure(error)
        subject.state.name = "vault item"

        await subject.perform(.savePressed)

        XCTAssertEqual(errorReporter.errors.count, 1)
    }

    /// `perform(_:)` with `.savePressed` saves the item.
    @MainActor
    func test_perform_savePressed_secureNote() async throws {
        vaultRepository.addCipherResult = .success(.fixture(id: "1"))
        subject.state.type = .secureNote
        subject.state.name = "secureNote"

        await subject.perform(.savePressed)

        try XCTAssertEqual(
            XCTUnwrap(vaultRepository.addCipherCiphers.first).type,
            .secureNote,
        )

        try XCTAssertEqual(
            XCTUnwrap(vaultRepository.addCipherCiphers.first).name,
            "secureNote",
        )
        var dismissAction: DismissAction?
        if case let .dismiss(onDismiss) = coordinator.routes.last {
            dismissAction = onDismiss
        }
        XCTAssertNotNil(dismissAction)
        dismissAction?.action()
        XCTAssertEqual(delegate.didFinishAddingItemId, "1")
        XCTAssertEqual(delegate.didFinishAddingItemType, .secureNote)
        XCTAssertEqual(reviewPromptService.userActions, [.addedNewItem])
    }

    /// `perform(_:)` with `.savePressed` saves the item.
    @MainActor
    func test_perform_savePressed_card() async throws {
        vaultRepository.addCipherResult = .success(.fixture(id: "1"))
        subject.state.name = "vault item"
        subject.state.type = .card
        let expectedCardState = CardItemState(
            brand: .custom(.visa),
            cardholderName: "Jane Doe",
            cardNumber: "12345",
            cardSecurityCode: "123",
            expirationMonth: .custom(.apr),
            expirationYear: "1234",
        )
        subject.state.cardItemState = expectedCardState
        await subject.perform(.savePressed)

        try XCTAssertEqual(
            XCTUnwrap(vaultRepository.addCipherCiphers.first).creationDate.timeIntervalSince1970,
            Date().timeIntervalSince1970,
            accuracy: 1,
        )
        try XCTAssertEqual(
            XCTUnwrap(vaultRepository.addCipherCiphers.first).revisionDate.timeIntervalSince1970,
            Date().timeIntervalSince1970,
            accuracy: 1,
        )

        let added = try XCTUnwrap(vaultRepository.addCipherCiphers.first)
        XCTAssertNil(added.identity)
        XCTAssertNil(added.login)
        XCTAssertNil(added.secureNote)
        XCTAssertNil(added.sshKey)
        XCTAssertNotNil(added.card)
        XCTAssertEqual(added.cardItemState(), expectedCardState)
        let unwrappedState = try XCTUnwrap(subject.state as? CipherItemState)
        XCTAssertEqual(
            added,
            unwrappedState
                .newCipherView(
                    creationDate: vaultRepository.addCipherCiphers[0].creationDate,
                ),
        )
        var dismissAction: DismissAction?
        if case let .dismiss(onDismiss) = coordinator.routes.last {
            dismissAction = onDismiss
        }
        XCTAssertNotNil(dismissAction)
        dismissAction?.action()
        XCTAssertEqual(delegate.didFinishAddingItemId, "1")
        XCTAssertEqual(delegate.didFinishAddingItemType, .card)
        XCTAssertEqual(reviewPromptService.userActions, [.addedNewItem])
    }

    /// `perform(_:)` with `.savePressed` saves the item.
    @MainActor
    func test_perform_savePressed_login() async throws {
        vaultRepository.addCipherResult = .success(.fixture(id: "1"))
        subject.state.name = "vault item"
        await subject.perform(.savePressed)

        try XCTAssertEqual(
            XCTUnwrap(vaultRepository.addCipherCiphers.first).creationDate.timeIntervalSince1970,
            Date().timeIntervalSince1970,
            accuracy: 1,
        )
        try XCTAssertEqual(
            XCTUnwrap(vaultRepository.addCipherCiphers.first).revisionDate.timeIntervalSince1970,
            Date().timeIntervalSince1970,
            accuracy: 1,
        )

        XCTAssertEqual(
            vaultRepository.addCipherCiphers,
            [
                (subject.state as? CipherItemState)?
                    .newCipherView(creationDate: vaultRepository.addCipherCiphers[0].creationDate),
            ],
        )
        var loginDismissAction: DismissAction?
        if case let .dismiss(onDismiss) = coordinator.routes.last {
            loginDismissAction = onDismiss
        }
        XCTAssertNotNil(loginDismissAction)
        loginDismissAction?.action()
        XCTAssertEqual(delegate.didFinishAddingItemId, "1")
        XCTAssertEqual(delegate.didFinishAddingItemType, .login)
        XCTAssertEqual(reviewPromptService.userActions, [.addedNewItem])
    }

    /// `perform(_:)` with `.savePressed` when navigating to the view item screen on save replaces
    /// the add item screen with the new item's view screen instead of dismissing.
    @MainActor
    func test_perform_savePressed_navigatesToViewItemOnSave() async {
        setUpSubjectNavigatingToViewItemOnSave()
        vaultRepository.addCipherResult = .success(.fixture(id: "1"))
        subject.state.name = "vault item"
        subject.state.loginState.password = "password"

        await subject.perform(.savePressed)

        XCTAssertEqual(vaultRepository.addCipherCiphers.first?.login?.password, "password")
        XCTAssertEqual(coordinator.routes, [.viewItem(id: "1", toastTitle: Localizations.loginSaved)])
        XCTAssertFalse(delegate.itemAddedCalled)
        XCTAssertNil(delegate.didFinishAddingItemId)
        XCTAssertEqual(reviewPromptService.userActions, [.addedNewItem])
    }

    /// `perform(_:)` with `.savePressed` when navigating to the view item screen on save still
    /// completes the autofill request in the app extension save login flow.
    @MainActor
    func test_perform_savePressed_navigatesToViewItemOnSave_appExtension() async {
        setUpSubjectNavigatingToViewItemOnSave()
        appExtensionDelegate.isInAppExtensionSaveLoginFlow = true
        subject.state.loginState.password = "PASSWORD"
        subject.state.loginState.username = "user@bitwarden.com"
        subject.state.name = "Login from App Extension"

        await subject.perform(.savePressed)

        XCTAssertEqual(appExtensionDelegate.didCompleteAutofillRequestPassword, "PASSWORD")
        XCTAssertEqual(appExtensionDelegate.didCompleteAutofillRequestUsername, "user@bitwarden.com")
        XCTAssertTrue(coordinator.routes.isEmpty)
    }

    /// `perform(_:)` with `.savePressed` saves the item for `.sshKey`.
    @MainActor
    func test_perform_savePressed_sshKey() async throws {
        vaultRepository.addCipherResult = .success(.fixture(id: "1"))
        subject.state.name = "vault item"
        subject.state.type = .sshKey
        let expectedSSHKeyItemState = SSHKeyItemState(
            canViewPrivateKey: true,
            isPrivateKeyVisible: false,
            privateKey: "privateKey",
            publicKey: "publicKey",
            keyFingerprint: "fingerprint",
        )
        subject.state.sshKeyState = expectedSSHKeyItemState
        await subject.perform(.savePressed)

        try XCTAssertEqual(
            XCTUnwrap(vaultRepository.addCipherCiphers.first).creationDate.timeIntervalSince1970,
            Date().timeIntervalSince1970,
            accuracy: 1,
        )
        try XCTAssertEqual(
            XCTUnwrap(vaultRepository.addCipherCiphers.first).revisionDate.timeIntervalSince1970,
            Date().timeIntervalSince1970,
            accuracy: 1,
        )

        let added = try XCTUnwrap(vaultRepository.addCipherCiphers.first)
        XCTAssertNil(added.identity)
        XCTAssertNil(added.login)
        XCTAssertNil(added.secureNote)
        XCTAssertNotNil(added.sshKey)
        XCTAssertNil(added.card)
        XCTAssertEqual(added.sshKeyItemState(), expectedSSHKeyItemState)
        let unwrappedState = try XCTUnwrap(subject.state as? CipherItemState)
        XCTAssertEqual(
            added,
            unwrappedState
                .newCipherView(
                    creationDate: vaultRepository.addCipherCiphers[0].creationDate,
                ),
        )
        var sshKeyDismissAction: DismissAction?
        if case let .dismiss(onDismiss) = coordinator.routes.last {
            sshKeyDismissAction = onDismiss
        }
        XCTAssertNotNil(sshKeyDismissAction)
        sshKeyDismissAction?.action()
        XCTAssertEqual(delegate.didFinishAddingItemId, "1")
        XCTAssertEqual(delegate.didFinishAddingItemType, .sshKey)
        XCTAssertEqual(reviewPromptService.userActions, [.addedNewItem])
    }

    /// `perform(_:)` with `.savePressed` in the app extension completes the autofill request if a
    /// username and password was entered.
    @MainActor
    func test_perform_savePressed_appExtension() async {
        appExtensionDelegate.isInAppExtensionSaveLoginFlow = true
        subject.state.loginState.password = "PASSWORD"
        subject.state.loginState.username = "user@bitwarden.com"
        subject.state.name = "Login from App Extension"

        await subject.perform(.savePressed)

        XCTAssertFalse(vaultRepository.addCipherCiphers.isEmpty)

        XCTAssertEqual(appExtensionDelegate.didCompleteAutofillRequestPassword, "PASSWORD")
        XCTAssertEqual(appExtensionDelegate.didCompleteAutofillRequestUsername, "user@bitwarden.com")
        XCTAssertEqual(reviewPromptService.userActions, [.addedNewItem])
    }

    /// `perform(_:)` with `.savePressed` in the app extension cancels the autofill extension if no
    /// username or password was entered.
    @MainActor
    func test_perform_savePressed_appExtension_cancel() async {
        appExtensionDelegate.isInAppExtensionSaveLoginFlow = true
        subject.state.name = "Login from App Extension"

        await subject.perform(.savePressed)

        XCTAssertFalse(vaultRepository.addCipherCiphers.isEmpty)

        XCTAssertTrue(appExtensionDelegate.didCancelCalled)
    }

    /// `perform(_:)` with `.savePressed` forwards errors to the error reporter.
    @MainActor
    func test_perform_savePressed_error() async {
        subject.state.name = "vault item"
        struct EncryptError: Error, Equatable {}
        vaultRepository.addCipherResult = .failure(EncryptError())
        await subject.perform(.savePressed)

        XCTAssertEqual(errorReporter.errors.first as? EncryptError, EncryptError())
        XCTAssertTrue(reviewPromptService.userActions.isEmpty)
    }

    /// `perform(_:)` with `.savePressed` notifies the delegate that the item was added and
    /// doesn't dismiss the view if it returns `false`.
    @MainActor
    func test_perform_savePressed_new_shouldNotDismiss() async throws {
        delegate.itemAddedShouldDismiss = false
        subject.state.name = "Bitwarden"

        await subject.perform(.savePressed)

        XCTAssertTrue(delegate.itemAddedCalled)
        XCTAssertTrue(coordinator.routes.isEmpty)
    }

    /// `perform(_:)` with `.savePressed` notifies the delegate of the type of the item that was
    /// added, so it can decide whether to dismiss.
    @MainActor
    func test_perform_savePressed_new_notifiesDelegateItemAdded() async throws {
        subject.state.type = .driversLicense
        subject.state.name = "Bitwarden"

        await subject.perform(.savePressed)

        XCTAssertEqual(delegate.itemAddedType, .driversLicense)
        XCTAssertFalse(delegate.itemDismissedCalled)
    }

    /// `perform(_:)` with `.savePressed` forwards errors to the error reporter.
    @MainActor
    func test_perform_savePressed_existing_error() async throws {
        let cipher = CipherView.fixture(id: "123")
        let maybeCipherState = CipherItemState(
            existing: cipher,
            hasPremium: true,
        )
        let cipherState = try XCTUnwrap(maybeCipherState)
        struct EncryptError: Error, Equatable {}
        vaultRepository.updateCipherResult = .failure(EncryptError())

        subject.state = cipherState.addEditState
        subject.state.name = "vault item"
        await subject.perform(.savePressed)

        XCTAssertEqual(errorReporter.errors.first as? EncryptError, EncryptError())
        XCTAssertTrue(reviewPromptService.userActions.isEmpty)
    }

    /// `perform(_:)` with `.savePressed` notifies the delegate of the type of the item that was
    /// updated, so that a confirmation toast can be shown.
    @MainActor
    func test_perform_savePressed_existing_notifiesDelegateItemUpdated() async throws {
        subject.state = try XCTUnwrap(
            CipherItemState(existing: .fixture(type: .identity), hasPremium: true),
        ).addEditState
        subject.state.name = "vault item"
        vaultRepository.updateCipherResult = .success(())

        await subject.perform(.savePressed)

        XCTAssertEqual(delegate.itemUpdatedType, .identity)
        XCTAssertFalse(delegate.itemDismissedCalled)
    }

    /// `perform(_:)` with `.savePressed` notifies the delegate that the item was updated and
    /// doesn't dismiss the view if it returns `false`.
    @MainActor
    func test_perform_savePressed_existing_shouldNotDismiss() async throws {
        delegate.itemUpdatedShouldDismiss = false
        subject.state = try XCTUnwrap(CipherItemState(existing: .fixture(), hasPremium: true))

        await subject.perform(.savePressed)

        XCTAssertTrue(delegate.itemUpdatedCalled)
        XCTAssertTrue(coordinator.routes.isEmpty)
    }

    /// `perform(_:)` with `.savePressed` saves the item.
    @MainActor
    func test_perform_savePressed_existing_success() async throws {
        let cipher = CipherView.fixture(id: "123")
        let maybeCipherState = CipherItemState(
            existing: cipher,
            hasPremium: true,
        )
        let cipherState = try XCTUnwrap(maybeCipherState)
        vaultRepository.updateCipherResult = .success(())

        subject.state = cipherState.addEditState
        subject.state.name = "vault item"
        await subject.perform(.savePressed)

        try XCTAssertEqual(
            XCTUnwrap(vaultRepository.updateCipherCiphers.first).creationDate.timeIntervalSince1970,
            cipher.creationDate.timeIntervalSince1970,
            accuracy: 1,
        )
        try XCTAssertEqual(
            XCTUnwrap(vaultRepository.updateCipherCiphers.first).revisionDate.timeIntervalSince1970,
            cipher.revisionDate.timeIntervalSince1970,
            accuracy: 1,
        )

        XCTAssertEqual(
            vaultRepository.updateCipherCiphers,
            [
                cipher.updatedView(with: subject.state),
            ],
        )
        XCTAssertEqual(coordinator.routes.last, .dismiss())
        XCTAssertTrue(reviewPromptService.userActions.isEmpty)
    }

    /// `perform(_:)` with `.scanCardButtonTapped` when camera access is authorized presents the
    /// card scanner sheet.
    @MainActor
    func test_perform_scanCardButtonTapped_cameraAuthorizationAuthorized() async {
        cameraService.cameraAuthorizationStatus = .authorized

        await subject.perform(.scanCardButtonTapped)

        XCTAssertTrue(subject.state.cardItemState.isCardScannerPresented)
        XCTAssertTrue(coordinator.alertShown.isEmpty)
    }

    /// `perform(_:)` with `.scanCardButtonTapped` when camera access is denied shows the
    /// camera-permission-required alert instead of opening the scanner.
    @MainActor
    func test_perform_scanCardButtonTapped_cameraAuthorizationDenied() async throws {
        cameraService.cameraAuthorizationStatus = .denied

        await subject.perform(.scanCardButtonTapped)

        XCTAssertFalse(subject.state.cardItemState.isCardScannerPresented)
        let alert = try XCTUnwrap(coordinator.alertShown.last)
        XCTAssertEqual(alert.title, Localizations.camera)
        XCTAssertEqual(alert.message, Localizations.enableCameraPermissionInSettingsToScanYourCard)
        XCTAssertEqual(alert.alertActions.count, 2)
        XCTAssertEqual(alert.alertActions[0].title, Localizations.settings)
        XCTAssertEqual(alert.alertActions[1].title, Localizations.cancel)
    }

    /// `perform(_:)` with `.scanCardButtonTapped` when camera access is restricted shows the
    /// camera-permission-required alert instead of opening the scanner.
    @MainActor
    func test_perform_scanCardButtonTapped_cameraAuthorizationRestricted() async throws {
        cameraService.cameraAuthorizationStatus = .restricted

        await subject.perform(.scanCardButtonTapped)

        XCTAssertFalse(subject.state.cardItemState.isCardScannerPresented)
        let alert = try XCTUnwrap(coordinator.alertShown.last)
        XCTAssertEqual(alert.title, Localizations.camera)
        XCTAssertEqual(alert.message, Localizations.enableCameraPermissionInSettingsToScanYourCard)
        XCTAssertEqual(alert.alertActions.count, 2)
        XCTAssertEqual(alert.alertActions[0].title, Localizations.settings)
        XCTAssertEqual(alert.alertActions[1].title, Localizations.cancel)
    }

    /// `perform(_:)` with `.scanCardButtonTapped` when camera access is not yet determined and
    /// the user allows it presents the card scanner sheet.
    @MainActor
    func test_perform_scanCardButtonTapped_cameraAuthorizationNotDetermined_authorized() async {
        cameraService.cameraAuthorizationStatus = .authorized

        await subject.perform(.scanCardButtonTapped)

        XCTAssertTrue(subject.state.cardItemState.isCardScannerPresented)
        XCTAssertTrue(coordinator.alertShown.isEmpty)
    }

    /// `perform(_:)` with `.scanCardButtonTapped` when camera access is not yet determined and
    /// the user denies it shows the camera-permission-required alert.
    @MainActor
    func test_perform_scanCardButtonTapped_cameraAuthorizationNotDetermined_denied() async throws {
        cameraService.cameraAuthorizationStatus = .denied

        await subject.perform(.scanCardButtonTapped)

        XCTAssertFalse(subject.state.cardItemState.isCardScannerPresented)
        let alert = try XCTUnwrap(coordinator.alertShown.last)
        XCTAssertEqual(alert.title, Localizations.camera)
        XCTAssertEqual(alert.message, Localizations.enableCameraPermissionInSettingsToScanYourCard)
    }

    /// `perform(_:)` with `.setupTotpPressed` with camera authorization authorized navigates to the
    /// `.setupTotpCamera` route.
    @MainActor
    func test_perform_setupTotpPressed_cameraAuthorizationAuthorized() async {
        cameraService.cameraAuthorizationStatus = .authorized
        await subject.perform(.setupTotpPressed)

        XCTAssertEqual(coordinator.events.last, .showScanCode)
    }

    /// `perform(_:)` with `.setupTotpPressed` with camera authorization denied navigates to the
    /// `.setupTotpManual` route.
    @MainActor
    func test_perform_setupTotpPressed_cameraAuthorizationDenied() async {
        cameraService.cameraAuthorizationStatus = .denied
        await subject.perform(.setupTotpPressed)

        XCTAssertEqual(coordinator.routes.last, .setupTotpManual)
    }

    /// `perform(_:)` with `.setupTotpPressed` with camera authorization restricted navigates to the
    /// `.setupTotpManual` route.
    @MainActor
    func test_perform_setupTotpPressed_cameraAuthorizationRestricted() async {
        cameraService.cameraAuthorizationStatus = .restricted
        await subject.perform(.setupTotpPressed)

        XCTAssertEqual(coordinator.routes.last, .setupTotpManual)
    }

    /// `perform(_:)` with `.setupTotpPressed` when in the app extension navigates to the
    /// `.setupTotpManual` route.
    @MainActor
    func test_perform_setupTotpPressed_extension() async {
        appExtensionDelegate.isInAppExtension = true
        await subject.perform(.setupTotpPressed)

        XCTAssertEqual(coordinator.routes.last, .setupTotpManual)
    }

    /// `perform(_:)` with `.showLearnNewLoginGuidedTour` sets `showLearnNewLoginActionCard` to `false`.
    @MainActor
    func test_perform_showLearnNewLoginGuidedTour() async {
        subject.state.isLearnNewLoginActionCardEligible = true
        await subject.perform(.showLearnNewLoginGuidedTour)
        XCTAssertFalse(subject.state.isLearnNewLoginActionCardEligible)
        XCTAssertEqual(stateService.learnNewLoginActionCardStatus, .complete)
        XCTAssertTrue(subject.state.guidedTourViewState.showGuidedTour)
    }

    /// `perform(_:)` with `.streamFolders` updates the state's list of folders whenever it changes.
    @MainActor
    func test_perform_streamFolders() {
        let task = Task {
            await subject.perform(.streamFolders)
        }
        defer { task.cancel() }

        let folders: [FolderView] = [
            .fixture(id: "1", name: "Social"),
            .fixture(id: "2", name: "Work"),
        ]
        settingsRepository.foldersListSubject.send(folders)

        waitFor(!subject.state.folders.isEmpty)

        XCTAssertEqual(
            subject.state.folders,
            [.default] + folders.map { .custom($0) },
        )
    }

    /// `perform(_:)` with `.streamFolders` logs an error if getting the list of folders fails.
    @MainActor
    func test_perform_streamLastSyncTime_error() async {
        settingsRepository.foldersListError = StateServiceError.noActiveAccount

        await subject.perform(.streamFolders)

        XCTAssertEqual(errorReporter.errors as? [StateServiceError], [.noActiveAccount])
    }

    /// `perform(_:)` with `.streamCipherDetails` updates the state if any updates to the cipher occur.
    @MainActor
    func test_perform_streamCipherDetails() async throws {
        subject.state = try XCTUnwrap(CipherItemState(existing: .fixture(id: "1"), hasPremium: false))

        let task = Task {
            await subject.perform(.streamCipherDetails)
        }
        defer { task.cancel() }

        let updatedCipher = CipherView.fixture(name: "Updated name")

        var updatedState = try XCTUnwrap(subject.state as? CipherItemState)
        updatedState.update(from: updatedCipher)

        vaultRepository.cipherDetailsSubject.send(updatedCipher)
        try await waitForAsync { self.subject.state.name == "Updated name" }

        try XCTAssertEqual(XCTUnwrap(subject.state as? CipherItemState), updatedState)
    }

    /// `perform(_:)` with `.streamCipherDetails` preserves the card scanner's state when an update
    /// to the cipher occurs, so the scan card button remains visible while editing a card.
    @MainActor
    func test_perform_streamCipherDetails_cardScannerState() async throws {
        subject.state = try XCTUnwrap(
            CipherItemState(existing: .fixture(card: .fixture(), id: "1", type: .card), hasPremium: false),
        )
        subject.state.cardItemState.cardScannerEnabled = true
        subject.state.cardItemState.isCardScannerPresented = true

        let task = Task {
            await subject.perform(.streamCipherDetails)
        }
        defer { task.cancel() }

        vaultRepository.cipherDetailsSubject.send(
            .fixture(card: .fixture(), id: "1", name: "Updated name", type: .card),
        )
        try await waitForAsync { self.subject.state.name == "Updated name" }

        XCTAssertTrue(subject.state.cardItemState.cardScannerEnabled)
        XCTAssertTrue(subject.state.cardItemState.isCardScannerPresented)
    }

    /// `perform(_:)` with `.streamCipherDetails` logs an error if getting updates for the cipher fails.
    @MainActor
    func test_perform_streamCipherDetails_error() async throws {
        subject.state = try XCTUnwrap(CipherItemState(existing: .fixture(id: "1"), hasPremium: false))

        let task = Task {
            await subject.perform(.streamCipherDetails)
        }
        defer { task.cancel() }

        vaultRepository.cipherDetailsSubject.send(completion: .failure(BitwardenTestError.example))
        try await waitForAsync { !self.errorReporter.errors.isEmpty }

        XCTAssertEqual(coordinator.errorAlertsShown as? [BitwardenTestError], [.example])
        XCTAssertEqual(errorReporter.errors as? [BitwardenTestError], [.example])
    }

    /// `perform(_:)` with `.streamCipherDetails` preserves the in-memory TOTP state
    /// when a vault sync update arrives.
    @MainActor
    func test_perform_streamCipherDetails_TOTPState() async throws {
        let totpKey = "JBSWY3DPEHPK3PXP"
        subject.state = try XCTUnwrap(
            CipherItemState(
                existing: .fixture(id: "1", login: .fixture(totp: totpKey), type: .login),
                hasPremium: false,
            ),
        )
        subject.state.loginState.totpState = LoginTOTPState(totpKey)

        let task = Task {
            await subject.perform(.streamCipherDetails)
        }
        defer { task.cancel() }

        let updatedCipher = CipherView.fixture(
            id: "1",
            login: .fixture(password: "updated-password", totp: nil),
            name: "Updated Name",
            type: .login,
        )
        vaultRepository.cipherDetailsSubject.send(updatedCipher)
        try await waitForAsync { self.subject.state.name == "Updated Name" }

        XCTAssertEqual(subject.state.loginState.totpState, LoginTOTPState(totpKey))
    }

    /// `perform(_:)` with `.streamCipherDetails` applies an incoming TOTP key from sync when the
    /// current TOTP state is `.none`, ensuring a key added on another client is not discarded.
    @MainActor
    func test_perform_streamCipherDetails_TOTPState_notPreservedWhenNone() async throws {
        subject.state = try XCTUnwrap(
            CipherItemState(
                existing: .fixture(id: "1", login: .fixture(totp: nil), type: .login),
                hasPremium: false,
            ),
        )
        XCTAssertEqual(subject.state.loginState.totpState, .none)

        let task = Task {
            await subject.perform(.streamCipherDetails)
        }
        defer { task.cancel() }

        let newTotpKey = "JBSWY3DPEHPK3PXP"
        let updatedCipher = CipherView.fixture(
            id: "1",
            login: .fixture(totp: newTotpKey),
            name: "Updated Name",
            type: .login,
        )
        vaultRepository.cipherDetailsSubject.send(updatedCipher)
        try await waitForAsync { self.subject.state.name == "Updated Name" }

        XCTAssertEqual(subject.state.loginState.totpState, LoginTOTPState(newTotpKey))
    }

    /// `perform(_:)` with `.unarchivePressed` calls the vault item action helper to unarchive the item.
    @MainActor
    func test_perform_unarchivePressed() async {
        subject.state = CipherItemState(
            existing: .loginFixture(archivedDate: .now, id: "123"),
            hasPremium: false,
        )!

        await subject.perform(.unarchivePressed)

        XCTAssertEqual(vaultItemActionHelper.unarchiveCalled, true)
        XCTAssertEqual(vaultItemActionHelper.unarchiveReceivedArguments?.cipher.id, "123")
    }

    /// `perform(_:)` with `.unarchivePressed` handles completion.
    @MainActor
    func test_perform_unarchivePressed_withCompletion() async {
        subject.state = CipherItemState(
            existing: .loginFixture(archivedDate: .now, id: "123"),
            hasPremium: false,
        )!

        await subject.perform(.unarchivePressed)

        XCTAssertEqual(vaultItemActionHelper.unarchiveCalled, true)
        XCTAssertNotNil(vaultItemActionHelper.unarchiveReceivedArguments?.completionHandler)

        vaultItemActionHelper.unarchiveReceivedArguments?.completionHandler()

        var dismissAction: DismissAction?
        if case let .dismiss(onDismiss) = coordinator.routes.last {
            dismissAction = onDismiss
        }
        XCTAssertNotNil(dismissAction)
        dismissAction?.action()
        XCTAssertTrue(delegate.itemUnarchivedCalled)
    }

    /// `receive(_:)` with `.addFolder` navigates to the add folder view.
    @MainActor
    func test_receive_addFolder() {
        subject.receive(.addFolder)
        XCTAssertEqual(coordinator.routes, [.addFolder])
    }

    /// `receive(_:)` with `authKeyVisibilityTapped` updates the value in the state.
    @MainActor
    func test_receive_authKeyVisibilityTapped() {
        subject.state.loginState.isAuthKeyVisible = false
        subject.receive(.authKeyVisibilityTapped(true))

        XCTAssertTrue(subject.state.loginState.isAuthKeyVisible)
    }

    /// `receive(_:)` with `.backTapped` updates the guided tour state to the previous step.
    @MainActor
    func test_receive_backTapped() {
        subject.state.guidedTourViewState.currentIndex = 2

        subject.receive(.guidedTourViewAction(.backTapped))
        XCTAssertEqual(subject.state.guidedTourViewState.currentIndex, 1)
        XCTAssertEqual(subject.state.guidedTourViewState.currentStepState, .loginStep2)

        subject.receive(.guidedTourViewAction(.backTapped))
        XCTAssertEqual(subject.state.guidedTourViewState.currentIndex, 0)
        XCTAssertEqual(subject.state.guidedTourViewState.currentStepState, .loginStep1)
    }

    /// `receive(_:)` with `.cardFieldChanged(.brandChanged)` with a value updates the state correctly.
    @MainActor
    func test_receive_cardFieldChanged_cardholderNameChanged_withValidValue() {
        subject.state.cardItemState.brand = .default
        subject.receive(.cardFieldChanged(.brandChanged(.custom(.visa))))
        XCTAssertEqual(subject.state.cardItemState.brand, .custom(.visa))
    }

    /// `receive(_:)` with `.cardFieldChanged(.brandChanged)` with a value updates the state correctly.
    @MainActor
    func test_receive_cardFieldChanged_cardholderNameChanged_withoutValidValue() {
        subject.state.cardItemState.brand = .custom(.visa)
        subject.receive(.cardFieldChanged(.brandChanged(.default)))
        XCTAssertEqual(subject.state.cardItemState.brand, .default)
    }

    /// `receive(_:)` with `.cardFieldChanged(.cardholderNameChanged)` with a value updates the state correctly.
    @MainActor
    func test_receive_cardFieldChanged_cardholderNameChanged() {
        subject.state.cardItemState.cardholderName = "James"
        subject.receive(.cardFieldChanged(.cardholderNameChanged("Jane")))
        XCTAssertEqual(subject.state.cardItemState.cardholderName, "Jane")
    }

    /// `receive(_:)` with `.cardFieldChanged(.cardNumberChanged)` with a value updates the state correctly.
    @MainActor
    func test_receive_cardFieldChanged_cardNumberChanged() {
        subject.state.cardItemState.cardNumber = "123"
        subject.receive(.cardFieldChanged(.cardNumberChanged("12345")))
        XCTAssertEqual(subject.state.cardItemState.cardNumber, "12345")
    }

    /// `receive(_:)` with `.cardFieldChanged(.cardNumberChanged)` strips spaces from the formatted
    /// display value before storing, keeping `cardNumber` as digits only.
    @MainActor
    func test_receive_cardFieldChanged_cardNumberChanged_stripsSpaces() {
        subject.receive(.cardFieldChanged(.cardNumberChanged("4111 1111 1111 1111")))
        XCTAssertEqual(subject.state.cardItemState.cardNumber, "4111111111111111")
    }

    /// `receive(_:)` with `.cardFieldChanged(.cardNumberChanged)` strips spaces from a partial
    /// formatted number correctly.
    @MainActor
    func test_receive_cardFieldChanged_cardNumberChanged_stripsSpacesPartial() {
        subject.receive(.cardFieldChanged(.cardNumberChanged("4111 11")))
        XCTAssertEqual(subject.state.cardItemState.cardNumber, "411111")
    }

    /// `receive(_:)` with `.cardFieldChanged(.cardSecurityCodeChanged)` with a value updates the state correctly.
    @MainActor
    func test_receive_cardFieldChanged_cardSecurityCodeChanged() {
        subject.state.cardItemState.cardSecurityCode = "123"
        subject.receive(.cardFieldChanged(.cardSecurityCodeChanged("456")))
        XCTAssertEqual(subject.state.cardItemState.cardSecurityCode, "456")
    }

    /// `receive(_:)` with `.cardFieldChanged(.expirationMonthChanged)` with a value updates the state correctly.
    @MainActor
    func test_receive_cardFieldChanged_expirationMonthChanged_withValidValue() {
        subject.state.cardItemState.brand = .default
        subject.receive(.cardFieldChanged(.expirationMonthChanged(.custom(.jul))))
        XCTAssertEqual(subject.state.cardItemState.expirationMonth, .custom(.jul))
    }

    /// `receive(_:)` with `.cardFieldChanged(.brandChanged)` with a value updates the state correctly.
    @MainActor
    func test_receive_cardFieldChanged_expirationMonthChanged_withoutValidValue() {
        subject.state.cardItemState.expirationMonth = .custom(.jul)
        subject.receive(.cardFieldChanged(.expirationMonthChanged(.default)))
        XCTAssertEqual(subject.state.cardItemState.expirationMonth, .default)
    }

    /// `receive(_:)` with `.cardFieldChanged(.expirationYearChanged)` with a value updates the state correctly.
    @MainActor
    func test_receive_cardFieldChanged_expirationYearChanged() {
        subject.state.cardItemState.expirationYear = "2009"
        subject.receive(.cardFieldChanged(.expirationYearChanged("2029")))
        XCTAssertEqual(subject.state.cardItemState.expirationYear, "2029")
    }

    /// `receive(_:)` with `.driversLicenseFieldChanged(.firstNameChanged)` updates the state correctly.
    @MainActor
    func test_receive_driversLicenseFieldChanged_firstNameChanged() {
        subject.state.driversLicenseItemState.firstName = "Bit"
        subject.receive(.driversLicenseFieldChanged(.firstNameChanged("Warden")))
        XCTAssertEqual(subject.state.driversLicenseItemState.firstName, "Warden")
    }

    /// `receive(_:)` with `.driversLicenseFieldChanged(.middleNameChanged)` updates the state correctly.
    @MainActor
    func test_receive_driversLicenseFieldChanged_middleNameChanged() {
        subject.state.driversLicenseItemState.middleName = "A"
        subject.receive(.driversLicenseFieldChanged(.middleNameChanged("W")))
        XCTAssertEqual(subject.state.driversLicenseItemState.middleName, "W")
    }

    /// `receive(_:)` with `.driversLicenseFieldChanged(.lastNameChanged)` updates the state correctly.
    @MainActor
    func test_receive_driversLicenseFieldChanged_lastNameChanged() {
        subject.state.driversLicenseItemState.lastName = "Doe"
        subject.receive(.driversLicenseFieldChanged(.lastNameChanged("Warden")))
        XCTAssertEqual(subject.state.driversLicenseItemState.lastName, "Warden")
    }

    /// `receive(_:)` with `.driversLicenseFieldChanged(.licenseNumberChanged)` updates the state correctly.
    @MainActor
    func test_receive_driversLicenseFieldChanged_licenseNumberChanged() {
        subject.state.driversLicenseItemState.licenseNumber = "111"
        subject.receive(.driversLicenseFieldChanged(.licenseNumberChanged("D1234567")))
        XCTAssertEqual(subject.state.driversLicenseItemState.licenseNumber, "D1234567")
    }

    /// `receive(_:)` with `.driversLicenseFieldChanged(.issuingCountryChanged)` updates the state correctly.
    @MainActor
    func test_receive_driversLicenseFieldChanged_issuingCountryChanged() {
        subject.state.driversLicenseItemState.issuingCountry = "Canada"
        subject.receive(.driversLicenseFieldChanged(.issuingCountryChanged("United States")))
        XCTAssertEqual(subject.state.driversLicenseItemState.issuingCountry, "United States")
    }

    /// `receive(_:)` with `.driversLicenseFieldChanged(.issuingStateChanged)` updates the state correctly.
    @MainActor
    func test_receive_driversLicenseFieldChanged_issuingStateChanged() {
        subject.state.driversLicenseItemState.issuingState = "Nevada"
        subject.receive(.driversLicenseFieldChanged(.issuingStateChanged("California")))
        XCTAssertEqual(subject.state.driversLicenseItemState.issuingState, "California")
    }

    /// `receive(_:)` with `.driversLicenseFieldChanged(.issuingAuthorityChanged)` updates the state correctly.
    @MainActor
    func test_receive_driversLicenseFieldChanged_issuingAuthorityChanged() {
        subject.state.driversLicenseItemState.issuingAuthority = "RMV"
        subject.receive(.driversLicenseFieldChanged(.issuingAuthorityChanged("DMV")))
        XCTAssertEqual(subject.state.driversLicenseItemState.issuingAuthority, "DMV")
    }

    /// `receive(_:)` with `.driversLicenseFieldChanged(.licenseClassChanged)` updates the state correctly.
    @MainActor
    func test_receive_driversLicenseFieldChanged_licenseClassChanged() {
        subject.state.driversLicenseItemState.licenseClass = "A"
        subject.receive(.driversLicenseFieldChanged(.licenseClassChanged("C")))
        XCTAssertEqual(subject.state.driversLicenseItemState.licenseClass, "C")
    }

    /// `receive(_:)` with `.driversLicenseFieldChanged(.toggleLicenseNumberVisibilityChanged)` updates
    /// the state correctly.
    @MainActor
    func test_receive_driversLicenseFieldChanged_toggleLicenseNumberVisibilityChanged() {
        subject.state.driversLicenseItemState.isLicenseNumberVisible = false
        subject.receive(.driversLicenseFieldChanged(.toggleLicenseNumberVisibilityChanged(true)))
        XCTAssertTrue(subject.state.driversLicenseItemState.isLicenseNumberVisible)

        subject.receive(.driversLicenseFieldChanged(.toggleLicenseNumberVisibilityChanged(false)))
        XCTAssertFalse(subject.state.driversLicenseItemState.isLicenseNumberVisible)
    }

    /// `receive(_:)` with `.driversLicenseFieldChanged(.dateOfBirthChanged)` updates the state correctly.
    @MainActor
    func test_receive_driversLicenseFieldChanged_dateOfBirthChanged() {
        subject.receive(.driversLicenseFieldChanged(.dateOfBirthChanged(Date(year: 1989, month: 8, day: 1))))
        XCTAssertEqual(subject.state.driversLicenseItemState.dateOfBirth, Date(year: 1989, month: 8, day: 1))

        subject.receive(.driversLicenseFieldChanged(.dateOfBirthChanged(nil)))
        XCTAssertNil(subject.state.driversLicenseItemState.dateOfBirth)
    }

    /// `receive(_:)` with `.driversLicenseFieldChanged(.issueDateChanged)` updates the state correctly.
    @MainActor
    func test_receive_driversLicenseFieldChanged_issueDateChanged() {
        subject.receive(.driversLicenseFieldChanged(.issueDateChanged(Date(year: 2019, month: 8, day: 1))))
        XCTAssertEqual(subject.state.driversLicenseItemState.issueDate, Date(year: 2019, month: 8, day: 1))

        subject.receive(.driversLicenseFieldChanged(.issueDateChanged(nil)))
        XCTAssertNil(subject.state.driversLicenseItemState.issueDate)
    }

    /// `receive(_:)` with `.driversLicenseFieldChanged(.expirationDateChanged)` updates the state correctly.
    @MainActor
    func test_receive_driversLicenseFieldChanged_expirationDateChanged() {
        subject.receive(.driversLicenseFieldChanged(.expirationDateChanged(Date(year: 2029, month: 8, day: 1))))
        XCTAssertEqual(subject.state.driversLicenseItemState.expirationDate, Date(year: 2029, month: 8, day: 1))

        subject.receive(.driversLicenseFieldChanged(.expirationDateChanged(nil)))
        XCTAssertNil(subject.state.driversLicenseItemState.expirationDate)
    }

    /// `receive(_:)` with `.identityFieldChanged(.titleChanged)` with a value updates the state correctly.
    @MainActor
    func test_receive_identity_titleChange_withValidValue() {
        subject.state.identityState.title = .default
        subject.receive(.identityFieldChanged(.titleChanged(.custom(.mr))))
        XCTAssertEqual(subject.state.identityState.title, .custom(.mr))
    }

    /// `receive(_:)` with `.identityFieldChanged(.titleChanged)` without a value updates the state correctly.
    @MainActor
    func test_receive_identity_titleChange_withOutValidValue() {
        subject.state.identityState.title = DefaultableType.custom(.mr)
        subject.receive(.identityFieldChanged(.titleChanged(DefaultableType.default)))
        XCTAssertEqual(subject.state.identityState.title, DefaultableType.default)
    }

    /// `receive(_:)` with `.cardFieldChanged(.toggleCodeVisibilityChanged)` with a value updates the state correctly.
    @MainActor
    func test_receive_cardFieldChanged_toggleCodeVisibilityChanged() {
        subject.receive(.cardFieldChanged(.toggleCodeVisibilityChanged(true)))
        XCTAssertEqual(subject.state.cardItemState.isCodeVisible, true)
    }

    /// `receive(_:)` with `.cardFieldChanged(.toggleNumberVisibilityChanged)` with a value updates the state correctly.
    @MainActor
    func test_receive_cardFieldChanged_toggleNumberVisibilityChanged() {
        subject.receive(.cardFieldChanged(.toggleNumberVisibilityChanged(true)))
        XCTAssertEqual(subject.state.cardItemState.isNumberVisible, true)
    }

    /// `receive(_:)` with `.cardFieldChanged(.cardScannerLinesUpdated)` with sufficient data
    /// dismisses the scanner and populates card state.
    @MainActor
    func test_receive_cardFieldChanged_cardScannerLinesUpdated_sufficientData() {
        cardTextParser.parseCardReturnValue = .fixture()
        subject.state.cardItemState.isCardScannerPresented = true

        subject.receive(.cardFieldChanged(.cardScannerLinesUpdated(["4111111111111111", "JANE DOE", "12/28"])))

        XCTAssertFalse(subject.state.cardItemState.isCardScannerPresented)
        XCTAssertTrue(subject.state.cardItemState.shouldFocusCardholderNameAfterScan)
        XCTAssertEqual(subject.state.cardItemState.cardNumber, "4111111111111111")
        XCTAssertEqual(subject.state.cardItemState.expirationMonth, .custom(.dec))
        XCTAssertEqual(subject.state.cardItemState.expirationYear, "2028")
    }

    /// `receive(_:)` with `.cardFieldChanged(.cardScannerLinesUpdated)` with insufficient data
    /// leaves the scanner open and does not update card state.
    @MainActor
    func test_receive_cardFieldChanged_cardScannerLinesUpdated_insufficientData() {
        cardTextParser.parseCardReturnValue = .fixture(cardNumber: nil)
        subject.state.cardItemState.isCardScannerPresented = true

        subject.receive(.cardFieldChanged(.cardScannerLinesUpdated(["JANE DOE", "12/28"])))

        XCTAssertTrue(subject.state.cardItemState.isCardScannerPresented)
        XCTAssertEqual(subject.state.cardItemState.cardNumber, "")
    }

    /// `receive(_:)` with `.cardFieldChanged(.cardScannerLinesUpdated)` sets the card brand
    /// inferred from the detected card number.
    @MainActor
    func test_receive_cardFieldChanged_cardScannerLinesUpdated_setsCardBrand() {
        cardTextParser.parseCardReturnValue = .fixture()
        subject.state.cardItemState.isCardScannerPresented = true

        subject.receive(.cardFieldChanged(.cardScannerLinesUpdated(["4111111111111111", "JANE DOE", "12/28"])))

        XCTAssertEqual(subject.state.cardItemState.brand, .custom(.visa))
    }

    /// `receive(_:)` with `.cardFieldChanged(.cardScannerLinesUpdated)` for a card with no printed
    /// expiration date waits out the grace period, then populates the card number and brand and
    /// leaves the expiration fields empty.
    @MainActor
    func test_receive_cardFieldChanged_cardScannerLinesUpdated_noExpiration() async throws {
        cardTextParser.parseCardReturnValue = .fixture(
            cardNumber: "5333619503715702",
            expirationMonth: nil,
            expirationYear: nil,
        )
        subject.state.cardItemState.isCardScannerPresented = true

        subject.receive(.cardFieldChanged(.cardScannerLinesUpdated(["5333 6195 0371 5702"])))

        XCTAssertTrue(subject.state.cardItemState.isCardScannerPresented)
        XCTAssertEqual(subject.state.cardItemState.cardNumber, "")

        let task = try XCTUnwrap(subject.cardScanGracePeriodTask)
        await task.value

        XCTAssertNil(subject.cardScanGracePeriodTask)
        XCTAssertFalse(subject.state.cardItemState.isCardScannerPresented)
        XCTAssertTrue(subject.state.cardItemState.shouldFocusCardholderNameAfterScan)
        XCTAssertEqual(subject.state.cardItemState.cardNumber, "5333619503715702")
        XCTAssertEqual(subject.state.cardItemState.brand, .custom(.mastercard))
        XCTAssertEqual(subject.state.cardItemState.expirationMonth, .default)
        XCTAssertEqual(subject.state.cardItemState.expirationYear, "")
    }

    /// `receive(_:)` with `.cardFieldChanged(.cardScannerLinesUpdated)` for a card with no printed
    /// expiration date clears an expiration date already in the form, rather than keeping one that
    /// belongs to a different card.
    @MainActor
    func test_receive_cardFieldChanged_cardScannerLinesUpdated_noExpiration_clearsPreviousExpiration() async throws {
        cardTextParser.parseCardReturnValue = .fixture(expirationMonth: nil, expirationYear: nil)
        subject.state.cardItemState.expirationMonth = .custom(.may)
        subject.state.cardItemState.expirationYear = "2030"
        subject.state.cardItemState.isCardScannerPresented = true

        subject.receive(.cardFieldChanged(.cardScannerLinesUpdated(["4111111111111111"])))
        let task = try XCTUnwrap(subject.cardScanGracePeriodTask)
        await task.value

        XCTAssertEqual(subject.state.cardItemState.cardNumber, "4111111111111111")
        XCTAssertEqual(subject.state.cardItemState.expirationMonth, .default)
        XCTAssertEqual(subject.state.cardItemState.expirationYear, "")
    }

    /// `receive(_:)` with `.cardFieldChanged(.cardScannerLinesUpdated)` keeps the grace period
    /// running across repeated number-only updates rather than restarting it.
    @MainActor
    func test_receive_cardFieldChanged_cardScannerLinesUpdated_noExpiration_keepsGracePeriod() async throws {
        cardTextParser.parseCardReturnValue = .fixture(expirationMonth: nil, expirationYear: nil)
        subject.state.cardItemState.isCardScannerPresented = true

        subject.receive(.cardFieldChanged(.cardScannerLinesUpdated(["4111111111111111"])))
        let task = try XCTUnwrap(subject.cardScanGracePeriodTask)
        subject.receive(.cardFieldChanged(.cardScannerLinesUpdated(["4111111111111111"])))

        XCTAssertEqual(subject.cardScanGracePeriodTask, task)
        await task.value
    }

    /// `receive(_:)` with `.cardFieldChanged(.cardScannerLinesUpdated)` applies an expiration date
    /// recognized during the grace period that follows a number-only update, and the grace period
    /// does not later overwrite it.
    @MainActor
    func test_receive_cardFieldChanged_cardScannerLinesUpdated_numberFirstThenExpiration() async throws {
        cardTextParser.parseCardReturnValue = .fixture(expirationMonth: nil, expirationYear: nil)
        subject.state.cardItemState.isCardScannerPresented = true

        subject.receive(.cardFieldChanged(.cardScannerLinesUpdated(["4111111111111111"])))
        let task = try XCTUnwrap(subject.cardScanGracePeriodTask)

        cardTextParser.parseCardReturnValue = .fixture()
        subject.receive(.cardFieldChanged(.cardScannerLinesUpdated(["4111111111111111", "12/28"])))

        XCTAssertTrue(task.isCancelled)
        XCTAssertNil(subject.cardScanGracePeriodTask)
        await task.value

        XCTAssertFalse(subject.state.cardItemState.isCardScannerPresented)
        XCTAssertEqual(subject.state.cardItemState.cardNumber, "4111111111111111")
        XCTAssertEqual(subject.state.cardItemState.expirationMonth, .custom(.dec))
        XCTAssertEqual(subject.state.cardItemState.expirationYear, "2028")
    }

    /// `receive(_:)` with `.cardFieldChanged(.cardScannerLinesUpdated)` applies an expiration year
    /// that was detected without a month, leaving the month unset.
    @MainActor
    func test_receive_cardFieldChanged_cardScannerLinesUpdated_expirationYearWithoutMonth() {
        cardTextParser.parseCardReturnValue = .fixture(expirationMonth: nil, expirationYear: "2028")
        subject.state.cardItemState.isCardScannerPresented = true

        subject.receive(.cardFieldChanged(.cardScannerLinesUpdated(["4111111111111111", "2028"])))

        XCTAssertFalse(subject.state.cardItemState.isCardScannerPresented)
        XCTAssertEqual(subject.state.cardItemState.expirationMonth, .default)
        XCTAssertEqual(subject.state.cardItemState.expirationYear, "2028")
    }

    /// `receive(_:)` with `.cardFieldChanged(.cardScannerDismissed)` hides the card scanner and
    /// resets the focus flag.
    @MainActor
    func test_receive_cardFieldChanged_cardScannerDismissed() {
        subject.state.cardItemState.isCardScannerPresented = true
        subject.state.cardItemState.shouldFocusCardholderNameAfterScan = true

        subject.receive(.cardFieldChanged(.cardScannerDismissed))

        XCTAssertFalse(subject.state.cardItemState.isCardScannerPresented)
        XCTAssertFalse(subject.state.cardItemState.shouldFocusCardholderNameAfterScan)
    }

    /// `receive(_:)` with `.cardFieldChanged(.cardScannerDismissed)` during the grace period that
    /// follows a number-only update cancels it, so the number is not applied after dismissal.
    @MainActor
    func test_receive_cardFieldChanged_cardScannerDismissed_cancelsGracePeriod() async throws {
        cardTextParser.parseCardReturnValue = .fixture(expirationMonth: nil, expirationYear: nil)
        subject.state.cardItemState.isCardScannerPresented = true

        subject.receive(.cardFieldChanged(.cardScannerLinesUpdated(["4111111111111111"])))
        let task = try XCTUnwrap(subject.cardScanGracePeriodTask)
        subject.receive(.cardFieldChanged(.cardScannerDismissed))

        XCTAssertTrue(task.isCancelled)
        XCTAssertNil(subject.cardScanGracePeriodTask)
        await task.value

        XCTAssertFalse(subject.state.cardItemState.isCardScannerPresented)
        XCTAssertFalse(subject.state.cardItemState.shouldFocusCardholderNameAfterScan)
        XCTAssertEqual(subject.state.cardItemState.cardNumber, "")
    }

    /// `receive(_:)` with `.clearTOTPKey` clears the authenticator key.
    @MainActor
    func test_receive_clearTOTPKey() {
        subject.state.loginState.totpState = LoginTOTPState(.standardTotpKey)
        subject.receive(.totpKeyChanged(nil))

        XCTAssertEqual(subject.state.loginState.authenticatorKey, "")
    }

    /// `receive(_:)` with `.removePasskeyPressed` clears the fido2Credentials.
    @MainActor
    func test_receive_removePasskeyPressed() {
        subject.state.loginState.fido2Credentials = [
            .fixture(creationDate: Date(timeIntervalSince1970: 1_710_494_110)),
        ]
        subject.receive(.removePasskeyPressed)

        XCTAssertEqual(subject.state.loginState.fido2Credentials, [])
    }

    /// `receive(_:)` with `.removeUriPressed` removes the URI with the matching ID.
    @MainActor
    func test_receive_removeUriPressed() {
        subject.state.loginState.uris = [
            UriState(id: "1", uri: "https://example.com"),
            UriState(id: "2", uri: "https://bitwarden.com"),
        ]
        subject.receive(.removeUriPressed(id: "1"))

        XCTAssertEqual(subject.state.loginState.uris.map(\.id), ["2"])
    }

    /// `receive(_:)` with `.removeUriPressed` for a URI that was already removed doesn't remove
    /// another URI, e.g. when a remove button is tapped twice quickly.
    @MainActor
    func test_receive_removeUriPressed_alreadyRemoved() {
        subject.state.loginState.uris = [
            UriState(id: "1", uri: "https://example.com"),
            UriState(id: "2", uri: "https://bitwarden.com"),
        ]
        subject.receive(.removeUriPressed(id: "1"))
        subject.receive(.removeUriPressed(id: "1"))

        XCTAssertEqual(subject.state.loginState.uris.map(\.id), ["2"])
    }

    /// `receive(_:)` with `.collectionToggleChanged` updates the selected collection IDs for the cipher.
    @MainActor
    func test_receive_collectionToggleChanged() {
        subject.state.allUserCollections = [
            .fixture(id: "1", name: "Design"),
            .fixture(id: "2", name: "Engineering"),
        ]

        subject.receive(.collectionToggleChanged(true, collectionId: "1"))
        XCTAssertEqual(subject.state.collectionIds, ["1"])

        subject.receive(.collectionToggleChanged(true, collectionId: "2"))
        XCTAssertEqual(subject.state.collectionIds, ["1", "2"])

        subject.receive(.collectionToggleChanged(false, collectionId: "1"))
        XCTAssertEqual(subject.state.collectionIds, ["2"])
    }

    /// `receive(_:)` with `.guidedTourViewAction(.didRenderViewToSpotlight)` updates `.spotlightRegion`.
    @MainActor
    func test_receive_didRenderViewToSpotlight() {
        subject.receive(
            .guidedTourViewAction(
                .didRenderViewToSpotlight(frame: step1Spotlight, step: .step1),
            ),
        )

        XCTAssertEqual(
            subject.state.guidedTourViewState.guidedTourStepStates[0].spotlightRegion,
            step1Spotlight,
        )
    }

    /// `receive(_:)` with `.guidedTourViewAction(.dismissTapped)` dismisses the guided tour.
    @MainActor
    func test_receive_dismissTapped() {
        subject.receive(.guidedTourViewAction(.dismissTapped))
        XCTAssertFalse(subject.state.guidedTourViewState.showGuidedTour)
    }

    /// `receive(_:)` with `.dismissPressed` notifies the delegate that the view was dismissed
    /// without saving, so that cancelling doesn't show a confirmation toast.
    @MainActor
    func test_receive_dismiss() {
        subject.receive(.dismissPressed)

        XCTAssertEqual(coordinator.routes.last, .dismiss())
        XCTAssertTrue(delegate.itemDismissedCalled)
        XCTAssertFalse(delegate.itemAddedCalled)
        XCTAssertFalse(delegate.itemUpdatedCalled)
        XCTAssertNil(delegate.itemAddedType)
        XCTAssertNil(delegate.itemUpdatedType)
    }

    /// `receive(_:)` with `.dismissPressed` doesn't dismiss the view if the delegate returns
    /// `false` from `itemDismissed()`, indicating it handles the dismissal itself.
    @MainActor
    func test_receive_dismiss_shouldNotDismiss() {
        delegate.itemDismissedShouldDismiss = false

        subject.receive(.dismissPressed)

        XCTAssertTrue(delegate.itemDismissedCalled)
        XCTAssertTrue(coordinator.routes.isEmpty)
    }

    /// `receive(_:)` with `.guidedTourViewAction(.doneTapped)` completes the guided tour.
    @MainActor
    func test_receive_doneTapped() {
        subject.receive(.guidedTourViewAction(.doneTapped))
        XCTAssertFalse(subject.state.guidedTourViewState.showGuidedTour)
    }

    /// `receive(_:)` with `.favoriteChanged` with `true` updates the state correctly.
    @MainActor
    func test_receive_favoriteChanged_withTrue() {
        subject.state.isFavoriteOn = false

        subject.receive(.favoriteChanged(true))
        XCTAssertTrue(subject.state.isFavoriteOn)

        subject.receive(.favoriteChanged(true))
        XCTAssertTrue(subject.state.isFavoriteOn)
    }

    /// `receive(_:)` with `.favoriteChanged` with `false` updates the state correctly.
    @MainActor
    func test_receive_favoriteChanged_withFalse() {
        subject.state.isFavoriteOn = true

        subject.receive(.favoriteChanged(false))
        XCTAssertFalse(subject.state.isFavoriteOn)

        subject.receive(.favoriteChanged(false))
        XCTAssertFalse(subject.state.isFavoriteOn)
    }

    /// `receive(_:)` with `.folderChanged` with a value updates the state correctly.
    @MainActor
    func test_receive_folderChanged_withValue() {
        let folder = FolderView.fixture(id: "1", name: "📁")
        subject.state.folders = [
            .default,
            .custom(folder),
            .custom(.fixture(id: "2", name: "💾")),
        ]
        subject.receive(.folderChanged(.custom(folder)))

        XCTAssertEqual(subject.state.folder, .custom(folder))
        XCTAssertEqual(subject.state.folderId, "1")
    }

    /// `receive(_:)` with `.folderChanged` without a value updates the state correctly.
    @MainActor
    func test_receive_folderChanged_withoutValue() {
        subject.state.folders = [
            .default,
            .custom(.fixture(id: "1", name: "📁")),
            .custom(.fixture(id: "2", name: "💾")),
        ]
        subject.state.folderId = "1"

        subject.receive(.folderChanged(.default))

        XCTAssertEqual(subject.state.folder, .default)
        XCTAssertNil(subject.state.folderId)
    }

    /// `receive(_:)` with `.generatePasswordPressed` navigates to the `.generator` route.
    @MainActor
    func test_receive_generatePasswordPressed() {
        subject.state.loginState.password = ""
        subject.receive(.generatePasswordPressed)

        XCTAssertEqual(coordinator.routes.last, .generator(.password))
    }

    /// `receive(_:)` with `.generateUsernamePressed` and with a password value in the state
    /// navigates to the `.alert` route.
    @MainActor
    func test_receive_generatePasswordPressed_withUsernameValue() async throws {
        subject.state.loginState.password = "password"
        subject.receive(.generatePasswordPressed)

        let alert = try XCTUnwrap(coordinator.alertShown.last)
        XCTAssertEqual(alert.title, Localizations.passwordOverrideAlert)
        XCTAssertNil(alert.message)
        XCTAssertEqual(alert.alertActions.count, 2)

        XCTAssertEqual(alert.alertActions[0].title, Localizations.no)
        XCTAssertEqual(alert.alertActions[0].style, .default)
        XCTAssertNil(alert.alertActions[0].handler)

        XCTAssertEqual(alert.alertActions[1].title, Localizations.yes)
        XCTAssertEqual(alert.alertActions[1].style, .default)
        XCTAssertNotNil(alert.alertActions[1].handler)
        try await alert.tapAction(title: Localizations.yes)

        XCTAssertEqual(coordinator.routes.last, .generator(.password))
    }

    /// `receive(_:)` with `.generateUsernamePressed` and without a username value in the state
    /// navigates to the `.generator` route.
    @MainActor
    func test_receive_generateUsernamePressed_withoutUsernameValue() {
        subject.state.loginState.username = ""
        subject.receive(.generateUsernamePressed)

        XCTAssertEqual(coordinator.routes.last, .generator(.username))
    }

    /// `receive(_:)` with `.generateUsernamePressed` and with a username value in the state
    /// navigates to the `.alert` route.
    @MainActor
    func test_receive_generateUsernamePressed_withUsernameValue() async throws {
        subject.state.loginState.username = "username"
        subject.receive(.generateUsernamePressed)

        let alert = try XCTUnwrap(coordinator.alertShown.last)
        XCTAssertEqual(alert.title, Localizations.areYouSureYouWantToOverwriteTheCurrentUsername)
        XCTAssertNil(alert.message)
        XCTAssertEqual(alert.alertActions.count, 2)

        XCTAssertEqual(alert.alertActions[0].title, Localizations.no)
        XCTAssertEqual(alert.alertActions[0].style, .default)
        XCTAssertNil(alert.alertActions[0].handler)

        XCTAssertEqual(alert.alertActions[1].title, Localizations.yes)
        XCTAssertEqual(alert.alertActions[1].style, .default)
        XCTAssertNotNil(alert.alertActions[1].handler)
        try await alert.tapAction(title: Localizations.yes)

        XCTAssertEqual(coordinator.routes.last, .generator(.username))
    }

    /// `receive(_:)` with `.generateUsernamePressed` passes the host of the first URI to the generator.
    @MainActor
    func test_receive_generateUsernamePressed_withURI() async throws {
        subject.state.loginState.uris = [
            UriState(uri: "https://bitwarden.com"),
            UriState(uri: "https://example.com"),
        ]
        subject.receive(.generateUsernamePressed)
        XCTAssertEqual(coordinator.routes.last, .generator(.username, emailWebsite: "bitwarden.com"))

        subject.state.loginState.uris = [UriState(uri: "bitwarden.com")]
        subject.receive(.generateUsernamePressed)
        XCTAssertEqual(coordinator.routes.last, .generator(.username, emailWebsite: "bitwarden.com"))
    }

    /// `receive(_:)` with `.masterPasswordRePromptChanged` with `true` updates the state correctly.
    @MainActor
    func test_receive_masterPasswordRePromptChanged_withTrue() {
        subject.state.isMasterPasswordRePromptOn = false

        subject.receive(.masterPasswordRePromptChanged(true))
        XCTAssertTrue(subject.state.isMasterPasswordRePromptOn)

        subject.receive(.masterPasswordRePromptChanged(true))
        XCTAssertTrue(subject.state.isMasterPasswordRePromptOn)
    }

    /// `receive(_:)` with `.masterPasswordRePromptChanged` with `false` updates the state correctly.
    @MainActor
    func test_receive_masterPasswordRePromptChanged_withFalse() {
        subject.state.isMasterPasswordRePromptOn = true

        subject.receive(.masterPasswordRePromptChanged(false))
        XCTAssertFalse(subject.state.isMasterPasswordRePromptOn)

        subject.receive(.masterPasswordRePromptChanged(false))
        XCTAssertFalse(subject.state.isMasterPasswordRePromptOn)
    }

    /// `receive(_:)` with `.morePressed(.attachments)` navigates the user to the attachments  view.
    @MainActor
    func test_receive_morePressed_attachments() throws {
        let cipher = CipherView.fixture(id: "1")
        subject.state = try XCTUnwrap(
            CipherItemState(
                existing: cipher,
                hasPremium: true,
            ),
        )
        subject.receive(.morePressed(.attachments))
        XCTAssertEqual(coordinator.routes.last, .attachments(cipher))
    }

    /// `receive(_:)` with `.morePressed(.editCollections)` navigates the user to the edit
    /// collections view.
    @MainActor
    func test_receive_morePressed_editCollections() throws {
        let cipher = CipherView.fixture(id: "1")
        subject.state = try XCTUnwrap(
            CipherItemState(
                existing: cipher,
                hasPremium: true,
            ),
        )

        subject.receive(.morePressed(.editCollections))

        XCTAssertEqual(coordinator.routes.last, .editCollections(cipher))
        XCTAssertTrue(coordinator.contexts.last as? AddEditItemProcessor === subject)
    }

    /// `receive(_:)` with `.morePressed(.moveToOrganization)` navigates the user to the move to
    /// organization view.
    @MainActor
    func test_receive_morePressed_moveToOrganization() throws {
        let cipher = CipherView.fixture(id: "1")
        subject.state = try XCTUnwrap(
            CipherItemState(
                existing: cipher,
                hasPremium: false,
            ),
        )

        subject.receive(.morePressed(.moveToOrganization))

        XCTAssertEqual(coordinator.routes.last, .moveToOrganization(cipher))
        XCTAssertTrue(coordinator.contexts.last as? AddEditItemProcessor === subject)
    }

    /// `receive(_:)` with `.nameChanged` with a value updates the state correctly.
    @MainActor
    func test_receive_nameChanged_withValue() {
        subject.state.name = ""
        subject.receive(.nameChanged("name"))

        XCTAssertEqual(subject.state.name, "name")
    }

    /// `receive(_:)` with `.nameChanged` without a value updates the state correctly.
    @MainActor
    func test_receive_nameChanged_withoutValue() {
        subject.state.name = "name"
        subject.receive(.nameChanged(""))

        XCTAssertEqual(subject.state.name, "")
    }

    /// `receive(_:)` with `.newUriPressed` adds a new URI field to the state.
    @MainActor
    func test_receive_newUriPressed() {
        subject.receive(.newUriPressed)

        // TODO: BIT-901 state assertion for added field
    }

    /// `receive(_:)` with `.guidedTourViewAction(.nextTapped)` updates the guided tour state to the next step.
    @MainActor
    func test_receive_nextTapped() {
        subject.state.guidedTourViewState.currentIndex = 0

        subject.receive(.guidedTourViewAction(.nextTapped))
        XCTAssertEqual(subject.state.guidedTourViewState.currentStepState, .loginStep2)
        XCTAssertEqual(subject.state.guidedTourViewState.currentIndex, 1)

        subject.receive(.guidedTourViewAction(.nextTapped))
        XCTAssertEqual(subject.state.guidedTourViewState.currentStepState, .loginStep3)
        XCTAssertEqual(subject.state.guidedTourViewState.currentIndex, 2)
    }

    /// `receive(_:)` with `.notesChanged` with a value updates the state correctly.
    @MainActor
    func test_receive_notesChanged_withValue() {
        subject.state.notes = ""
        subject.receive(.notesChanged("notes"))

        XCTAssertEqual(subject.state.notes, "notes")
    }

    /// `receive(_:)` with `.notesChanged` without a value updates the state correctly.
    @MainActor
    func test_receive_notesChanged_withoutValue() {
        subject.state.notes = "notes"
        subject.receive(.notesChanged(""))

        XCTAssertEqual(subject.state.notes, "")
    }

    /// `receive(_:)` with `.ownerChanged` updates the state correctly.
    @MainActor
    func test_receive_ownerChanged() {
        let personalOwner = CipherOwner.personal(displayName: "user@bitwarden.com")
        let organizationOwner = CipherOwner.organization(id: "1", name: "Organization")
        subject.state.ownershipOptions = [personalOwner, organizationOwner]

        XCTAssertEqual(subject.state.owner, personalOwner)

        subject.receive(.ownerChanged(organizationOwner))

        XCTAssertEqual(subject.state.owner, organizationOwner)
    }

    /// `receive(_:)` with `.passwordChanged` with a value updates the state correctly.
    @MainActor
    func test_receive_passwordChanged_withValue() {
        subject.state.loginState.password = ""
        subject.receive(.passwordChanged("password"))

        XCTAssertEqual(subject.state.loginState.password, "password")
    }

    /// `receive(_:)` with `.passwordChanged` without a value updates the state correctly.
    @MainActor
    func test_receive_passwordChanged_withoutValue() {
        subject.state.loginState.password = "password"
        subject.receive(.passwordChanged(""))

        XCTAssertEqual(subject.state.loginState.password, "")
    }

    /// `receive(_:)` with `.sshKeyItemAction` and `privateKeyVisibilityPressed` toggles
    /// the visibility of the `privateKey` field.
    @MainActor
    func test_receive_sshKeyItemAction_withoutValue() {
        subject.state.sshKeyState.isPrivateKeyVisible = false
        subject.receive(.sshKeyItemAction(.privateKeyVisibilityPressed))

        XCTAssertTrue(subject.state.sshKeyState.isPrivateKeyVisible)
    }

    /// `receive(_:)` with `.toastShown` without a value updates the state correctly.
    @MainActor
    func test_receive_toastShown_withoutValue() {
        let toast = Toast(title: "123")
        subject.state.toast = toast
        subject.receive(.toastShown(nil))

        XCTAssertEqual(subject.state.toast, nil)
    }

    /// `receive(_:)` with `.toastShown` with a value updates the state correctly.
    @MainActor
    func test_receive_toastShown_withValue() {
        let toast = Toast(title: "123")
        subject.receive(.toastShown(toast))

        XCTAssertEqual(subject.state.toast, toast)
    }

    /// `receive(_:)` with `.toggleAdditionalOptionsExpanded` toggles whether the additional options
    /// are expanded.
    @MainActor
    func test_receive_toggleAdditionalOptionsExpanded() {
        subject.receive(.toggleAdditionalOptionsExpanded(true))
        XCTAssertTrue(subject.state.isAdditionalOptionsExpanded)

        subject.receive(.toggleAdditionalOptionsExpanded(false))
        XCTAssertFalse(subject.state.isAdditionalOptionsExpanded)
    }

    /// `receive(_:)` with `guidedTourViewAction(.toggleGuidedTourVisibilityChanged)`
    /// updates the state correctly.
    @MainActor
    func test_receive_guidedTourViewAction_toggleGuidedTourVisibilityChanged() {
        subject.state.guidedTourViewState.showGuidedTour = false

        subject.receive(.guidedTourViewAction(.toggleGuidedTourVisibilityChanged(true)))
        XCTAssertTrue(subject.state.guidedTourViewState.showGuidedTour)

        subject.receive(.guidedTourViewAction(.toggleGuidedTourVisibilityChanged(false)))
        XCTAssertFalse(subject.state.guidedTourViewState.showGuidedTour)
    }

    /// `receive(_:)` with `.togglePasswordVisibilityChanged` with `true` updates the state correctly.
    @MainActor
    func test_receive_togglePasswordVisibilityChanged_withTrue() {
        subject.state.loginState.isPasswordVisible = false

        subject.receive(.togglePasswordVisibilityChanged(true))
        XCTAssertTrue(subject.state.loginState.isPasswordVisible)

        subject.receive(.togglePasswordVisibilityChanged(true))
        XCTAssertTrue(subject.state.loginState.isPasswordVisible)
    }

    /// `receive(_:)` with `.togglePasswordVisibilityChanged` with `true` when editing
    ///  sends an event.
    @MainActor
    func test_receive_togglePasswordVisibilityChanged_withTrue_whenEditing() {
        subject = AddEditItemProcessor(
            appExtensionDelegate: appExtensionDelegate,
            coordinator: coordinator.asAnyCoordinator(),
            delegate: delegate,
            services: ServiceContainer.withMocks(
                authRepository: authRepository,
                billingService: billingService,
                cameraService: cameraService,
                errorReporter: errorReporter,
                eventService: eventService,
                httpClient: client,
                pasteboardService: pasteboardService,
                policyService: policyService,
                stateService: stateService,
                totpService: totpService,
                vaultRepository: vaultRepository,
            ),
            state: CipherItemState(
                existing: CipherView.fixture(id: "100"),
                hasPremium: true,
            )!,
            vaultItemActionHelper: vaultItemActionHelper,
        )
        subject.state.loginState.isPasswordVisible = false

        subject.receive(.togglePasswordVisibilityChanged(true))
        XCTAssertTrue(subject.state.loginState.isPasswordVisible)

        waitFor(eventService.collectCipherId != nil)
        XCTAssertEqual(eventService.collectCipherId, "100")
        XCTAssertEqual(eventService.collectEventType, .cipherClientToggledPasswordVisible)
    }

    /// `receive(_:)` with `.togglePasswordVisibilityChanged` with `false` updates the state correctly.
    @MainActor
    func test_receive_togglePasswordVisibilityChanged_withFalse() {
        subject.state.loginState.isPasswordVisible = true

        subject.receive(.togglePasswordVisibilityChanged(false))
        XCTAssertFalse(subject.state.loginState.isPasswordVisible)

        subject.receive(.togglePasswordVisibilityChanged(false))
        XCTAssertFalse(subject.state.loginState.isPasswordVisible)
    }

    /// `receive(_:)` with `.totpFieldLeftFocus` with a key with spaces.
    @MainActor
    func test_receive_totpFieldLeftFocus_validKey_standardState() throws {
        let keyWithSpaces = "pasta batman"
        subject.state.loginState.totpState = LoginTOTPState(keyWithSpaces)
        subject.receive(.totpFieldLeftFocus)

        XCTAssertEqual(
            subject.state.loginState.totpState.authKeyModel?.rawAuthenticatorKey,
            keyWithSpaces,
        )
        XCTAssertEqual(
            keyWithSpaces,
            subject.state.loginState.totpState.rawAuthenticatorKeyString,
        )
        XCTAssertTrue(coordinator.alertShown.isEmpty)
        XCTAssertEqual(
            subject.state.loginState.totpState.authKeyModel?.totpKey,
            .standard(key: keyWithSpaces),
        )
    }

    /// `receive(_:)` with `.totpFieldLeftFocus` clears the authenticator key.
    @MainActor
    func test_receive_totpFieldLeftFocus_validKey() {
        subject.state.loginState.totpState = LoginTOTPState(.standardTotpKey)
        subject.receive(.totpFieldLeftFocus)

        XCTAssertTrue(coordinator.alertShown.isEmpty)
        switch subject.state.loginState.totpState {
        case let .key(keyModel):
            XCTAssertEqual(keyModel.rawAuthenticatorKey, .standardTotpKey)
        default:
            XCTFail("Unexpected State")
        }
    }

    /// `receive(_:)` with `.uriChanged` with a valid index updates the state correctly.
    @MainActor
    func test_receive_uriChanged_withValidIndex() {
        subject.state.loginState.uris = [
            UriState(
                id: "id",
                matchType: .default,
                uri: "",
            ),
        ]
        subject.receive(.uriChanged("uri", index: 0))

        XCTAssertEqual(subject.state.loginState.uris[0].uri, "uri")
    }

    /// `receive(_:)` with `.uriChanged` without a valid index does not update the state.
    @MainActor
    func test_receive_uriChanged_withoutValidIndex() {
        subject.state.loginState.uris = [
            UriState(
                id: "id",
                matchType: .default,
                uri: "uri",
            ),
        ]
        subject.receive(.uriChanged("new value", index: 5))

        XCTAssertEqual(subject.state.loginState.uris[0].uri, "uri")
    }

    /// `receive(_:)` with `.uriTypeChanged` with a valid id updates the state correctly.
    @MainActor
    func test_receive_uriTypeChanged_withValidUriId() async {
        subject.state.loginState.uris = [
            UriState(
                id: "id",
                matchType: .default,
                uri: "uri",
            ),
        ]
        subject.receive(.uriTypeChanged(.custom(.host), index: 0))
        await Task.yield()
        XCTAssertEqual(subject.state.loginState.uris[0].matchType, .custom(.host))
    }

    /// `receive(_:)` with `.uriTypeChanged` without a valid id does not update the state.
    @MainActor
    func test_receive_uriTypeChanged_withoutValidUriId() {
        subject.state.loginState.uris = [
            UriState(
                id: "id",
                matchType: .default,
                uri: "uri",
            ),
        ]
        subject.receive(.uriTypeChanged(.custom(.host), index: 5))

        XCTAssertEqual(subject.state.loginState.uris[0].matchType, .default)
    }

    /// `receive(_:)` with `.usernameChanged` without a value updates the state correctly.
    @MainActor
    func test_receive_usernameChanged_withValue() {
        subject.state.loginState.username = ""
        subject.receive(.usernameChanged("username"))

        XCTAssertEqual(subject.state.loginState.username, "username")
    }

    /// `receive(_:)` with `.usernameChanged` without a value updates the state correctly.
    @MainActor
    func test_receive_usernameChanged_withoutValue() {
        subject.state.loginState.username = "username"
        subject.receive(.usernameChanged(""))

        XCTAssertEqual(subject.state.loginState.username, "")
    }

    /// `receive(_:)` with `.identityFieldChanged(.firstNameChanged)` with a value updates the state correctly.
    @MainActor
    func test_receive_identity_firstNameChange_withValidValue() {
        subject.state.identityState.firstName = ""
        subject.receive(.identityFieldChanged(.firstNameChanged("firstName")))

        XCTAssertEqual(subject.state.identityState.firstName, "firstName")
    }

    /// `receive(_:)` with `.identityFieldChanged(.firstNameChanged)` without a value updates the state correctly.
    @MainActor
    func test_receive_identity_firstNameChange_withOutValidValue() {
        subject.state.identityState.firstName = "firstName"
        subject.receive(.identityFieldChanged(.firstNameChanged("")))

        XCTAssertEqual(subject.state.identityState.firstName, "")
    }

    /// `receive(_:)` with `.identityFieldChanged(.middleNameChanged)` with a value updates the state correctly.
    @MainActor
    func test_receive_identity_middleNameChange_withValidValue() {
        subject.state.identityState.middleName = ""
        subject.receive(.identityFieldChanged(.middleNameChanged("middleName")))

        XCTAssertEqual(subject.state.identityState.middleName, "middleName")
    }

    /// `receive(_:)` with `.identityFieldChanged(.middleNameChanged)` without a value updates the state correctly.
    @MainActor
    func test_receive_identity_middleNameChange_withOutValidValue() {
        subject.state.identityState.middleName = "middleName"
        subject.receive(.identityFieldChanged(.middleNameChanged("")))

        XCTAssertEqual(subject.state.identityState.middleName, "")
    }

    /// `receive(_:)` with `.identityFieldChanged(.lastNameChanged)` with a value updates the state correctly.
    @MainActor
    func test_receive_identity_lastNameChange_withValidValue() {
        subject.state.identityState.lastName = ""
        subject.receive(.identityFieldChanged(.lastNameChanged("lastName")))

        XCTAssertEqual(subject.state.identityState.lastName, "lastName")
    }

    /// `receive(_:)` with `.identityFieldChanged(.lastNameChanged)` without a value updates the state correctly.
    @MainActor
    func test_receive_identity_lastNameChange_withOutValidValue() {
        subject.state.identityState.lastName = "lastName"
        subject.receive(.identityFieldChanged(.lastNameChanged("")))

        XCTAssertEqual(subject.state.identityState.lastName, "")
    }

    /// `receive(_:)` with `.identityFieldChanged(.userNameChanged)` with a value updates the state correctly.
    @MainActor
    func test_receive_identity_userNameChange_withValidValue() {
        subject.state.identityState.userName = ""
        subject.receive(.identityFieldChanged(.userNameChanged("userName")))

        XCTAssertEqual(subject.state.identityState.userName, "userName")
    }

    /// `receive(_:)` with `.identityFieldChanged(.userNameChanged)` without a value updates the state correctly.
    @MainActor
    func test_receive_identity_userNameChange_withOutValidValue() {
        subject.state.identityState.userName = "userName"
        subject.receive(.identityFieldChanged(.userNameChanged("")))

        XCTAssertEqual(subject.state.identityState.userName, "")
    }

    /// `receive(_:)` with `.identityFieldChanged(.companyChanged)` with a value updates the state correctly.
    @MainActor
    func test_receive_identity_companyChange_withValidValue() {
        subject.state.identityState.company = ""
        subject.receive(.identityFieldChanged(.companyChanged("company")))

        XCTAssertEqual(subject.state.identityState.company, "company")
    }

    /// `receive(_:)` with `.identityFieldChanged(.companyChanged)` without a value updates the state correctly.
    @MainActor
    func test_receive_identity_companyChange_withOutValidValue() {
        subject.state.identityState.company = "company"
        subject.receive(.identityFieldChanged(.companyChanged("")))

        XCTAssertEqual(subject.state.identityState.company, "")
    }

    /// `receive(_:)` with `.identityFieldChanged(.passportNumberChanged)` with a value updates the state correctly.
    @MainActor
    func test_receive_identity_passportNumberChange_withValidValue() {
        subject.state.identityState.passportNumber = ""
        subject.receive(.identityFieldChanged(.passportNumberChanged("passportNumber")))

        XCTAssertEqual(subject.state.identityState.passportNumber, "passportNumber")
    }

    /// `receive(_:)` with `.identityFieldChanged(.passportNumberChanged)` without a value updates the state correctly.
    @MainActor
    func test_receive_identity_passportNumberChange_withOutValidValue() {
        subject.state.identityState.passportNumber = "passportNumber"
        subject.receive(.identityFieldChanged(.passportNumberChanged("")))

        XCTAssertEqual(subject.state.identityState.passportNumber, "")
    }

    /// `receive(_:)` with `.identityFieldChanged(.socialSecurityNumberChanged)`
    /// with a value updates the state correctly.
    @MainActor
    func test_receive_identity_socialSecurityNumberChange_withValidValue() {
        subject.state.identityState.socialSecurityNumber = ""
        subject.receive(.identityFieldChanged(.socialSecurityNumberChanged("socialSecurityNumber")))

        XCTAssertEqual(subject.state.identityState.socialSecurityNumber, "socialSecurityNumber")
    }

    /// `receive(_:)` with `.identityFieldChanged(.passportNumberChanged)` without a value updates the state correctly.
    @MainActor
    func test_receive_identity_socialSecurityNumberChange_withOutValidValue() {
        subject.state.identityState.passportNumber = "socialSecurityNumber"
        subject.receive(.identityFieldChanged(.socialSecurityNumberChanged("")))

        XCTAssertEqual(subject.state.identityState.socialSecurityNumber, "")
    }

    /// `receive(_:)` with `.identityFieldChanged(.licenseNumberChanged)` with a value updates the state correctly.
    @MainActor
    func test_receive_identity_licenseNumberChange_withValidValue() {
        subject.state.identityState.licenseNumber = ""
        subject.receive(.identityFieldChanged(.licenseNumberChanged("licenseNumber")))

        XCTAssertEqual(subject.state.identityState.licenseNumber, "licenseNumber")
    }

    /// `receive(_:)` with `.identityFieldChanged(.licenseNumberChanged)` without a value updates the state correctly.
    @MainActor
    func test_receive_identity_licenseNumberChange_withOutValidValue() {
        subject.state.identityState.licenseNumber = "licenseNumber"
        subject.receive(.identityFieldChanged(.licenseNumberChanged("")))

        XCTAssertEqual(subject.state.identityState.licenseNumber, "")
    }

    /// `receive(_:)` with `.identityFieldChanged(.emailChanged)` with a value updates the state correctly.
    @MainActor
    func test_receive_identity_emailChange_withValidValue() {
        subject.state.identityState.email = ""
        subject.receive(.identityFieldChanged(.emailChanged("email")))

        XCTAssertEqual(subject.state.identityState.email, "email")
    }

    /// `receive(_:)` with `.identityFieldChanged(.emailChanged)` without a value updates the state correctly.
    @MainActor
    func test_receive_identity_emailChange_withOutValidValue() {
        subject.state.identityState.email = "email"
        subject.receive(.identityFieldChanged(.emailChanged("")))

        XCTAssertEqual(subject.state.identityState.email, "")
    }

    /// `receive(_:)` with `.identityFieldChanged(.phoneNumberChanged)` with a value updates the state correctly.
    @MainActor
    func test_receive_identity_phoneChange_withValidValue() {
        subject.state.identityState.phone = ""
        subject.receive(.identityFieldChanged(.phoneNumberChanged("phone")))

        XCTAssertEqual(subject.state.identityState.phone, "phone")
    }

    /// `receive(_:)` with `.identityFieldChanged(.phoneNumberChanged)` without a value updates the state correctly.
    @MainActor
    func test_receive_identity_phoneChange_withOutValidValue() {
        subject.state.identityState.phone = "phone"
        subject.receive(.identityFieldChanged(.phoneNumberChanged("")))

        XCTAssertEqual(subject.state.identityState.phone, "")
    }

    /// `receive(_:)` with `.identityFieldChanged(.address1Changed)` with a value updates the state correctly.
    @MainActor
    func test_receive_identity_address1Change_withValidValue() {
        subject.state.identityState.address1 = ""
        subject.receive(.identityFieldChanged(.address1Changed("address1")))

        XCTAssertEqual(subject.state.identityState.address1, "address1")
    }

    /// `receive(_:)` with `.identityFieldChanged(.address1Changed)` without a value updates the state correctly.
    @MainActor
    func test_receive_identity_address1Change_withOutValidValue() {
        subject.state.identityState.address1 = "address1"
        subject.receive(.identityFieldChanged(.address1Changed("")))

        XCTAssertEqual(subject.state.identityState.address1, "")
    }

    /// `receive(_:)` with `.identityFieldChanged(.address2Changed)` with a value updates the state correctly.
    @MainActor
    func test_receive_identity_address2Change_withValidValue() {
        subject.state.identityState.address2 = ""
        subject.receive(.identityFieldChanged(.address2Changed("address2")))

        XCTAssertEqual(subject.state.identityState.address2, "address2")
    }

    /// `receive(_:)` with `.identityFieldChanged(.address2Changed)` without a value updates the state correctly.
    @MainActor
    func test_receive_identity_address2Change_withOutValidValue() {
        subject.state.identityState.address2 = "address2"
        subject.receive(.identityFieldChanged(.address2Changed("")))

        XCTAssertEqual(subject.state.identityState.address2, "")
    }

    /// `receive(_:)` with `.identityFieldChanged(.address3Changed)` with a value updates the state correctly.
    @MainActor
    func test_receive_identity_address3Change_withValidValue() {
        subject.state.identityState.address3 = ""
        subject.receive(.identityFieldChanged(.address3Changed("address3")))

        XCTAssertEqual(subject.state.identityState.address3, "address3")
    }

    /// `receive(_:)` with `.identityFieldChanged(.address3Changed)` without a value updates the state correctly.
    @MainActor
    func test_receive_identity_address3Change_withOutValidValue() {
        subject.state.identityState.address3 = "address3"
        subject.receive(.identityFieldChanged(.address3Changed("")))

        XCTAssertEqual(subject.state.identityState.address3, "")
    }

    /// `receive(_:)` with `.identityFieldChanged(.cityOrTownChanged)` with a value updates the state correctly.
    @MainActor
    func test_receive_identity_cityOrTownChange_withValidValue() {
        subject.state.identityState.cityOrTown = ""
        subject.receive(.identityFieldChanged(.cityOrTownChanged("cityOrTown")))

        XCTAssertEqual(subject.state.identityState.cityOrTown, "cityOrTown")
    }

    /// `receive(_:)` with `.identityFieldChanged(.cityOrTownChanged)` without a value updates the state correctly.
    @MainActor
    func test_receive_identity_cityOrTownChange_withOutValidValue() {
        subject.state.identityState.cityOrTown = "cityOrTown"
        subject.receive(.identityFieldChanged(.cityOrTownChanged("")))

        XCTAssertEqual(subject.state.identityState.cityOrTown, "")
    }

    /// `receive(_:)` with `.identityFieldChanged(.stateChanged)` with a value updates the state correctly.
    @MainActor
    func test_receive_identity_stateChange_withValidValue() {
        subject.state.identityState.state = ""
        subject.receive(.identityFieldChanged(.stateChanged("state")))

        XCTAssertEqual(subject.state.identityState.state, "state")
    }

    /// `receive(_:)` with `.identityFieldChanged(.stateChanged)` without
    ///  a value updates the state correctly.
    @MainActor
    func test_receive_identity_stateChange_withOutValidValue() {
        subject.state.identityState.state = "state"
        subject.receive(.identityFieldChanged(.stateChanged("")))

        XCTAssertEqual(subject.state.identityState.state, "")
    }

    /// `receive(_:)` with `.identityFieldChanged(.postalCodeChanged)` with a value updates the state correctly.
    @MainActor
    func test_receive_identity_postalCodeChange_withValidValue() {
        subject.state.identityState.state = ""
        subject.receive(.identityFieldChanged(.postalCodeChanged("55408")))

        XCTAssertEqual(subject.state.identityState.postalCode, "55408")
    }

    /// `receive(_:)` with `.identityFieldChanged(.postalCodeChanged)` without
    ///  a value updates the state correctly.
    @MainActor
    func test_receive_identity_postalCodeChange_withOutValidValue() {
        subject.state.identityState.postalCode = "55408"
        subject.receive(.identityFieldChanged(.postalCodeChanged("")))

        XCTAssertEqual(subject.state.identityState.postalCode, "")
    }

    /// `receive(_:)` with `.identityFieldChanged(.countryChanged)` with a value updates the state correctly.
    @MainActor
    func test_receive_identity_countryChange_withValidValue() {
        subject.state.identityState.country = ""
        subject.receive(.identityFieldChanged(.countryChanged("country")))

        XCTAssertEqual(subject.state.identityState.country, "country")
    }

    /// `receive(_:)` with `.identityFieldChanged(.countryChanged)` without a value updates the state correctly.
    @MainActor
    func test_receive_identity_countryChange_withOutValidValue() {
        subject.state.identityState.country = "country"
        subject.receive(.identityFieldChanged(.countryChanged("")))

        XCTAssertEqual(subject.state.identityState.country, "")
    }

    // MARK: Passport

    /// `receive(_:)` with `.passportFieldChanged(.birthPlaceChanged)` updates the state correctly.
    @MainActor
    func test_receive_passportFieldChanged_birthPlaceChanged() {
        subject.state.passportItemState.birthPlace = "Canada"
        subject.receive(.passportFieldChanged(.birthPlaceChanged("USA")))
        XCTAssertEqual(subject.state.passportItemState.birthPlace, "USA")
    }

    /// `receive(_:)` with `.passportFieldChanged(.givenNameChanged)` updates the state correctly.
    @MainActor
    func test_receive_passportFieldChanged_givenNameChanged() {
        subject.state.passportItemState.givenName = "Bit"
        subject.receive(.passportFieldChanged(.givenNameChanged("Mitchell")))
        XCTAssertEqual(subject.state.passportItemState.givenName, "Mitchell")
    }

    /// `receive(_:)` with `.passportFieldChanged(.issuingAuthorityChanged)` updates the state correctly.
    @MainActor
    func test_receive_passportFieldChanged_issuingAuthorityChanged() {
        subject.state.passportItemState.issuingAuthority = "Other"
        subject.receive(.passportFieldChanged(.issuingAuthorityChanged("U.S. Department of State")))
        XCTAssertEqual(subject.state.passportItemState.issuingAuthority, "U.S. Department of State")
    }

    /// `receive(_:)` with `.passportFieldChanged(.issuingCountryChanged)` updates the state correctly.
    @MainActor
    func test_receive_passportFieldChanged_issuingCountryChanged() {
        subject.state.passportItemState.issuingCountry = "Canada"
        subject.receive(.passportFieldChanged(.issuingCountryChanged("United States")))
        XCTAssertEqual(subject.state.passportItemState.issuingCountry, "United States")
    }

    /// `receive(_:)` with `.passportFieldChanged(.nationalIdentificationNumberChanged)` updates the state correctly.
    @MainActor
    func test_receive_passportFieldChanged_nationalIdentificationNumberChanged() {
        subject.state.passportItemState.nationalIdentificationNumber = "000"
        subject.receive(.passportFieldChanged(.nationalIdentificationNumberChanged("123456789")))
        XCTAssertEqual(subject.state.passportItemState.nationalIdentificationNumber, "123456789")
    }

    /// `receive(_:)` with `.passportFieldChanged(.nationalityChanged)` updates the state correctly.
    @MainActor
    func test_receive_passportFieldChanged_nationalityChanged() {
        subject.state.passportItemState.nationality = "Canadian"
        subject.receive(.passportFieldChanged(.nationalityChanged("USA")))
        XCTAssertEqual(subject.state.passportItemState.nationality, "USA")
    }

    /// `receive(_:)` with `.passportFieldChanged(.passportNumberChanged)` updates the state correctly.
    @MainActor
    func test_receive_passportFieldChanged_passportNumberChanged() {
        subject.state.passportItemState.passportNumber = "000"
        subject.receive(.passportFieldChanged(.passportNumberChanged("X12345678")))
        XCTAssertEqual(subject.state.passportItemState.passportNumber, "X12345678")
    }

    /// `receive(_:)` with `.passportFieldChanged(.passportTypeChanged)` updates the state correctly.
    @MainActor
    func test_receive_passportFieldChanged_passportTypeChanged() {
        subject.state.passportItemState.passportType = "Other"
        subject.receive(.passportFieldChanged(.passportTypeChanged("Regular/Tourist")))
        XCTAssertEqual(subject.state.passportItemState.passportType, "Regular/Tourist")
    }

    /// `receive(_:)` with `.passportFieldChanged(.sexChanged)` updates the state correctly.
    @MainActor
    func test_receive_passportFieldChanged_sexChanged() {
        subject.state.passportItemState.sex = "Female"
        subject.receive(.passportFieldChanged(.sexChanged("Male")))
        XCTAssertEqual(subject.state.passportItemState.sex, "Male")
    }

    /// `receive(_:)` with `.passportFieldChanged(.surnameChanged)` updates the state correctly.
    @MainActor
    func test_receive_passportFieldChanged_surnameChanged() {
        subject.state.passportItemState.surname = "Warden"
        subject.receive(.passportFieldChanged(.surnameChanged("Johnson")))
        XCTAssertEqual(subject.state.passportItemState.surname, "Johnson")
    }

    /// `receive(_:)` with `.passportFieldChanged(.toggleNationalIdentificationNumberVisibilityChanged)` updates
    /// the state correctly.
    @MainActor
    func test_receive_passportFieldChanged_toggleNationalIdentificationNumberVisibilityChanged() {
        subject.state.passportItemState.isNationalIdentificationNumberVisible = false
        subject.receive(.passportFieldChanged(.toggleNationalIdentificationNumberVisibilityChanged(true)))
        XCTAssertTrue(subject.state.passportItemState.isNationalIdentificationNumberVisible)

        subject.receive(.passportFieldChanged(.toggleNationalIdentificationNumberVisibilityChanged(false)))
        XCTAssertFalse(subject.state.passportItemState.isNationalIdentificationNumberVisible)
    }

    /// `receive(_:)` with `.passportFieldChanged(.togglePassportNumberVisibilityChanged)` updates the state
    /// correctly.
    @MainActor
    func test_receive_passportFieldChanged_togglePassportNumberVisibilityChanged() {
        subject.state.passportItemState.isPassportNumberVisible = false
        subject.receive(.passportFieldChanged(.togglePassportNumberVisibilityChanged(true)))
        XCTAssertTrue(subject.state.passportItemState.isPassportNumberVisible)

        subject.receive(.passportFieldChanged(.togglePassportNumberVisibilityChanged(false)))
        XCTAssertFalse(subject.state.passportItemState.isPassportNumberVisible)
    }

    /// `receive(_:)` with `.passportFieldChanged(.dateOfBirthChanged)` updates the state correctly.
    @MainActor
    func test_receive_passportFieldChanged_dateOfBirthChanged() {
        subject.receive(.passportFieldChanged(.dateOfBirthChanged(Date(year: 2025, month: 4, day: 20))))
        XCTAssertEqual(subject.state.passportItemState.dateOfBirth, Date(year: 2025, month: 4, day: 20))

        subject.receive(.passportFieldChanged(.dateOfBirthChanged(nil)))
        XCTAssertNil(subject.state.passportItemState.dateOfBirth)
    }

    /// `receive(_:)` with `.passportFieldChanged(.issueDateChanged)` updates the state correctly.
    @MainActor
    func test_receive_passportFieldChanged_issueDateChanged() {
        subject.receive(.passportFieldChanged(.issueDateChanged(Date(year: 2021, month: 8, day: 10))))
        XCTAssertEqual(subject.state.passportItemState.issueDate, Date(year: 2021, month: 8, day: 10))

        subject.receive(.passportFieldChanged(.issueDateChanged(nil)))
        XCTAssertNil(subject.state.passportItemState.issueDate)
    }

    /// `receive(_:)` with `.passportFieldChanged(.expirationDateChanged)` updates the state correctly.
    @MainActor
    func test_receive_passportFieldChanged_expirationDateChanged() {
        subject.receive(.passportFieldChanged(.expirationDateChanged(Date(year: 2026, month: 8, day: 10))))
        XCTAssertEqual(subject.state.passportItemState.expirationDate, Date(year: 2026, month: 8, day: 10))

        subject.receive(.passportFieldChanged(.expirationDateChanged(nil)))
        XCTAssertNil(subject.state.passportItemState.expirationDate)
    }

    /// `getter:rehydrationState` returns the proper state with the cipher id.
    @MainActor
    func test_rehydrationState() {
        subject.state = CipherItemState(existing: .fixture(id: "1"), hasPremium: false)!
        XCTAssertEqual(subject.rehydrationState?.target, .editCipher(cipherId: "1"))
    }

    /// `getter:rehydrationState` returns the proper state with the cipher id.
    @MainActor
    func test_rehydrationState_nil() {
        subject.state = CipherItemState(addItem: .login, hasPremium: false)
        XCTAssertNil(subject.rehydrationState?.target)
    }

    /// Receiving `.defaultUriMatchTypeChanged(.regularExpression)` shows an alert to confirm the change
    /// Confirming it updates the `defaultUriMatchType`
    @MainActor
    func test_receive_advancedUriMatchTypeSelected_confirm() async throws {
        subject.receive(.uriTypeChanged(.custom(.regularExpression), index: 0))
        try await waitForAsync {
            !self.coordinator.alertShown.isEmpty
        }
        let alert = try XCTUnwrap(coordinator.alertShown.last)
        XCTAssertEqual(coordinator.alertShown.last, Alert(
            title: Localizations.areYouSureYouWantToUseX(Localizations.regEx),
            message: Localizations.regularExpressionIsAnAdvancedOptionWithIncreasedRiskOfExposingCredentials,
            alertActions: [
                AlertAction(title: Localizations.cancel, style: .cancel),
                AlertAction(title: Localizations.yes, style: .default) { _ in },
            ],
        ))
        try await alert.tapAction(title: Localizations.yes)
        XCTAssertEqual(subject.state.loginState.uris[0].matchType, .custom(.regularExpression))
    }

    /// Receiving `.defaultUriMatchTypeChanged(.regularExpression)` shows an alert to confirm the change
    /// Canceling it keeps the `defaultUriMatchType` value
    @MainActor
    func test_receive_advancedUriMatchTypeSelected_cancel() async throws {
        subject.receive(.uriTypeChanged(.custom(.regularExpression), index: 0))
        try await waitForAsync {
            !self.coordinator.alertShown.isEmpty
        }
        let alert = try XCTUnwrap(coordinator.alertShown.last)
        XCTAssertEqual(coordinator.alertShown.last, Alert(
            title: Localizations.areYouSureYouWantToUseX(Localizations.regEx),
            message: Localizations.regularExpressionIsAnAdvancedOptionWithIncreasedRiskOfExposingCredentials,
            alertActions: [
                AlertAction(title: Localizations.cancel, style: .cancel),
                AlertAction(title: Localizations.yes, style: .default) { _ in },
            ],
        ))
        try await alert.tapAction(title: Localizations.cancel)

        XCTAssertEqual(subject.state.loginState.uris[0].matchType, .default)
    }

    /// `receive(_:)` with `.regularExpression` shows an alert for navigating to the web vault
    /// When `Learn more` is tapped on the alert navigates the user to the web app
    @MainActor
    func test_receive_advancedUriMatchTypeSelected_learnMore() async throws {
        subject.receive(.uriTypeChanged(.custom(.regularExpression), index: 0))
        try await waitForAsync {
            !self.coordinator.alertShown.isEmpty
        }
        let alert = try XCTUnwrap(coordinator.alertShown.last)
        try await alert.tapAction(title: Localizations.yes)
        let alertLearnMore = try XCTUnwrap(coordinator.alertShown.last)

        XCTAssertEqual(alertLearnMore, Alert(
            title: Localizations.keepYourCredentialsSecure,
            message: Localizations.learnMoreAboutHowToKeepCredentialsSecureWhenUsingX(Localizations.regEx),
            alertActions: [
                AlertAction(title: Localizations.close, style: .cancel),
                AlertAction(title: Localizations.learnMore, style: .default) { _ in },
            ],
        ))

        try await alertLearnMore.tapAction(title: Localizations.learnMore)
        XCTAssertEqual(subject.state.url, ExternalLinksConstants.uriMatchDetections)
    }

    /// `receive(_:)` with `.clearURL` clears the URL in the state.
    @MainActor
    func test_receive_clearURL() {
        subject.state.url = .example
        subject.receive(.clearUrl)
        XCTAssertNil(subject.state.url)
    }
}

// MARK: MockCipherItemOperationDelegate

class MockCipherItemOperationDelegate: CipherItemOperationDelegate {
    var itemAddedCalled = false
    var itemAddedShouldDismiss = true
    var itemAddedType: BitwardenShared.CipherType?
    var itemArchivedCalled = false
    var itemDeletedCalled = false
    var itemDismissedCalled = false
    var itemDismissedShouldDismiss = true
    var itemRestoredCalled = false
    var itemSoftDeletedCalled = false
    var itemUpdatedCalled = false
    var itemUpdatedShouldDismiss = true
    var itemUpdatedType: BitwardenShared.CipherType?
    var itemUnarchivedCalled = false
    var didFinishAddingItemId: String?
    var didFinishAddingItemType: BitwardenShared.CipherType?

    func itemAdded(type: BitwardenShared.CipherType) -> Bool {
        itemAddedCalled = true
        itemAddedType = type
        return itemAddedShouldDismiss
    }

    func itemArchived() {
        itemArchivedCalled = true
    }

    func itemDeleted() {
        itemDeletedCalled = true
    }

    func itemDismissed() -> Bool {
        itemDismissedCalled = true
        return itemDismissedShouldDismiss
    }

    func itemRestored() {
        itemRestoredCalled = true
    }

    func itemSoftDeleted() {
        itemSoftDeletedCalled = true
    }

    func itemUpdated(type: BitwardenShared.CipherType) -> Bool {
        itemUpdatedCalled = true
        itemUpdatedType = type
        return itemUpdatedShouldDismiss
    }

    func itemUnarchived() {
        itemUnarchivedCalled = true
    }

    func didFinishAddingItem(id: String, type: BitwardenShared.CipherType) {
        didFinishAddingItemId = id
        didFinishAddingItemType = type
    }
}
