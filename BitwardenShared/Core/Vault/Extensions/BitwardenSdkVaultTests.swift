// swiftlint:disable:this file_name
// swiftlint:disable file_length

import BitwardenKit
import BitwardenKitMocks
import BitwardenSdk
import XCTest

@testable import BitwardenShared
@testable import BitwardenSharedMocks

// MARK: - BitwardenSdk.CipherType

class BitwardenSdkVaultBitwardenCipherTypeTests: BitwardenTestCase {
    // MARK: Tests

    /// `init(type:)` initializes the SDK cipher type based on the cipher type.
    func test_init_byCipherType() {
        XCTAssertEqual(BitwardenSdk.CipherType(.login), .login)
        XCTAssertEqual(BitwardenSdk.CipherType(.card), .card)
        XCTAssertEqual(BitwardenSdk.CipherType(.identity), .identity)
        XCTAssertEqual(BitwardenSdk.CipherType(.secureNote), .secureNote)
        XCTAssertEqual(BitwardenSdk.CipherType(.sshKey), .sshKey)
        XCTAssertEqual(BitwardenSdk.CipherType(.bankAccount), .bankAccount)
        XCTAssertEqual(BitwardenSdk.CipherType(.driversLicense), .driversLicense)
        XCTAssertEqual(BitwardenSdk.CipherType(.passport), .passport)
    }
}

// MARK: - AttachmentView

class BitwardenSdkVaultAttachmentViewTests: BitwardenTestCase {
    // MARK: Tests

    /// `fileExtension` returns the file name's extension without lowercasing it.
    func test_fileExtension() {
        XCTAssertEqual(AttachmentView.fixture(fileName: "photo.PNG").fileExtension, "PNG")
        XCTAssertEqual(AttachmentView.fixture(fileName: "archive.tar.gz").fileExtension, "gz")
    }

    /// `fileExtension` returns `nil` when the file name has no extension or is `nil`.
    func test_fileExtension_nil() {
        XCTAssertNil(AttachmentView.fixture(fileName: "photo").fileExtension)
        XCTAssertNil(AttachmentView.fixture(fileName: "photo.").fileExtension)
        XCTAssertNil(AttachmentView.fixture(fileName: ".hidden").fileExtension)
        XCTAssertNil(AttachmentView.fixture(fileName: nil).fileExtension)
    }

    /// `isGif` returns `true` for file names with a GIF extension, regardless of case.
    func test_isGif_true() {
        XCTAssertTrue(AttachmentView.fixture(fileName: "cat.gif").isGif)
        XCTAssertTrue(AttachmentView.fixture(fileName: "cat.GIF").isGif)
    }

    /// `isGif` returns `false` for non-GIF extensions, no extension, or a `nil` file name.
    func test_isGif_false() {
        XCTAssertFalse(AttachmentView.fixture(fileName: "photo.png").isGif)
        XCTAssertFalse(AttachmentView.fixture(fileName: "gif").isGif)
        XCTAssertFalse(AttachmentView.fixture(fileName: nil).isGif)
    }

    /// `isImage` returns `true` for file names with a recognized image extension, regardless of case.
    func test_isImage_true() {
        for ext in ["jpg", "jpeg", "png", "gif", "webp", "heic", "heif"] {
            XCTAssertTrue(AttachmentView.fixture(fileName: "photo.\(ext)").isImage)
            XCTAssertTrue(AttachmentView.fixture(fileName: "photo.\(ext.uppercased())").isImage)
        }
    }

    /// `isImage` returns `false` for non-image extensions, no extension, or a `nil` file name.
    func test_isImage_false() {
        XCTAssertFalse(AttachmentView.fixture(fileName: "statement.pdf").isImage)
        XCTAssertFalse(AttachmentView.fixture(fileName: "photo").isImage)
        XCTAssertFalse(AttachmentView.fixture(fileName: "photo.png.").isImage)
        XCTAssertFalse(AttachmentView.fixture(fileName: nil).isImage)
    }

