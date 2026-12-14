// swiftlint:disable:this file_name
import BitwardenKit
import BitwardenKitMocks
import BitwardenResources
import BitwardenSdk
import SwiftUI
import ViewInspector
import ViewInspectorTestHelpers
import XCTest

@testable import BitwardenShared
@testable import BitwardenSharedMocks

// MARK: - AddEditItemViewTests

class AddEditItemViewTests: BitwardenTestCase { // swiftlint:disable:this type_body_length
    // MARK: Properties

    var processor: MockProcessor<AddEditItemState, AddEditItemAction, AddEditItemEffect>!
    var subject: AddEditItemView!

    // MARK: Setup & Teardown

    override func setUp() {
        super.setUp()
        processor = MockProcessor(
            state: CipherItemState(
                hasPremium: true,
            ),
        )
        processor.state.ownershipOptions = [.personal(displayName: "user@bitwarden.com")]
        let store = Store(processor: processor)
        subject = AddEditItemView(store: store)
    }

    override func tearDown() {
        super.tearDown()
        processor = nil
        subject = nil
    }

    // MARK: Tests

    /// Tapping the add website button dispatches the `.newUriPressed` action.
    @MainActor
    func test_addWebsiteButton_tap() throws {
        let button = try subject.inspect().find(button: Localizations.addWebsite)
        try button.tap()
        XCTAssertEqual(processor.dispatchedActions.last, .newUriPressed)
    }

    /// The item menu labels Attachments and Archive as included in the trial while the user's
    /// reverse Premium trial is running.
    @MainActor
    func test_includedInYourTrial_itemMenu() throws {
        processor.state = try XCTUnwrap(CipherItemState(existing: .fixture(id: "1"), hasPremium: true))
        XCTAssertThrowsError(try subject.inspect().find(text: Localizations.includedInYourTrial))

        processor.state.isPremiumTrialActive = true
        let labels = try subject.inspect().findAll(ViewType.Text.self) { text in
            try text.string() == Localizations.includedInYourTrial
        }
        XCTAssertEqual(labels.count, 2)
    }

    /// Tapping the cancel button dispatches the `.dismissPressed` action.
    @MainActor
    func test_cancelButton_tap() throws {
        let button = try subject.inspect().findCancelToolbarButton()
        try button.tap()
        XCTAssertEqual(processor.dispatchedActions.last, .dismissPressed)
    }

    /// Tapping the check password button performs the `.checkPassword` effect.
    @MainActor
    func test_checkPasswordButton_tap() async throws {
        let button = try subject.inspect().find(asyncButton: Localizations.checkPasswordForDataBreaches)
        try await button.tap()

        XCTAssertEqual(processor.effects.last, .checkPasswordPressed)
    }

    /// Tapping the copy totp button performs the `.copyTotp` effect.
    @MainActor
    func test_copyTotpButton_tap() async throws {
        processor.state.loginState.totpState = LoginTOTPState("JBSWY3DPEHPK3PXP")

        let button = try subject.inspect().find(asyncButtonWithAccessibilityLabel: Localizations.copyTotp)
        try await button.tap()

        XCTAssertEqual(processor.effects.last, .copyTotpPressed)
    }

    /// Tapping the remove passkey button dispatches the `.removePasskeyPressed` action.
    @MainActor
    func test_removePasskeyButton_tap() throws {
        processor.state.loginState.fido2Credentials = [
            .fixture(creationDate: Date(timeIntervalSince1970: 1_710_494_110)),
        ]

        let button = try subject.inspect().find(
            buttonWithAccessibilityLabel: Localizations.removePasskey,
        )
        try button.tap()
        XCTAssertEqual(processor.dispatchedActions.last, .removePasskeyPressed)
    }

    /// Tapping the dismiss button in the learn new login  action card sends the
    /// `.dismissNewLoginActionCard` effect.
    @MainActor
    func test_learnNewLoginActionCard_visible_tapDismiss() async throws {
        processor.state = CipherItemState(
            hasPremium: true,
        )
        processor.state.isLearnNewLoginActionCardEligible = true
        let actionCard = try subject.inspect().find(actionCard: Localizations.learnAboutNewLogins)

        let button = try actionCard.find(asyncButton: Localizations.dismiss)
        try await button.tap()
        XCTAssertEqual(processor.effects, [.dismissNewLoginActionCard])
    }

    /// Tapping the 'Get started' button in the learn new login  action card sends the
    /// `.showLearnNewLoginGuidedTour` effect.
    @MainActor
    func test_learnNewLoginActionCard_visible_tapGetStarted() async throws {
        processor.state = CipherItemState(
            hasPremium: true,
        )
        processor.state.isLearnNewLoginActionCardEligible = true
        let actionCard = try subject.inspect().find(actionCard: Localizations.learnAboutNewLogins)

        let button = try actionCard.find(asyncButton: Localizations.getStarted)
        try await button.tap()
        XCTAssertEqual(processor.effects, [.showLearnNewLoginGuidedTour])
    }

    /// With the windows-desktop-autotype-ga feature flag disabled, desktop app URIs are shown as
    /// editable website URIs, without the desktop app autofill footer.
    @MainActor
    func test_desktopAppURI_flagDisabled() throws {
        processor.state.loginState.uris = [
            UriState(id: "desktop", uri: DesktopAutotypePairingURI.fixtureURI),
        ]

        XCTAssertThrowsError(try subject.inspect().find(viewWithAccessibilityIdentifier: "DesktopAppRow"))
        XCTAssertThrowsError(try subject.inspect().find(DesktopAppAutofillFooter.self))

        let textField = try subject.inspect().find(bitwardenTextField: Localizations.websiteURI)
        XCTAssertEqual(try textField.inputBinding().wrappedValue, DesktopAutotypePairingURI.fixtureURI)
        try textField.inputBinding().wrappedValue = "https://example.com"
        XCTAssertEqual(processor.dispatchedActions.last, .uriChanged("https://example.com", index: 0))
    }