    /// `isLargeFile` returns `true` for an attachment at or above the large file size.
    func test_isLargeFile_true() {
        XCTAssertTrue(AttachmentView.fixture(size: "\(Constants.largeFileSize)", sizeName: "10 MB").isLargeFile)
        XCTAssertTrue(AttachmentView.fixture(size: "11000000", sizeName: "11 MB").isLargeFile)
    }

    /// `isLargeFile` returns `true` for a large attachment even when it has no size name.
    func test_isLargeFile_trueWithoutSizeName() {
        XCTAssertTrue(AttachmentView.fixture(size: "11000000", sizeName: nil).isLargeFile)
    }

    /// `isLargeFile` returns `false` for an attachment below the large file size, or without a size.
    func test_isLargeFile_false() {
        XCTAssertFalse(AttachmentView.fixture(size: "\(Constants.largeFileSize - 1)", sizeName: "10 MB").isLargeFile)
        XCTAssertFalse(AttachmentView.fixture(size: nil, sizeName: "11 MB").isLargeFile)
    }
}

// MARK: - Cipher

class BitwardenSdkVaultCipherTests: BitwardenTestCase {
    // MARK: Tests

    /// `init(responseModel:)` throws an `UnknownEnumValueError` for a `CipherDetailsResponseModel`
    /// with an unrecognized type.
    func test_init_fromCipherDetailsResponseModel_unknownType() {
        var responseModel = CipherDetailsResponseModel.fixture(id: "1")
        responseModel.$type = .unknown(99)

        XCTAssertThrowsError(try Cipher(responseModel: responseModel)) { error in
            XCTAssertEqual(
                error as? UnknownEnumValueError,
                UnknownEnumValueError(enumName: "CipherType", rawValue: "99", itemId: "1"),
            )
        }
    }

    /// `init(responseModel:)` inits the correct Cipher from CipherDetailsResponseModel with `.sshKey` type.
    func test_init_fromCipherDetailsResponseModelWithSSHKey() throws {
        let responseModel = CipherDetailsResponseModel.fixture(
            id: "1",
            sshKey: .fixture(),
            type: .sshKey,
        )
        let cipher = try Cipher(responseModel: responseModel)
        XCTAssertEqual(cipher.id, responseModel.id)
        XCTAssertEqual(Int(cipher.type.rawValue), responseModel.type?.rawValue)
        XCTAssertEqual(cipher.sshKey?.publicKey, responseModel.sshKey?.publicKey)
        XCTAssertEqual(cipher.sshKey?.privateKey, responseModel.sshKey?.privateKey)
        XCTAssertEqual(cipher.sshKey?.fingerprint, responseModel.sshKey?.keyFingerprint)
    }

    /// `init(cipherMiniResponseModel:collectionIds:originalCipher:)` throws an
    /// `UnknownEnumValueError` for a `CipherMiniResponseModel` with an unrecognized type.
    func test_init_fromCipherMiniResponseModel_unknownType() throws {
        let json = """
        {
          "creationDate": "2023-08-10T08:33:45.3457421Z",
          "id": "1",
          "organizationUseTotp": false,
          "revisionDate": "2023-08-10T08:33:45.3457421Z",
          "type": 99
        }
        """
        let responseModel = try CipherMiniResponseModel.decoder.decode(
            CipherMiniResponseModel.self,
            from: Data(json.utf8),
        )

        XCTAssertThrowsError(
            try Cipher(cipherMiniResponseModel: responseModel, collectionIds: [], originalCipher: nil),
        ) { error in
            XCTAssertEqual(
                error as? UnknownEnumValueError,
                UnknownEnumValueError(enumName: "CipherType", rawValue: "99", itemId: "1"),
            )
        }
    }
}

// MARK: - CipherDetailsResponseModel

class BitwardenSdkVaultCipherDetailsResponseModelTests: BitwardenTestCase {
    // MARK: Tests