    /// A desktop app URI is shown disabled, without a remove button, when the user can only view
    /// the item.
    @MainActor
    func test_desktopAppURI_readOnly() throws {
        var state = CipherItemState(
            existing: .loginFixture(
                edit: false,
                login: .fixture(uris: [.fixture(uri: DesktopAutotypePairingURI.fixtureURI)]),
            ),
            hasPremium: true,
        )!
        state.loginState.isAutotypeGAFeatureFlagEnabled = true
        processor.state = state
        XCTAssertFalse(processor.state.loginState.editView)
        XCTAssertTrue(processor.state.isReadOnly)

        let row = try subject.inspect().find(viewWithAccessibilityIdentifier: "DesktopAppRow")
        XCTAssertTrue(row.isDisabled())
        XCTAssertThrowsError(
            try subject.inspect().find(
                buttonWithAccessibilityLabel: Localizations.removeDesktopAppX("Microsoft Teams"),
            ),
        )
    }

    /// A desktop app URI that isn't a valid pairing is shown as "Invalid app pairing" with a
    /// message explaining how to fix it, and can be removed.
    @MainActor
    func test_desktopAppURI_invalidPairing() throws {
        processor.state.loginState.isAutotypeGAFeatureFlagEnabled = true
        processor.state.loginState.uris = [
            UriState(id: "desktop", uri: "desktopapp://autotype?version=2.0.0&data=abc"),
        ]

        let row = try subject.inspect().find(viewWithAccessibilityIdentifier: "DesktopAppRow")
        XCTAssertNoThrow(try row.find(text: Localizations.invalidAppPairing))
        XCTAssertNoThrow(try row.find(text: Localizations.thisPairingCantBeReadDescriptionLong))

        let button = try row.find(
            buttonWithAccessibilityLabel: Localizations.removeDesktopAppX(Localizations.invalidAppPairing),
        )
        try button.tap()
        XCTAssertEqual(processor.dispatchedActions.last, .removeUriPressed(id: "desktop"))
    }

    /// A desktop app URI is shown as a desktop app with a remove button, rather than as an editable
    /// website with a match detection menu. Tapping the remove button dispatches the
    /// `.removeUriPressed` action with the URI's ID.
    @MainActor
    func test_desktopAppURIRemoveButton_tap() throws {
        processor.state.loginState.isAutotypeGAFeatureFlagEnabled = true
        processor.state.loginState.uris = [
            UriState(id: "website", uri: "https://example.com"),
            UriState(id: "desktop", uri: DesktopAutotypePairingURI.fixtureURI),
        ]

        XCTAssertNoThrow(try subject.inspect().find(DesktopAppAutofillFooter.self))
        let desktopAppRows = try subject.inspect().findAll { view in
            try view.accessibilityIdentifier() == "DesktopAppRow"
        }
        XCTAssertEqual(desktopAppRows.count, 1)
        XCTAssertThrowsError(try desktopAppRows[0].find(ViewType.TextField.self))
        XCTAssertThrowsError(try desktopAppRows[0].find(viewWithAccessibilityIdentifier: "LoginUriOptionsButton"))

        // Only the website URI is shown as an editable field with a match detection menu.
        let uriFields = try subject.inspect().findAll { view in
            try view.accessibilityIdentifier() == "LoginUriEntry"
        }
        XCTAssertEqual(uriFields.count, 1)
        let optionsButtons = try subject.inspect().findAll { view in
            try view.accessibilityIdentifier() == "LoginUriOptionsButton"
        }
        XCTAssertEqual(optionsButtons.count, 1)

        let button = try desktopAppRows[0].find(
            buttonWithAccessibilityLabel: Localizations.removeDesktopAppX("Microsoft Teams"),
        )
        try button.tap()
        XCTAssertEqual(processor.dispatchedActions.last, .removeUriPressed(id: "desktop"))
    }

    /// Tapping the dismiss button dispatches the `.dismissPressed` action.
    @MainActor
    func test_dismissButton_tap() throws {
        processor.state = CipherItemState(
            existing: CipherView.loginFixture(),
            hasPremium: true,
        )!
        let button = try subject.inspect().findCancelToolbarButton()
        try button.tap()
        XCTAssertEqual(processor.dispatchedActions.last, .dismissPressed)
    }

    /// Tapping the favorite button dispatches the `.favoriteChanged(_:)` action.
    @MainActor
    func test_favoriteButton_tap() throws {
        let button = try subject.inspect().find(buttonWithAccessibilityLabel: Localizations.favorite)

        processor.state.isFavoriteOn = false
        try button.tap()
        XCTAssertEqual(processor.dispatchedActions.last, .favoriteChanged(true))

        processor.state.isFavoriteOn = true
        try button.tap()
        XCTAssertEqual(processor.dispatchedActions.last, .favoriteChanged(false))
    }

    /// Updating the folder text field dispatches the `.folderChanged()` action.
    @MainActor
    func test_folderTextField_updateValue() throws {
        let folder = FolderView.fixture(name: "Folder")
        let menuField = try subject.inspect().find(bitwardenMenuField: Localizations.folder)
        try menuField.select(newValue: DefaultableType<FolderView>.custom(folder))
        XCTAssertEqual(processor.dispatchedActions.last, .folderChanged(.custom(folder)))
    }

    /// Updating the folder text field dispatches the `.folderChanged()` action when the
    /// `vfo1-foundation` feature flag is enabled.
    @MainActor
    func test_folderTextField_updateValue_vfo1FoundationEnabled() throws {
        processor.state.isVfo1FoundationFeatureFlagEnabled = true
        let folder = FolderView.fixture(name: "Folder")
        let menuField = try subject.inspect().find(bitwardenMenuField: Localizations.myFolder)
        try menuField.select(newValue: DefaultableType<FolderView>.custom(folder))
        XCTAssertEqual(processor.dispatchedActions.last, .folderChanged(.custom(folder)))
    }

    /// Tapping the generate password button dispatches the `.generatePasswordPressed` action.
    @MainActor
    func test_generatePasswordButton_tap() throws {
        let button = try subject.inspect().find(
            buttonWithAccessibilityLabel: Localizations.generatePassword,
        )
        try button.tap()
        XCTAssertEqual(processor.dispatchedActions.last, .generatePasswordPressed)
    }

    /// Tapping the generate username button dispatches the `.generateUsernamePressed` action.
    @MainActor
    func test_generateUsernameButton_tap() throws {
        let button = try subject.inspect().find(
            buttonWithAccessibilityLabel: Localizations.generateUsername,
        )
        try button.tap()
        XCTAssertEqual(processor.dispatchedActions.last, .generateUsernamePressed)
    }