    /// `init(cipher:)` Inits a cipher details response model from an SDK cipher without id throws.
    func test_init_fromSdkNoIdThrows() throws {
        let cipher = Cipher.fixture(
            id: nil,
        )
        XCTAssertThrowsError(try CipherDetailsResponseModel(cipher: cipher))
    }

    /// `init(cipher:)` Inits a cipher details response model from an SDK cipher that is an SSH key.
    func test_init_fromSdkCipherSSHKey() throws {
        let cipher = Cipher.fixture(
            id: "1",
            sshKey: .fixture(),
            type: .sshKey,
        )
        let responseModel = try CipherDetailsResponseModel(cipher: cipher)
        XCTAssertEqual(responseModel.id, cipher.id)
        XCTAssertEqual(responseModel.sshKey?.privateKey, cipher.sshKey?.privateKey)
        XCTAssertEqual(responseModel.sshKey?.publicKey, cipher.sshKey?.publicKey)
        XCTAssertEqual(responseModel.sshKey?.keyFingerprint, cipher.sshKey?.fingerprint)
    }
}

// MARK: - CipherListViewType

class BitwardenSdkCipherListViewTypeTests: BitwardenTestCase {
    // MARK: Tests

    /// `isBankAccount` returns whether the type is a bank account.
    func test_isBankAccount() {
        XCTAssertTrue(
            CipherListViewType.bankAccount(BankAccountListView(accountNumber: nil, accountType: nil)).isBankAccount,
        )
        XCTAssertFalse(CipherListViewType.login(.fixture()).isBankAccount)
        XCTAssertFalse(CipherListViewType.card(.init(brand: nil)).isBankAccount)
        XCTAssertFalse(CipherListViewType.identity.isBankAccount)
        XCTAssertFalse(CipherListViewType.secureNote.isBankAccount)
        XCTAssertFalse(CipherListViewType.sshKey.isBankAccount)
    }

    /// `isLogin` returns whether the type is a login.
    func test_isLogin() {
        XCTAssertTrue(CipherListViewType.login(.fixture()).isLogin)
        XCTAssertFalse(CipherListViewType.card(.init(brand: nil)).isLogin)
        XCTAssertFalse(CipherListViewType.identity.isLogin)
        XCTAssertFalse(CipherListViewType.secureNote.isLogin)
        XCTAssertFalse(CipherListViewType.sshKey.isLogin)
    }

    /// `loginListView` returns the `LoginListView` when the type is `.login`.
    func test_loginListView() {
        let expectedResult = LoginListView.fixture(fido2Credentials: [.fixture()], hasFido2: true)
        XCTAssertEqual(
            CipherListViewType.login(expectedResult).loginListView,
            expectedResult,
        )
        XCTAssertNil(CipherListViewType.card(.init(brand: nil)).loginListView)
        XCTAssertNil(CipherListViewType.identity.loginListView)
        XCTAssertNil(CipherListViewType.secureNote.loginListView)
        XCTAssertNil(CipherListViewType.sshKey.loginListView)
    }
}

// MARK: - CipherBankAccountModel

class BitwardenSdkVaultCipherBankAccountModelTests: BitwardenTestCase {
    // MARK: Tests

    /// `init(bankAccount:)` Inits cipher bank account model from the SDK one.
    func test_init_fromSdkBankAccount() {
        let model = CipherBankAccountModel(
            bankAccount: .init(
                bankName: "bankName",
                nameOnAccount: "nameOnAccount",
                accountType: "accountType",
                accountNumber: "accountNumber",
                routingNumber: "routingNumber",
                branchNumber: "branchNumber",
                pin: "pin",
                swiftCode: "swiftCode",
                iban: "iban",
                bankContactPhone: "bankContactPhone",
            ),
        )

        XCTAssertEqual(model.accountNumber, "accountNumber")
        XCTAssertEqual(model.accountType, "accountType")
        XCTAssertEqual(model.bankContactPhone, "bankContactPhone")
        XCTAssertEqual(model.bankName, "bankName")
        XCTAssertEqual(model.branchNumber, "branchNumber")
        XCTAssertEqual(model.iban, "iban")
        XCTAssertEqual(model.nameOnAccount, "nameOnAccount")
        XCTAssertEqual(model.pin, "pin")
        XCTAssertEqual(model.routingNumber, "routingNumber")
        XCTAssertEqual(model.swiftCode, "swiftCode")
    }

    /// `BankAccount.init(cipherBankAccountModel:)` round-trips all 10 fields from the API model back
    /// into the SDK type.
    func test_init_fromCipherBankAccountModel() {
        let model = CipherBankAccountModel(
            bankAccount: .init(
                bankName: "bankName",
                nameOnAccount: "nameOnAccount",
                accountType: "accountType",
                accountNumber: "accountNumber",
                routingNumber: "routingNumber",
                branchNumber: "branchNumber",
                pin: "pin",
                swiftCode: "swiftCode",
                iban: "iban",
                bankContactPhone: "bankContactPhone",
            ),
        )

        let bankAccount = BitwardenSdk.BankAccount(cipherBankAccountModel: model)

        XCTAssertEqual(bankAccount.bankName, "bankName")
        XCTAssertEqual(bankAccount.nameOnAccount, "nameOnAccount")
        XCTAssertEqual(bankAccount.accountType, "accountType")
        XCTAssertEqual(bankAccount.accountNumber, "accountNumber")
        XCTAssertEqual(bankAccount.routingNumber, "routingNumber")
        XCTAssertEqual(bankAccount.branchNumber, "branchNumber")
        XCTAssertEqual(bankAccount.pin, "pin")
        XCTAssertEqual(bankAccount.swiftCode, "swiftCode")
        XCTAssertEqual(bankAccount.iban, "iban")
        XCTAssertEqual(bankAccount.bankContactPhone, "bankContactPhone")
    }
}

// MARK: - CipherDriversLicenseModel

class BitwardenSdkVaultCipherDriversLicenseModelTests: BitwardenTestCase {
    // MARK: Tests

    /// `init(driversLicense:)` Inits cipher driver's license model from the SDK one.
    func test_init_fromSdkDriversLicense() {
        let model = CipherDriversLicenseModel(
            driversLicense: .init(
                firstName: "firstName",
                middleName: "middleName",
                lastName: "lastName",
                dateOfBirth: "dateOfBirth",
                licenseNumber: "licenseNumber",
                issuingCountry: "issuingCountry",
                issuingState: "issuingState",
                issueDate: "issueDate",
                expirationDate: "expirationDate",
                issuingAuthority: "issuingAuthority",
                licenseClass: "licenseClass",
            ),
        )

        XCTAssertEqual(model.dateOfBirth, "dateOfBirth")
        XCTAssertEqual(model.expirationDate, "expirationDate")
        XCTAssertEqual(model.firstName, "firstName")
        XCTAssertEqual(model.issueDate, "issueDate")
        XCTAssertEqual(model.issuingAuthority, "issuingAuthority")
        XCTAssertEqual(model.issuingCountry, "issuingCountry")
        XCTAssertEqual(model.issuingState, "issuingState")
        XCTAssertEqual(model.lastName, "lastName")
        XCTAssertEqual(model.licenseClass, "licenseClass")
        XCTAssertEqual(model.licenseNumber, "licenseNumber")
        XCTAssertEqual(model.middleName, "middleName")
    }