    /// Tapping the master password re-prompt toggle dispatches the `.masterPasswordRePromptChanged(_:)` action.
    @MainActor
    func test_masterPasswordRePromptToggle_tap() throws {
        if #available(iOS 16.0, macOS 13.0, tvOS 16.0, watchOS 9.0, *) {
            throw XCTSkip("Unable to run test in iOS 16, keep an eye on ViewInspector to see if it gets updated.")
        }
        processor.state.isAdditionalOptionsExpanded = true
        processor.state.isMasterPasswordRePromptOn = false
        let toggle = try subject.inspect().find(toggleWithAccessibilityLabel: Localizations.passwordPrompt)
        try toggle.tap()
        XCTAssertEqual(processor.dispatchedActions.last, .masterPasswordRePromptChanged(true))
    }

    /// The master password re-prompt info button's image has an accessibility label, which names
    /// the custom accessibility action exposed on the toggle.
    @MainActor
    func test_masterPasswordRePromptToggle_infoButton_accessibility() throws {
        processor.state.isAdditionalOptionsExpanded = true
        XCTAssertNoThrow(try subject.inspect().find(ViewType.Image.self) { image in
            try image.accessibilityLabel().string() == Localizations.masterPasswordRePromptHelp
        })
    }

    /// Updating the name text field dispatches the `.nameChanged()` action.
    @MainActor
    func test_nameTextField_updateValue() throws {
        let textField = try subject.inspect().find(bitwardenTextField: Localizations.itemNameRequired)
        try textField.inputBinding().wrappedValue = "text"
        XCTAssertEqual(processor.dispatchedActions.last, .nameChanged("text"))
    }

    /// Tapping the new custom field button dispatches the `.newCustomFieldPressed` action.
    @MainActor
    func test_newCustomFieldButton_tap() throws {
        processor.state.isAdditionalOptionsExpanded = true
        let button = try subject.inspect().find(button: Localizations.newCustomField)
        try button.tap()
        XCTAssertEqual(processor.dispatchedActions.last, .customField(.newCustomFieldPressed))
    }

    /// Tapping the new folder button dispatches the `.addFolder` action.
    @MainActor
    func test_newFolder_tap() throws {
        let button = try subject.inspect().find(button: Localizations.addFolder)
        try button.tap()
        XCTAssertEqual(processor.dispatchedActions.last, .addFolder)
    }

    /// Updating the notes text field dispatches the `.notesChanged()` action.
    @MainActor
    func test_notesTextField_updateValue() throws {
        processor.state.isAdditionalOptionsExpanded = true
        let textField = try subject.inspect().find(
            type: BitwardenUITextViewType.self,
            accessibilityLabel: Localizations.notes,
        )
        try textField.inputBinding().wrappedValue = "text"
        XCTAssertEqual(processor.dispatchedActions.last, .notesChanged("text"))
    }

    /// Updating the owner menu dispatches the `.ownerChanged()` action.
    @MainActor
    func test_ownerTextField_updateValue() throws {
        let organizationOwner = CipherOwner.organization(id: "1", name: "Bitwarden Organization")
        processor.state.ownershipOptions = [
            CipherOwner.personal(displayName: "user@bitwarden.com"),
            organizationOwner,
        ]
        let menu = try subject.inspect().find(bitwardenMenuField: processor.state.ownerFieldTitle)
        try menu.select(newValue: organizationOwner)
        XCTAssertEqual(processor.dispatchedActions.last, .ownerChanged(organizationOwner))
    }

    /// Updating the password text field dispatches the `.passwordChanged()` action.
    @MainActor
    func test_passwordTextField_updateValue() throws {
        let textField = try subject.inspect().find(bitwardenTextField: Localizations.password)
        try textField.inputBinding().wrappedValue = "text"
        XCTAssertEqual(processor.dispatchedActions.last, .passwordChanged("text"))
    }

    /// Tapping the password visibility button dispatches the `.togglePasswordVisibilityChanged(_:)` action.
    @MainActor
    func test_passwordVisibilityButton_tap_withPasswordNotVisible() throws {
        processor.state.loginState.isPasswordVisible = false
        let button = try subject.inspect()
            .find(bitwardenTextField: Localizations.password)
            .find(buttonWithAccessibilityLabel: Localizations.passwordIsNotVisibleTapToShow)
        try button.tap()
        XCTAssertEqual(processor.dispatchedActions.last, .togglePasswordVisibilityChanged(true))
    }

    /// Tapping the password visibility button dispatches the `.togglePasswordVisibilityChanged(_:)` action.
    @MainActor
    func test_passwordVisibilityButton_tap_withPasswordVisible() throws {
        processor.state.loginState.isPasswordVisible = true
        let button = try subject.inspect()
            .find(bitwardenTextField: Localizations.password)
            .find(buttonWithAccessibilityLabel: Localizations.passwordIsVisibleTapToHide)
        try button.tap()
        XCTAssertEqual(processor.dispatchedActions.last, .togglePasswordVisibilityChanged(false))
    }

    /// Tapping the save button performs the `.savePressed` effect when adding a new cipher.
    @MainActor
    func test_saveButton_tapAdd() async throws {
        let button = try subject.inspect().findSaveToolbarButton()
        try await button.tap()

        XCTAssertEqual(processor.effects.last, .savePressed)
    }

    /// Tapping the save button performs the `.savePressed` effect when editing an existing cipher.
    @MainActor
    func test_saveButton_tapEdit() async throws {
        processor.state = CipherItemState(existing: .fixture(), hasPremium: false)!
        let button = try subject.inspect().findSaveToolbarButton()
        try await button.tap()

        XCTAssertEqual(processor.effects.last, .savePressed)
    }

    /// Tapping the set up authenticator key button dispatches the `.setupTotpPressed` action.
    @MainActor
    func test_setupTotpButton_noKey_tap() async throws {
        let button = try subject.inspect().find(asyncButton: Localizations.setUpAuthenticatorKey)
        try await button.tap()
        XCTAssertEqual(processor.effects.last, .setupTotpPressed)
    }

    /// Tapping the set up authenticator button dispatches the `.setupTotpPressed` action.
    @MainActor
    func test_setupTotpButton_withKey_tap() async throws {
        processor.state.loginState.totpState = LoginTOTPState("JBSWY3DPEHPK3PXP")

        let button = try subject.inspect().find(asyncButton: Localizations.setUpAuthenticatorKey)
        try await button.tap()

        XCTAssertEqual(processor.effects.last, .setupTotpPressed)
    }

    /// Selecting a new value with the uri match type picker dispatches the `.uriTypeChanged` action.
    /// is selected.
    @MainActor
    func test_uriMatchTypePicker_select() throws {
        processor.state.loginState.uris = [
            UriState(
                id: "id",
                matchType: .default,
                uri: "uri",
            ),
        ]

        let picker = try subject.inspect().find(picker: Localizations.matchDetection)
        try picker.select(value: DefaultableType<BitwardenShared.UriMatchType>.custom(.host))
        XCTAssertEqual(processor.dispatchedActions.last, .uriTypeChanged(.custom(.host), index: 0))
    }

    /// Tapping the uri remove button dispatches the `.removeUriPressed` action.
    @MainActor
    func test_uriRemoveButton_tap() throws {
        processor.state.loginState.uris = [
            UriState(
                id: "id",
                matchType: .default,
                uri: "uri",
            ),
        ]

        let button = try subject.inspect().find(button: Localizations.remove)
        try button.tap()
        XCTAssertEqual(processor.dispatchedActions.last, .removeUriPressed(id: "id"))
    }

    /// Updating the uri text field dispatches the `.uriChanged()` action.
    @MainActor
    func test_uriTextField_updateValue() throws {
        processor.state.loginState.uris = [
            UriState(
                id: "id",
                matchType: .default,
                uri: "uri",
            ),
        ]

        let textField = try subject.inspect().find(bitwardenTextField: Localizations.websiteURI)
        try textField.inputBinding().wrappedValue = "text"
        XCTAssertEqual(processor.dispatchedActions.last, .uriChanged("text", index: 0))
    }

    /// Updating the name text field dispatches the `.usernameChanged()` action.
    @MainActor
    func test_usernameTextField_updateValue() throws {
        let textField = try subject.inspect().find(bitwardenTextField: Localizations.username)
        try textField.inputBinding().wrappedValue = "text"
        XCTAssertEqual(processor.dispatchedActions.last, .usernameChanged("text"))
    }

    /// Updating the name text field dispatches the `.identityFieldChanged(.userNameChanged())` action.
    @MainActor
    func test_identity_titleMenu_updateValue() throws {
        processor.state.type = .identity
        let menuField = try subject.inspect().find(bitwardenMenuField: Localizations.title)
        try menuField.select(newValue: DefaultableType.custom(TitleType.ms))
        XCTAssertEqual(processor.dispatchedActions.last, .identityFieldChanged(.titleChanged(.custom(.ms))))
    }

    /// Updating the name text field dispatches the `.identityFieldChanged(.firstNameChanged())` action.
    @MainActor
    func test_firstNameTextField_updateValue() throws {
        processor.state.type = .identity
        let textField = try subject.inspect().find(bitwardenTextField: Localizations.firstName)
        try textField.inputBinding().wrappedValue = "text"
        XCTAssertEqual(processor.dispatchedActions.last, .identityFieldChanged(.firstNameChanged("text")))
    }

    /// Updating the name text field dispatches the `.identityFieldChanged(.lastNameChanged())` action.
    @MainActor
    func test_lastNameTextField_updateValue() throws {
        processor.state.type = .identity
        let textField = try subject.inspect().find(bitwardenTextField: Localizations.lastName)
        try textField.inputBinding().wrappedValue = "text"
        XCTAssertEqual(processor.dispatchedActions.last, .identityFieldChanged(.lastNameChanged("text")))
    }

    /// Updating the name text field dispatches the `.identityFieldChanged(.middleNameChanged())` action.
    @MainActor
    func test_middleNameTextField_updateValue() throws {
        processor.state.type = .identity
        let textField = try subject.inspect().find(bitwardenTextField: Localizations.middleName)
        try textField.inputBinding().wrappedValue = "text"
        XCTAssertEqual(processor.dispatchedActions.last, .identityFieldChanged(.middleNameChanged("text")))
    }

    /// Updating the name text field dispatches the `.identityFieldChanged(.userNameChanged())` action.
    @MainActor
    func test_identity_userNameTextField_updateValue() throws {
        processor.state.type = .identity
        let textField = try subject.inspect().find(bitwardenTextField: Localizations.username)
        try textField.inputBinding().wrappedValue = "text"
        XCTAssertEqual(processor.dispatchedActions.last, .identityFieldChanged(.userNameChanged("text")))
    }

    /// Updating the name text field dispatches the `.identityFieldChanged(.companyChanged())` action.
    @MainActor
    func test_companyTextField_updateValue() throws {
        processor.state.type = .identity
        let textField = try subject.inspect().find(bitwardenTextField: Localizations.company)
        try textField.inputBinding().wrappedValue = "text"
        XCTAssertEqual(processor.dispatchedActions.last, .identityFieldChanged(.companyChanged("text")))
    }

    /// Updating the name text field dispatches the `.identityFieldChanged(.socialSecurityNumberChanged())` action.
    @MainActor
    func test_socialSecurityNumberTextField_updateValue() throws {
        processor.state.type = .identity
        let textField = try subject.inspect().find(bitwardenTextField: Localizations.ssn)
        try textField.inputBinding().wrappedValue = "text"
        XCTAssertEqual(processor.dispatchedActions.last, .identityFieldChanged(.socialSecurityNumberChanged("text")))
    }

    /// Updating the name text field dispatches the `.identityFieldChanged(.passportNumberChanged())` action.
    @MainActor
    func test_passportNumberTextField_updateValue() throws {
        processor.state.type = .identity
        let textField = try subject.inspect().find(bitwardenTextField: Localizations.passportNumber)
        try textField.inputBinding().wrappedValue = "text"
        XCTAssertEqual(processor.dispatchedActions.last, .identityFieldChanged(.passportNumberChanged("text")))
    }

    /// Updating the name text field dispatches the `.identityFieldChanged(.licenseNumberChanged())` action.
    @MainActor
    func test_licenseNumberTextField_updateValue() throws {
        processor.state.type = .identity
        let textField = try subject.inspect().find(bitwardenTextField: Localizations.licenseNumber)
        try textField.inputBinding().wrappedValue = "text"
        XCTAssertEqual(processor.dispatchedActions.last, .identityFieldChanged(.licenseNumberChanged("text")))
    }

    /// Updating the name text field dispatches the `.identityFieldChanged(.emailChanged())` action.
    @MainActor
    func test_emailTextField_updateValue() throws {
        processor.state.type = .identity
        let textField = try subject.inspect().find(bitwardenTextField: Localizations.email)
        try textField.inputBinding().wrappedValue = "text"
        XCTAssertEqual(processor.dispatchedActions.last, .identityFieldChanged(.emailChanged("text")))
    }

    /// Updating the name text field dispatches the `.identityFieldChanged(.phoneNumberChanged())` action.
    @MainActor
    func test_phoneTextField_updateValue() throws {
        processor.state.type = .identity
        let textField = try subject.inspect().find(bitwardenTextField: Localizations.phone)
        try textField.inputBinding().wrappedValue = "text"
        XCTAssertEqual(processor.dispatchedActions.last, .identityFieldChanged(.phoneNumberChanged("text")))
    }

    /// Updating the name text field dispatches the `.identityFieldChanged(.address1Changed())` action.
    @MainActor
    func test_address1TextField_updateValue() throws {
        processor.state.type = .identity
        let textField = try subject.inspect().find(bitwardenTextField: Localizations.address1)
        try textField.inputBinding().wrappedValue = "text"
        XCTAssertEqual(processor.dispatchedActions.last, .identityFieldChanged(.address1Changed("text")))
    }

    /// Updating the name text field dispatches the `.identityFieldChanged(.address2Changed())` action.
    @MainActor
    func test_address2TextField_updateValue() throws {
        processor.state.type = .identity
        let textField = try subject.inspect().find(bitwardenTextField: Localizations.address2)
        try textField.inputBinding().wrappedValue = "text"
        XCTAssertEqual(processor.dispatchedActions.last, .identityFieldChanged(.address2Changed("text")))
    }

    /// Updating the name text field dispatches the `.identityFieldChanged(.address3Changed())` action.
    @MainActor
    func test_address3TextField_updateValue() throws {
        processor.state.type = .identity
        let textField = try subject.inspect().find(bitwardenTextField: Localizations.address3)
        try textField.inputBinding().wrappedValue = "text"
        XCTAssertEqual(processor.dispatchedActions.last, .identityFieldChanged(.address3Changed("text")))
    }

    /// Updating the name text field dispatches the `.identityFieldChanged(.cityOrTownChanged())` action.
    @MainActor
    func test_cityOrTownTextField_updateValue() throws {
        processor.state.type = .identity
        let textField = try subject.inspect().find(bitwardenTextField: Localizations.cityTown)
        try textField.inputBinding().wrappedValue = "text"
        XCTAssertEqual(processor.dispatchedActions.last, .identityFieldChanged(.cityOrTownChanged("text")))
    }

    /// Updating the name text field dispatches the `.identityFieldChanged(.stateChanged())` action.
    @MainActor
    func test_stateTextField_updateValue() throws {
        processor.state.type = .identity
        let textField = try subject.inspect().find(bitwardenTextField: Localizations.stateProvince)
        try textField.inputBinding().wrappedValue = "text"
        XCTAssertEqual(processor.dispatchedActions.last, .identityFieldChanged(.stateChanged("text")))
    }

    /// Updating the name text field dispatches the `.identityFieldChanged(.postalCodeChanged())` action.
    @MainActor
    func test_postalCodeTextField_updateValue() throws {
        processor.state.type = .identity
        let textField = try subject.inspect().find(bitwardenTextField: Localizations.zipPostalCode)
        try textField.inputBinding().wrappedValue = "text"
        XCTAssertEqual(processor.dispatchedActions.last, .identityFieldChanged(.postalCodeChanged("text")))
    }

    /// Updating the name text field dispatches the `.identityFieldChanged(.countryChanged())` action.
    @MainActor
    func test_countryTextField_updateValue() throws {
        processor.state.type = .identity
        let textField = try subject.inspect().find(bitwardenTextField: Localizations.country)
        try textField.inputBinding().wrappedValue = "text"
        XCTAssertEqual(processor.dispatchedActions.last, .identityFieldChanged(.countryChanged("text")))
    }

    // MARK: Driver's License

    /// Updating the first name field dispatches the `.driversLicenseFieldChanged(.firstNameChanged())` action.
    @MainActor
    func test_driversLicense_firstNameTextField_updateValue() throws {
        processor.state.type = .driversLicense
        let textField = try subject.inspect().find(bitwardenTextField: Localizations.firstName)
        try textField.inputBinding().wrappedValue = "text"
        XCTAssertEqual(processor.dispatchedActions.last, .driversLicenseFieldChanged(.firstNameChanged("text")))
    }

    /// Updating the middle name field dispatches the `.driversLicenseFieldChanged(.middleNameChanged())` action.
    @MainActor
    func test_driversLicense_middleNameTextField_updateValue() throws {
        processor.state.type = .driversLicense
        let textField = try subject.inspect().find(bitwardenTextField: Localizations.middleName)
        try textField.inputBinding().wrappedValue = "text"
        XCTAssertEqual(processor.dispatchedActions.last, .driversLicenseFieldChanged(.middleNameChanged("text")))
    }

    /// Updating the last name field dispatches the `.driversLicenseFieldChanged(.lastNameChanged())` action.
    @MainActor
    func test_driversLicense_lastNameTextField_updateValue() throws {
        processor.state.type = .driversLicense
        let textField = try subject.inspect().find(bitwardenTextField: Localizations.lastName)
        try textField.inputBinding().wrappedValue = "text"
        XCTAssertEqual(processor.dispatchedActions.last, .driversLicenseFieldChanged(.lastNameChanged("text")))
    }

    /// Updating the license number field dispatches the
    /// `.driversLicenseFieldChanged(.licenseNumberChanged())` action.
    @MainActor
    func test_driversLicense_licenseNumberTextField_updateValue() throws {
        processor.state.type = .driversLicense
        let textField = try subject.inspect().find(bitwardenTextField: Localizations.licenseNumber)
        try textField.inputBinding().wrappedValue = "text"
        XCTAssertEqual(processor.dispatchedActions.last, .driversLicenseFieldChanged(.licenseNumberChanged("text")))
    }

    /// Updating the issuing country field dispatches the
    /// `.driversLicenseFieldChanged(.issuingCountryChanged())` action.
    @MainActor
    func test_driversLicense_issuingCountryTextField_updateValue() throws {
        processor.state.type = .driversLicense
        let textField = try subject.inspect().find(bitwardenTextField: Localizations.issuingCountry)
        try textField.inputBinding().wrappedValue = "text"
        XCTAssertEqual(processor.dispatchedActions.last, .driversLicenseFieldChanged(.issuingCountryChanged("text")))
    }

    /// Updating the issuing state field dispatches the
    /// `.driversLicenseFieldChanged(.issuingStateChanged())` action.
    @MainActor
    func test_driversLicense_issuingStateTextField_updateValue() throws {
        processor.state.type = .driversLicense
        let textField = try subject.inspect().find(bitwardenTextField: Localizations.issuingStateProvince)
        try textField.inputBinding().wrappedValue = "text"
        XCTAssertEqual(processor.dispatchedActions.last, .driversLicenseFieldChanged(.issuingStateChanged("text")))
    }

    /// Updating the issuing authority field dispatches the
    /// `.driversLicenseFieldChanged(.issuingAuthorityChanged())` action.
    @MainActor
    func test_driversLicense_issuingAuthorityTextField_updateValue() throws {
        processor.state.type = .driversLicense
        let textField = try subject.inspect().find(bitwardenTextField: Localizations.issuingAuthority)
        try textField.inputBinding().wrappedValue = "text"
        XCTAssertEqual(
            processor.dispatchedActions.last,
            .driversLicenseFieldChanged(.issuingAuthorityChanged("text")),
        )
    }

    /// Updating the license class field dispatches the
    /// `.driversLicenseFieldChanged(.licenseClassChanged())` action.
    @MainActor
    func test_driversLicense_licenseClassTextField_updateValue() throws {
        processor.state.type = .driversLicense
        let textField = try subject.inspect().find(bitwardenTextField: Localizations.licenseClass)
        try textField.inputBinding().wrappedValue = "text"
        XCTAssertEqual(processor.dispatchedActions.last, .driversLicenseFieldChanged(.licenseClassChanged("text")))
    }

    /// Tapping the license number visibility button dispatches the
    /// `.driversLicenseFieldChanged(.toggleLicenseNumberVisibilityChanged())` action when the number is not visible.
    @MainActor
    func test_driversLicense_licenseNumberVisibilityButton_tap_whenNotVisible() throws {
        processor.state.type = .driversLicense
        processor.state.driversLicenseItemState.isLicenseNumberVisible = false
        let button = try subject.inspect()
            .find(bitwardenTextField: Localizations.licenseNumber)
            .find(buttonWithAccessibilityLabel: Localizations.fieldValueIsNotVisibleTapToShow(
                Localizations.licenseNumber,
            ))
        try button.tap()
        XCTAssertEqual(
            processor.dispatchedActions.last,
            .driversLicenseFieldChanged(.toggleLicenseNumberVisibilityChanged(true)),
        )
    }

    /// Tapping the license number visibility button dispatches the
    /// `.driversLicenseFieldChanged(.toggleLicenseNumberVisibilityChanged())` action when the number is visible.
    @MainActor
    func test_driversLicense_licenseNumberVisibilityButton_tap_whenVisible() throws {
        processor.state.type = .driversLicense
        processor.state.driversLicenseItemState.isLicenseNumberVisible = true
        let button = try subject.inspect()
            .find(bitwardenTextField: Localizations.licenseNumber)
            .find(buttonWithAccessibilityLabel: Localizations.fieldValueIsVisibleTapToHide(
                Localizations.licenseNumber,
            ))
        try button.tap()
        XCTAssertEqual(
            processor.dispatchedActions.last,
            .driversLicenseFieldChanged(.toggleLicenseNumberVisibilityChanged(false)),
        )
    }

    /// The date of birth field shows the currently selected date.
    @MainActor
    func test_driversLicense_dateOfBirthField_showsSelectedDate() throws {
        processor.state.type = .driversLicense
        processor.state.driversLicenseItemState.dateOfBirth = Date(year: 1989, month: 8, day: 1)

        let picker = try subject.inspect().find(dateFieldPicker: Localizations.dateOfBirth)
        XCTAssertEqual(try picker.inputBinding().wrappedValue, Date(year: 1989, month: 8, day: 1))
    }

    /// Selecting a date of birth dispatches the `.driversLicenseFieldChanged(.dateOfBirthChanged())` action.
    @MainActor
    func test_driversLicense_dateOfBirthField_updateValue() throws {
        processor.state.type = .driversLicense
        let picker = try subject.inspect().find(dateFieldPicker: Localizations.dateOfBirth)
        let newDate = Date(year: 1989, month: 8, day: 1)
        try picker.inputBinding().wrappedValue = newDate
        XCTAssertEqual(processor.dispatchedActions.last, .driversLicenseFieldChanged(.dateOfBirthChanged(newDate)))
    }

    /// The issue date field shows the currently selected date.
    @MainActor
    func test_driversLicense_issueDateField_showsSelectedDate() throws {
        processor.state.type = .driversLicense
        processor.state.driversLicenseItemState.issueDate = Date(year: 2019, month: 8, day: 1)

        let picker = try subject.inspect().find(dateFieldPicker: Localizations.issueDate)
        XCTAssertEqual(try picker.inputBinding().wrappedValue, Date(year: 2019, month: 8, day: 1))
    }

    /// Selecting an issue date dispatches the `.driversLicenseFieldChanged(.issueDateChanged())` action.
    @MainActor
    func test_driversLicense_issueDateField_updateValue() throws {
        processor.state.type = .driversLicense
        let picker = try subject.inspect().find(dateFieldPicker: Localizations.issueDate)
        let newDate = Date(year: 2019, month: 8, day: 1)
        try picker.inputBinding().wrappedValue = newDate
        XCTAssertEqual(processor.dispatchedActions.last, .driversLicenseFieldChanged(.issueDateChanged(newDate)))
    }

    /// The expiration date field shows the currently selected date.
    @MainActor
    func test_driversLicense_expirationDateField_showsSelectedDate() throws {
        processor.state.type = .driversLicense
        processor.state.driversLicenseItemState.expirationDate = Date(year: 2029, month: 8, day: 1)

        let picker = try subject.inspect().find(dateFieldPicker: Localizations.expirationDate)
        XCTAssertEqual(try picker.inputBinding().wrappedValue, Date(year: 2029, month: 8, day: 1))
    }

    /// Selecting an expiration date dispatches the `.driversLicenseFieldChanged(.expirationDateChanged())` action.
    @MainActor
    func test_driversLicense_expirationDateField_updateValue() throws {
        processor.state.type = .driversLicense
        let picker = try subject.inspect().find(dateFieldPicker: Localizations.expirationDate)
        let newDate = Date(year: 2029, month: 8, day: 1)
        try picker.inputBinding().wrappedValue = newDate
        XCTAssertEqual(processor.dispatchedActions.last, .driversLicenseFieldChanged(.expirationDateChanged(newDate)))
    }

    // MARK: Passport

    /// Updating the first name field dispatches the `.passportFieldChanged(.givenNameChanged())` action.
    @MainActor
    func test_passport_givenNameTextField_updateValue() throws {
        processor.state.type = .passport
        let textField = try subject.inspect().find(bitwardenTextField: Localizations.firstName)
        try textField.inputBinding().wrappedValue = "text"
        XCTAssertEqual(processor.dispatchedActions.last, .passportFieldChanged(.givenNameChanged("text")))
    }

    /// Updating the last name field dispatches the `.passportFieldChanged(.surnameChanged())` action.
    @MainActor
    func test_passport_surnameTextField_updateValue() throws {
        processor.state.type = .passport
        let textField = try subject.inspect().find(bitwardenTextField: Localizations.lastName)
        try textField.inputBinding().wrappedValue = "text"
        XCTAssertEqual(processor.dispatchedActions.last, .passportFieldChanged(.surnameChanged("text")))
    }

    /// Updating the sex field dispatches the `.passportFieldChanged(.sexChanged())` action.
    @MainActor
    func test_passport_sexTextField_updateValue() throws {
        processor.state.type = .passport
        let textField = try subject.inspect().find(bitwardenTextField: Localizations.sex)
        try textField.inputBinding().wrappedValue = "text"
        XCTAssertEqual(processor.dispatchedActions.last, .passportFieldChanged(.sexChanged("text")))
    }

    /// Updating the birth place field dispatches the `.passportFieldChanged(.birthPlaceChanged())` action.
    @MainActor
    func test_passport_birthPlaceTextField_updateValue() throws {
        processor.state.type = .passport
        let textField = try subject.inspect().find(bitwardenTextField: Localizations.birthPlace)
        try textField.inputBinding().wrappedValue = "text"
        XCTAssertEqual(processor.dispatchedActions.last, .passportFieldChanged(.birthPlaceChanged("text")))
    }

    /// Updating the nationality field dispatches the `.passportFieldChanged(.nationalityChanged())` action.
    @MainActor
    func test_passport_nationalityTextField_updateValue() throws {
        processor.state.type = .passport
        let textField = try subject.inspect().find(bitwardenTextField: Localizations.nationality)
        try textField.inputBinding().wrappedValue = "text"
        XCTAssertEqual(processor.dispatchedActions.last, .passportFieldChanged(.nationalityChanged("text")))
    }

    /// Updating the passport number field dispatches the `.passportFieldChanged(.passportNumberChanged())` action.
    @MainActor
    func test_passport_passportNumberTextField_updateValue() throws {
        processor.state.type = .passport
        let textField = try subject.inspect().find(bitwardenTextField: Localizations.passportNumber)
        try textField.inputBinding().wrappedValue = "text"
        XCTAssertEqual(processor.dispatchedActions.last, .passportFieldChanged(.passportNumberChanged("text")))
    }

    /// Updating the passport type field dispatches the `.passportFieldChanged(.passportTypeChanged())` action.
    @MainActor
    func test_passport_passportTypeTextField_updateValue() throws {
        processor.state.type = .passport
        let textField = try subject.inspect().find(bitwardenTextField: Localizations.passportType)
        try textField.inputBinding().wrappedValue = "text"
        XCTAssertEqual(processor.dispatchedActions.last, .passportFieldChanged(.passportTypeChanged("text")))
    }

    /// Updating the national identification number field dispatches the
    /// `.passportFieldChanged(.nationalIdentificationNumberChanged())` action.
    @MainActor
    func test_passport_nationalIdentificationNumberTextField_updateValue() throws {
        processor.state.type = .passport
        let textField = try subject.inspect().find(bitwardenTextField: Localizations.nationalIdentificationNumber)
        try textField.inputBinding().wrappedValue = "text"
        XCTAssertEqual(
            processor.dispatchedActions.last,
            .passportFieldChanged(.nationalIdentificationNumberChanged("text")),
        )
    }

    /// Updating the issuing country field dispatches the `.passportFieldChanged(.issuingCountryChanged())` action.
    @MainActor
    func test_passport_issuingCountryTextField_updateValue() throws {
        processor.state.type = .passport
        let textField = try subject.inspect().find(bitwardenTextField: Localizations.issuingCountry)
        try textField.inputBinding().wrappedValue = "text"
        XCTAssertEqual(processor.dispatchedActions.last, .passportFieldChanged(.issuingCountryChanged("text")))
    }

    /// Updating the issuing authority field dispatches the
    /// `.passportFieldChanged(.issuingAuthorityChanged())` action.
    @MainActor
    func test_passport_issuingAuthorityTextField_updateValue() throws {
        processor.state.type = .passport
        let textField = try subject.inspect().find(bitwardenTextField: Localizations.issuingAuthorityOffice)
        try textField.inputBinding().wrappedValue = "text"
        XCTAssertEqual(processor.dispatchedActions.last, .passportFieldChanged(.issuingAuthorityChanged("text")))
    }

    /// Tapping the passport number visibility button dispatches the
    /// `.passportFieldChanged(.togglePassportNumberVisibilityChanged())` action when the number is not visible.
    @MainActor
    func test_passport_passportNumberVisibilityButton_tap_whenNotVisible() throws {
        processor.state.type = .passport
        processor.state.passportItemState.isPassportNumberVisible = false
        let button = try subject.inspect()
            .find(bitwardenTextField: Localizations.passportNumber)
            .find(buttonWithAccessibilityLabel: Localizations.passwordIsNotVisibleTapToShow)
        try button.tap()
        XCTAssertEqual(
            processor.dispatchedActions.last,
            .passportFieldChanged(.togglePassportNumberVisibilityChanged(true)),
        )
    }

    /// Tapping the passport number visibility button dispatches the
    /// `.passportFieldChanged(.togglePassportNumberVisibilityChanged())` action when the number is visible.
    @MainActor
    func test_passport_passportNumberVisibilityButton_tap_whenVisible() throws {
        processor.state.type = .passport
        processor.state.passportItemState.isPassportNumberVisible = true
        let button = try subject.inspect()
            .find(bitwardenTextField: Localizations.passportNumber)
            .find(buttonWithAccessibilityLabel: Localizations.passwordIsVisibleTapToHide)
        try button.tap()
        XCTAssertEqual(
            processor.dispatchedActions.last,
            .passportFieldChanged(.togglePassportNumberVisibilityChanged(false)),
        )
    }

    /// Tapping the national identification number visibility button dispatches the
    /// `.passportFieldChanged(.toggleNationalIdentificationNumberVisibilityChanged())` action when not visible.
    @MainActor
    func test_passport_nationalIdentificationNumberVisibilityButton_tap_whenNotVisible() throws {
        processor.state.type = .passport
        processor.state.passportItemState.isNationalIdentificationNumberVisible = false
        let button = try subject.inspect()
            .find(bitwardenTextField: Localizations.nationalIdentificationNumber)
            .find(buttonWithAccessibilityLabel: Localizations.passwordIsNotVisibleTapToShow)
        try button.tap()
        XCTAssertEqual(
            processor.dispatchedActions.last,
            .passportFieldChanged(.toggleNationalIdentificationNumberVisibilityChanged(true)),
        )
    }

    /// Tapping the national identification number visibility button dispatches the
    /// `.passportFieldChanged(.toggleNationalIdentificationNumberVisibilityChanged())` action when visible.
    @MainActor
    func test_passport_nationalIdentificationNumberVisibilityButton_tap_whenVisible() throws {
        processor.state.type = .passport
        processor.state.passportItemState.isNationalIdentificationNumberVisible = true
        let button = try subject.inspect()
            .find(bitwardenTextField: Localizations.nationalIdentificationNumber)
            .find(buttonWithAccessibilityLabel: Localizations.passwordIsVisibleTapToHide)
        try button.tap()
        XCTAssertEqual(
            processor.dispatchedActions.last,
            .passportFieldChanged(.toggleNationalIdentificationNumberVisibilityChanged(false)),
        )
    }

    /// The date of birth field shows the currently selected date.
    @MainActor
    func test_passport_dateOfBirthField_showsSelectedDate() throws {
        processor.state.type = .passport
        processor.state.passportItemState.dateOfBirth = Date(year: 2025, month: 4, day: 20)

        let picker = try subject.inspect().find(dateFieldPicker: Localizations.dateOfBirth)
        XCTAssertEqual(try picker.inputBinding().wrappedValue, Date(year: 2025, month: 4, day: 20))
    }

    /// Selecting a date of birth dispatches the `.passportFieldChanged(.dateOfBirthChanged())` action.
    @MainActor
    func test_passport_dateOfBirthField_updateValue() throws {
        processor.state.type = .passport
        let picker = try subject.inspect().find(dateFieldPicker: Localizations.dateOfBirth)
        let newDate = Date(year: 2025, month: 4, day: 20)
        try picker.inputBinding().wrappedValue = newDate
        XCTAssertEqual(processor.dispatchedActions.last, .passportFieldChanged(.dateOfBirthChanged(newDate)))
    }

    /// The issue date field shows the currently selected date.
    @MainActor
    func test_passport_issueDateField_showsSelectedDate() throws {
        processor.state.type = .passport
        processor.state.passportItemState.issueDate = Date(year: 2021, month: 8, day: 10)

        let picker = try subject.inspect().find(dateFieldPicker: Localizations.issueDate)
        XCTAssertEqual(try picker.inputBinding().wrappedValue, Date(year: 2021, month: 8, day: 10))
    }

    /// Selecting an issue date dispatches the `.passportFieldChanged(.issueDateChanged())` action.
    @MainActor
    func test_passport_issueDateField_updateValue() throws {
        processor.state.type = .passport
        let picker = try subject.inspect().find(dateFieldPicker: Localizations.issueDate)
        let newDate = Date(year: 2021, month: 8, day: 10)
        try picker.inputBinding().wrappedValue = newDate
        XCTAssertEqual(processor.dispatchedActions.last, .passportFieldChanged(.issueDateChanged(newDate)))
    }

    /// The expiration date field shows the currently selected date.
    @MainActor
    func test_passport_expirationDateField_showsSelectedDate() throws {
        processor.state.type = .passport
        processor.state.passportItemState.expirationDate = Date(year: 2026, month: 8, day: 10)

        let picker = try subject.inspect().find(dateFieldPicker: Localizations.expirationDate)
        XCTAssertEqual(try picker.inputBinding().wrappedValue, Date(year: 2026, month: 8, day: 10))
    }

    /// Selecting an expiration date dispatches the `.passportFieldChanged(.expirationDateChanged())` action.
    @MainActor
    func test_passport_expirationDateField_updateValue() throws {
        processor.state.type = .passport
        let picker = try subject.inspect().find(dateFieldPicker: Localizations.expirationDate)
        let newDate = Date(year: 2026, month: 8, day: 10)
        try picker.inputBinding().wrappedValue = newDate
        XCTAssertEqual(processor.dispatchedActions.last, .passportFieldChanged(.expirationDateChanged(newDate)))
    }

    // MARK: Private

    /// Creates a `CipherItemState` for an SSH key item.
    /// - Parameters:
    ///   - canViewPrivateKey: Whether the private key can be viewed.
    ///   - isPrivateKeyVisible: Whether the private key is visible.
    /// - Returns: The `CipherItemState` for SSH key item.
    private func sshKeyCipherItemState(canViewPrivateKey: Bool, isPrivateKeyVisible: Bool) -> CipherItemState {
        var state = CipherItemState(
            existing: .fixture(
                id: "fake-id",
            ),
            hasPremium: true,
        )!
        state.name = "Example"
        state.type = .sshKey
        state.sshKeyState = SSHKeyItemState(
            canViewPrivateKey: canViewPrivateKey,
            isPrivateKeyVisible: isPrivateKeyVisible,
            privateKey: "ajsdfopij1ZXCVZXC12312QW",
            publicKey: "ssh-ed25519 AAAAA/asdjfoiwejrpo23323j23ASdfas",
            keyFingerprint: "SHA-256:2qwer233ADJOIq1adfweqe21321qw",
        )
        return state
    }
} // swiftlint:disable:this file_length