    /// `DriversLicense.init(cipherDriversLicenseModel:)` round-trips all 11 fields, including the raw
    /// date strings, from the API model back into the SDK type.
    func test_init_fromCipherDriversLicenseModel() {
        let model = CipherDriversLicenseModel(
            driversLicense: .init(
                firstName: "firstName",
                middleName: "middleName",
                lastName: "lastName",
                dateOfBirth: "dateOfBirth",
                licenseNumber: "licenseNumber",
                issuingCountry: "issuingCountry",
                issuingState: "issuingState",
                issueDate: "issueDate",
                expirationDate: "expirationDate",
                issuingAuthority: "issuingAuthority",
                licenseClass: "licenseClass",
            ),
        )

        let driversLicense = BitwardenSdk.DriversLicense(cipherDriversLicenseModel: model)

        XCTAssertEqual(driversLicense.firstName, "firstName")
        XCTAssertEqual(driversLicense.middleName, "middleName")
        XCTAssertEqual(driversLicense.lastName, "lastName")
        XCTAssertEqual(driversLicense.dateOfBirth, "dateOfBirth")
        XCTAssertEqual(driversLicense.licenseNumber, "licenseNumber")
        XCTAssertEqual(driversLicense.issuingCountry, "issuingCountry")
        XCTAssertEqual(driversLicense.issuingState, "issuingState")
        XCTAssertEqual(driversLicense.issueDate, "issueDate")
        XCTAssertEqual(driversLicense.expirationDate, "expirationDate")
        XCTAssertEqual(driversLicense.issuingAuthority, "issuingAuthority")
        XCTAssertEqual(driversLicense.licenseClass, "licenseClass")
    }
}

// MARK: - CipherPassportModel

class BitwardenSdkVaultCipherPassportModelTests: BitwardenTestCase {
    // MARK: Tests

    /// `init(passport:)` Inits cipher passport model from the SDK one.
    func test_init_fromSdkPassport() {
        let model = CipherPassportModel(
            passport: .init(
                surname: "surname",
                givenName: "givenName",
                dateOfBirth: "dateOfBirth",
                sex: "sex",
                birthPlace: "birthPlace",
                nationality: "nationality",
                issuingCountry: "issuingCountry",
                passportNumber: "passportNumber",
                passportType: "passportType",
                nationalIdentificationNumber: "nationalIdentificationNumber",
                issuingAuthority: "issuingAuthority",
                issueDate: "issueDate",
                expirationDate: "expirationDate",
            ),
        )

        XCTAssertEqual(model.birthPlace, "birthPlace")
        XCTAssertEqual(model.dateOfBirth, "dateOfBirth")
        XCTAssertEqual(model.expirationDate, "expirationDate")
        XCTAssertEqual(model.givenName, "givenName")
        XCTAssertEqual(model.issueDate, "issueDate")
        XCTAssertEqual(model.issuingAuthority, "issuingAuthority")
        XCTAssertEqual(model.issuingCountry, "issuingCountry")
        XCTAssertEqual(model.nationalIdentificationNumber, "nationalIdentificationNumber")
        XCTAssertEqual(model.nationality, "nationality")
        XCTAssertEqual(model.passportNumber, "passportNumber")
        XCTAssertEqual(model.passportType, "passportType")
        XCTAssertEqual(model.sex, "sex")
        XCTAssertEqual(model.surname, "surname")
    }

    /// `init(cipherPassportModel:)` inits the SDK passport from the cipher passport model.
    func test_init_fromCipherPassportModel() {
        let model = CipherPassportModel(
            birthPlace: "birthPlace",
            dateOfBirth: "dateOfBirth",
            expirationDate: "expirationDate",
            givenName: "givenName",
            issueDate: "issueDate",
            issuingAuthority: "issuingAuthority",
            issuingCountry: "issuingCountry",
            nationalIdentificationNumber: "nationalIdentificationNumber",
            nationality: "nationality",
            passportNumber: "passportNumber",
            passportType: "passportType",
            sex: "sex",
            surname: "surname",
        )

        let passport = BitwardenSdk.Passport(cipherPassportModel: model)

        XCTAssertEqual(passport.surname, "surname")
        XCTAssertEqual(passport.givenName, "givenName")
        XCTAssertEqual(passport.dateOfBirth, "dateOfBirth")
        XCTAssertEqual(passport.sex, "sex")
        XCTAssertEqual(passport.birthPlace, "birthPlace")
        XCTAssertEqual(passport.nationality, "nationality")
        XCTAssertEqual(passport.issuingCountry, "issuingCountry")
        XCTAssertEqual(passport.passportNumber, "passportNumber")
        XCTAssertEqual(passport.passportType, "passportType")
        XCTAssertEqual(passport.nationalIdentificationNumber, "nationalIdentificationNumber")
        XCTAssertEqual(passport.issuingAuthority, "issuingAuthority")
        XCTAssertEqual(passport.issueDate, "issueDate")
        XCTAssertEqual(passport.expirationDate, "expirationDate")
    }
}

// MARK: - CipherSSHKeyModel

class BitwardenSdkVaultCipherSSHKeyModelTests: BitwardenTestCase {
    // MARK: Tests

    /// `init(sshKey:)` Inits cipher SSH key model from the SDK one.
    func test_init_fromSdkSSHKey() {
        let model = CipherSSHKeyModel(
            sshKey: .init(
                privateKey: "privateKey",
                publicKey: "publicKey",
                fingerprint: "fingerprint",
            ),
        )

        XCTAssertEqual(model.privateKey, "privateKey")
        XCTAssertEqual(model.publicKey, "publicKey")
        XCTAssertEqual(model.keyFingerprint, "fingerprint")
    }
}

// MARK: - CipherType

class BitwardenSdkVaultCipherTypeTests: BitwardenTestCase {
    // MARK: Tests

    /// `init(type:)` initializes the cipher type based on the SDK cipher type.
    func test_init_bySdkCipherType() {
        XCTAssertEqual(CipherType(type: .login), .login)
        XCTAssertEqual(CipherType(type: .card), .card)
        XCTAssertEqual(CipherType(type: .identity), .identity)
        XCTAssertEqual(CipherType(type: .secureNote), .secureNote)
        XCTAssertEqual(CipherType(type: .sshKey), .sshKey)
        XCTAssertEqual(CipherType(type: .bankAccount), .bankAccount)
        XCTAssertEqual(CipherType(type: .driversLicense), .driversLicense)
        XCTAssertEqual(CipherType(type: .passport), .passport)
    }

    /// `init(type:)` initializes the SDK cipher type based on the cipher list view type.
    func test_init_byCipherListViewType() {
        XCTAssertEqual(CipherType(CipherListViewType.login(.fixture())), .login)
        XCTAssertEqual(CipherType(CipherListViewType.card(.fixture())), .card)
        XCTAssertEqual(CipherType(CipherListViewType.identity), .identity)
        XCTAssertEqual(CipherType(CipherListViewType.secureNote), .secureNote)
        XCTAssertEqual(CipherType(CipherListViewType.sshKey), .sshKey)
        XCTAssertEqual(
            CipherType(CipherListViewType.bankAccount(.init(accountNumber: nil, accountType: nil))),
            .bankAccount,
        )
        XCTAssertEqual(CipherType(CipherListViewType.driversLicense), .driversLicense)
        XCTAssertEqual(CipherType(CipherListViewType.passport), .passport)
    }
}

// MARK: - CipherView

class CipherViewTests: BitwardenTestCase {
    // MARK: Properties

    var timeProvider: MockTimeProvider!

    // MARK: Setup & Teardown

    override func setUp() {
        super.setUp()

        timeProvider = MockTimeProvider(.mockTime(Date(year: 2024, month: 6, day: 28)))
    }

    override func tearDown() {
        super.tearDown()

        timeProvider = nil
    }

    // MARK: Tests

    /// `init(fido2CredentialNewView:timeProvider:)` initializes correctly
    func test_init_fido2CredentialNewView_defaultValues() {
        let fido2CredentialNewView = Fido2CredentialNewView.fixture()
        let subject = CipherView(fido2CredentialNewView: fido2CredentialNewView, timeProvider: timeProvider)
        XCTAssertEqual(
            subject,
            CipherView(
                id: nil,
                organizationId: nil,
                folderId: nil,
                collectionIds: [],
                key: nil,
                name: "myApp.com",
                notes: nil,
                type: .login,
                login: BitwardenSdk.LoginView(
                    username: "",
                    password: nil,
                    passwordRevisionDate: nil,
                    uris: [
                        LoginUriView(uri: "myApp.com", match: nil, uriChecksum: nil),
                    ],
                    totp: nil,
                    autofillOnPageLoad: nil,
                    fido2Credentials: nil,
                ),
                identity: nil,
                card: nil,
                secureNote: nil,
                sshKey: nil,
                bankAccount: nil,
                driversLicense: nil,
                passport: nil,
                favorite: false,
                reprompt: .none,
                organizationUseTotp: false,
                edit: false,
                permissions: nil,
                viewPassword: true,
                localData: nil,
                attachments: nil,
                attachmentDecryptionFailures: nil,
                fields: nil,
                passwordHistory: nil,
                creationDate: timeProvider.presentTime,
                deletedDate: nil,
                revisionDate: timeProvider.presentTime,
                archivedDate: nil,
                partial: false,
            ),
        )
    }

    /// `init(fido2CredentialNewView:timeProvider:)` initializes correctly with rpName and username
    func test_init_fido2CredentialNewView_rpNameUsername() { // swiftlint:disable:this function_body_length
        let fido2CredentialNewView = Fido2CredentialNewView.fixture(
            userName: "username",
            rpName: "MyApp",
        )
        let subject = CipherView(fido2CredentialNewView: fido2CredentialNewView, timeProvider: timeProvider)
        XCTAssertEqual(
            subject,
            CipherView(
                id: nil,
                organizationId: nil,
                folderId: nil,
                collectionIds: [],
                key: nil,
                name: "MyApp",
                notes: nil,
                type: .login,
                login: BitwardenSdk.LoginView(
                    username: "username",
                    password: nil,
                    passwordRevisionDate: nil,
                    uris: [
                        LoginUriView(uri: "myApp.com", match: nil, uriChecksum: nil),
                    ],
                    totp: nil,
                    autofillOnPageLoad: nil,
                    fido2Credentials: nil,
                ),
                identity: nil,
                card: nil,
                secureNote: nil,
                sshKey: nil,
                bankAccount: nil,
                driversLicense: nil,
                passport: nil,
                favorite: false,
                reprompt: .none,
                organizationUseTotp: false,
                edit: false,
                permissions: nil,
                viewPassword: true,
                localData: nil,
                attachments: nil,
                attachmentDecryptionFailures: nil,
                fields: nil,
                passwordHistory: nil,
                creationDate: timeProvider.presentTime,
                deletedDate: nil,
                revisionDate: timeProvider.presentTime,
                archivedDate: nil,
                partial: false,
            ),
        )
    }
}

// MARK: - Collection

class BitwardenSdkVaultBitwardenCollectionTests: BitwardenTestCase {
    /// `init(collectionDetailsResponseModel:)` sets `manage` with the value in the model
    /// if the server sent a value
    func test_init_manageNotNull() {
        let trueManage = CollectionDetailsResponseModel.fixture(manage: true)
        XCTAssertTrue(Collection(collectionDetailsResponseModel: trueManage).manage)

        let falseManage = CollectionDetailsResponseModel.fixture(manage: false)
        XCTAssertFalse(Collection(collectionDetailsResponseModel: falseManage).manage)
    }

    /// `init(collectionDetailsResponseModel:)` sets `manage` based on `readOnly`
    /// if the server did not send a value for `manage`
    func test_init_manageNull() {
        let trueReadOnly = CollectionDetailsResponseModel.fixture(manage: nil, readOnly: true)
        XCTAssertFalse(Collection(collectionDetailsResponseModel: trueReadOnly).manage)

        let falseReadOnly = CollectionDetailsResponseModel.fixture(manage: nil, readOnly: false)
        XCTAssertTrue(Collection(collectionDetailsResponseModel: falseReadOnly).manage)
    }
}
