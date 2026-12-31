// swiftlint:disable:this file_name
// swiftlint:disable file_length

import BitwardenKit
import BitwardenResources
import BitwardenSdk
import Foundation

// MARK: - DataMappingError

/// Errors thrown from converting between SDK and app types.
///
enum DataMappingError: Error {
    /// Thrown if an object was unable to be constructed because the data was invalid.
    case invalidData

    /// Thrown if a required object identifier is nil.
    case missingId
}

// MARK: - Ciphers

extension AttachmentRequestModel {
    init(attachment: BitwardenSdk.Attachment) {
        self.init(
            fileName: attachment.fileName,
            key: attachment.key,
            size: attachment.size,
        )
    }
}

extension AttachmentResponseModel {
    init(attachment: BitwardenSdk.Attachment) {
        self.init(
            fileName: attachment.fileName,
            id: attachment.id,
            key: attachment.key,
            size: attachment.size,
            sizeName: attachment.sizeName,
            url: attachment.url,
        )
    }
}

extension AttachmentView: @retroactive Identifiable {}

extension AttachmentView {
    /// File extensions recognized as image formats that can be shown in the in-app attachment preview.
    private static let imageExtensions: Set<String> = ["jpg", "jpeg", "png", "gif", "webp", "heic", "heif"]

    /// The file name's extension, if any (not lowercased).
    var fileExtension: String? {
        guard let fileName else { return nil }
        let pathExtension = (fileName as NSString).pathExtension
        return pathExtension.isEmpty ? nil : pathExtension
    }

    /// Whether this attachment's file name has a GIF extension.
    var isGif: Bool {
        fileExtension?.lowercased() == "gif"
    }

    /// Whether this attachment's file name has an extension recognized as an image format that
    /// can be shown in the in-app attachment preview.
    var isImage: Bool {
        guard let fileExtension else { return false }
        return Self.imageExtensions.contains(fileExtension.lowercased())
    }

    /// Whether this attachment is at least `Constants.largeFileSize`. The user must confirm before a
    /// large attachment is downloaded.
    var isLargeFile: Bool {
        guard let byteCount = Int(size ?? "") else { return false }
        return byteCount >= Constants.largeFileSize
    }
}

extension CipherBankAccountModel {
    init(bankAccount: BitwardenSdk.BankAccount) {
        self.init(
            accountNumber: bankAccount.accountNumber,
            accountType: bankAccount.accountType,
            bankContactPhone: bankAccount.bankContactPhone,
            bankName: bankAccount.bankName,
            branchNumber: bankAccount.branchNumber,
            iban: bankAccount.iban,
            nameOnAccount: bankAccount.nameOnAccount,
            pin: bankAccount.pin,
            routingNumber: bankAccount.routingNumber,
            swiftCode: bankAccount.swiftCode,
        )
    }
}

extension CipherCardModel {
    init(card: BitwardenSdk.Card) {
        self.init(
            brand: card.brand,
            cardholderName: card.cardholderName,
            code: card.code,
            expMonth: card.expMonth,
            expYear: card.expYear,
            number: card.number,
        )
    }
}

extension CipherDriversLicenseModel {
    init(driversLicense: BitwardenSdk.DriversLicense) {
        self.init(
            dateOfBirth: driversLicense.dateOfBirth,
            expirationDate: driversLicense.expirationDate,
            firstName: driversLicense.firstName,
            issueDate: driversLicense.issueDate,
            issuingAuthority: driversLicense.issuingAuthority,
            issuingCountry: driversLicense.issuingCountry,
            issuingState: driversLicense.issuingState,
            lastName: driversLicense.lastName,
            licenseClass: driversLicense.licenseClass,
            licenseNumber: driversLicense.licenseNumber,
            middleName: driversLicense.middleName,
        )
    }
}

extension CipherPassportModel {
    init(passport: BitwardenSdk.Passport) {
        self.init(
            birthPlace: passport.birthPlace,
            dateOfBirth: passport.dateOfBirth,
            expirationDate: passport.expirationDate,
            givenName: passport.givenName,
            issueDate: passport.issueDate,
            issuingAuthority: passport.issuingAuthority,
            issuingCountry: passport.issuingCountry,
            nationalIdentificationNumber: passport.nationalIdentificationNumber,
            nationality: passport.nationality,
            passportNumber: passport.passportNumber,
            passportType: passport.passportType,
            sex: passport.sex,
            surname: passport.surname,
        )
    }
}

extension CipherDetailsResponseModel {
    init(cipher: BitwardenSdk.Cipher) throws {
        guard let id = cipher.id else { throw DataMappingError.invalidData }
        self.init(
            archivedDate: cipher.archivedDate,
            attachments: cipher.attachments?.map(AttachmentResponseModel.init),
            bankAccount: cipher.bankAccount.map(CipherBankAccountModel.init),
            card: cipher.card.map(CipherCardModel.init),
            collectionIds: cipher.collectionIds,
            creationDate: cipher.creationDate,
            data: cipher.data,
            deletedDate: cipher.deletedDate,
            driversLicense: cipher.driversLicense.map(CipherDriversLicenseModel.init),
            edit: cipher.edit,
            favorite: cipher.favorite,
            fields: cipher.fields?.map(CipherFieldModel.init),
            folderId: cipher.folderId,
            id: id,
            identity: cipher.identity.map(CipherIdentityModel.init),
            key: cipher.key,
            login: cipher.login.map(CipherLoginModel.init),
            name: cipher.name,
            notes: cipher.notes,
            organizationId: cipher.organizationId,
            organizationUseTotp: cipher.organizationUseTotp,
            passport: cipher.passport.map(CipherPassportModel.init),
            passwordHistory: cipher.passwordHistory?.map(CipherPasswordHistoryModel.init),
            permissions: CipherPermissionsModel(cipherPermissions: cipher.permissions),
            reprompt: BitwardenShared.CipherRepromptType(type: cipher.reprompt),
            revisionDate: cipher.revisionDate,
            secureNote: cipher.secureNote.map(CipherSecureNoteModel.init),
            sshKey: cipher.sshKey.map(CipherSSHKeyModel.init),
            type: BitwardenShared.CipherType(type: cipher.type),
            viewPassword: cipher.viewPassword,
        )
    }
}

extension CipherFieldModel {
    init(field: BitwardenSdk.Field) {
        self.init(
            linkedId: field.linkedId.flatMap(LinkedIdType.init),
            name: field.name,
            type: FieldType(fieldType: field.type),
            value: field.value,
        )
    }
}

extension CipherIdentityModel {
    init(identity: BitwardenSdk.Identity) {
        self.init(
            address1: identity.address1,
            address2: identity.address2,
            address3: identity.address3,
            city: identity.city,
            company: identity.company,
            country: identity.country,
            email: identity.email,
            firstName: identity.firstName,
            lastName: identity.lastName,
            licenseNumber: identity.licenseNumber,
            middleName: identity.middleName,
            passportNumber: identity.passportNumber,
            phone: identity.phone,
            postalCode: identity.postalCode,
            ssn: identity.ssn,
            state: identity.state,
            title: identity.title,
            username: identity.username,
        )
    }
}

extension CipherLoginFido2Credential {
    init(fido2Credential credential: Fido2Credential) {
        self.init(
            counter: credential.counter,
            creationDate: credential.creationDate,
            credentialId: credential.credentialId,
            discoverable: credential.discoverable,
            keyAlgorithm: credential.keyAlgorithm,
            keyCurve: credential.keyCurve,
            keyType: credential.keyType,
            keyValue: credential.keyValue,
            rpId: credential.rpId,
            rpName: credential.rpName,
            userDisplayName: credential.userDisplayName,
            userHandle: credential.userHandle,
            userName: credential.userName,
        )
    }
}

extension CipherLoginModel {
    init(login: BitwardenSdk.Login) {
        self.init(
            autofillOnPageLoad: login.autofillOnPageLoad,
            fido2Credentials: login.fido2Credentials?.map(CipherLoginFido2Credential.init),
            password: login.password,
            passwordRevisionDate: login.passwordRevisionDate,
            totp: login.totp,
            uris: login.uris?.map(CipherLoginUriModel.init),
            username: login.username,
        )
    }
}

extension CipherLoginUriModel {
    init(loginUri: BitwardenSdk.LoginUri) {
        self.init(
            match: loginUri.match.map(UriMatchType.init),
            uri: loginUri.uri,
            uriChecksum: loginUri.uriChecksum,
        )
    }
}

extension CipherPasswordHistoryModel {
    init(passwordHistory: BitwardenSdk.PasswordHistory) {
        self.init(
            lastUsedDate: passwordHistory.lastUsedDate,
            password: passwordHistory.password,
        )
    }
}

extension CipherPermissionsModel {
    init?(cipherPermissions: BitwardenSdk.CipherPermissions?) {
        guard let cipherPermissions else {
            return nil
        }
        self.init(delete: cipherPermissions.delete, restore: cipherPermissions.restore)
    }
}

extension CipherRepromptType {
    init(type: BitwardenSdk.CipherRepromptType) {
        switch type {
        case .none:
            self = .none
        case .password:
            self = .password
        }
    }
}

extension CipherSecureNoteModel {
    init(secureNote: BitwardenSdk.SecureNote) {
        self.init(type: SecureNoteType(type: secureNote.type))
    }
}

extension CipherSSHKeyModel {
    init(sshKey: BitwardenSdk.SshKey) {
        self.init(
            keyFingerprint: sshKey.fingerprint,
            privateKey: sshKey.privateKey,
            publicKey: sshKey.publicKey,
        )
    }
}

extension CipherType {
    init(type: BitwardenSdk.CipherType) {
        switch type {
        case .bankAccount:
            self = .bankAccount
        case .card:
            self = .card
        case .driversLicense:
            self = .driversLicense
        case .identity:
            self = .identity
        case .login:
            self = .login
        case .passport:
            self = .passport
        case .secureNote:
            self = .secureNote
        case .sshKey:
            self = .sshKey
        }
    }

    init(_ type: BitwardenSdk.CipherListViewType) {
        switch type {
        case .bankAccount:
            self = .bankAccount
        case .card:
            self = .card
        case .driversLicense:
            self = .driversLicense
        case .identity:
            self = .identity
        case .login:
            self = .login
        case .passport:
            self = .passport
        case .secureNote:
            self = .secureNote
        case .sshKey:
            self = .sshKey
        }
    }
}

extension FieldType {
    init(fieldType: BitwardenSdk.FieldType) {
        switch fieldType {
        case .boolean:
            self = .boolean
        case .hidden:
            self = .hidden
        case .linked:
            self = .linked
        case .text:
            self = .text
        }
    }
}

extension SecureNoteType {
    init(type: BitwardenSdk.SecureNoteType) {
        switch type {
        case .generic:
            self = .generic
        }
    }
}

extension UriMatchType {
    init(match: BitwardenSdk.UriMatchType) {
        switch match {
        case .domain:
            self = .domain
        case .host:
            self = .host
        case .startsWith:
            self = .startsWith
        case .exact:
            self = .exact
        case .regularExpression:
            self = .regularExpression
        case .never:
            self = .never
        }
    }
}

// MARK: - Ciphers (BitwardenSdk)

extension BitwardenSdk.Attachment {
    init(responseModel model: AttachmentResponseModel) {
        self.init(
            id: model.id,
            url: model.url,
            size: model.size,
            sizeName: model.sizeName,
            fileName: model.fileName,
            key: model.key,
        )
    }
}

extension BitwardenSdk.BankAccount {
    init(cipherBankAccountModel model: CipherBankAccountModel) {
        self.init(
            bankName: model.bankName,
            nameOnAccount: model.nameOnAccount,
            accountType: model.accountType,
            accountNumber: model.accountNumber,
            routingNumber: model.routingNumber,
            branchNumber: model.branchNumber,
            pin: model.pin,
            swiftCode: model.swiftCode,
            iban: model.iban,
            bankContactPhone: model.bankContactPhone,
        )
    }
}

extension BitwardenSdk.Card {
    init(cipherCardModel model: CipherCardModel) {
        self.init(
            cardholderName: model.cardholderName,
            expMonth: model.expMonth,
            expYear: model.expYear,
            code: model.code,
            brand: model.brand,
            number: model.number,
        )
    }
}

extension BitwardenSdk.DriversLicense {
    init(cipherDriversLicenseModel model: CipherDriversLicenseModel) {
        self.init(
            firstName: model.firstName,
            middleName: model.middleName,
            lastName: model.lastName,
            dateOfBirth: model.dateOfBirth,
            licenseNumber: model.licenseNumber,
            issuingCountry: model.issuingCountry,
            issuingState: model.issuingState,
            issueDate: model.issueDate,
            expirationDate: model.expirationDate,
            issuingAuthority: model.issuingAuthority,
            licenseClass: model.licenseClass,
        )
    }
}

extension BitwardenSdk.Passport {
    init(cipherPassportModel model: CipherPassportModel) {
        self.init(
            surname: model.surname,
            givenName: model.givenName,
            dateOfBirth: model.dateOfBirth,
            sex: model.sex,
            birthPlace: model.birthPlace,
            nationality: model.nationality,
            issuingCountry: model.issuingCountry,
            passportNumber: model.passportNumber,
            passportType: model.passportType,
            nationalIdentificationNumber: model.nationalIdentificationNumber,
            issuingAuthority: model.issuingAuthority,
            issueDate: model.issueDate,
            expirationDate: model.expirationDate,
        )
    }
}

extension BitwardenSdk.Cipher {
    /// Creates a `Cipher` from a persisted `CipherData` object.
    ///
    /// - Parameter cipherData: The persisted cipher data.
    /// - Throws: `DataMappingError.invalidData` if the cipher data's model can't be decoded, or an
    ///   `UnknownEnumValueError` if the cipher's type isn't recognized by this version of the app.
    ///
    init(cipherData: CipherData) throws {
        guard let model = cipherData.model else {
            throw DataMappingError.invalidData
        }
        try self.init(responseModel: model)
    }

    /// Creates a `Cipher` from a `CipherDetailsResponseModel`.
    ///
    /// - Parameter model: The cipher details response model from the API.
    /// - Throws: An `UnknownEnumValueError` if the cipher's type isn't recognized by this version
    ///   of the app.
    ///
    init(responseModel model: CipherDetailsResponseModel) throws {
        let type = try model.$type.requireKnown(itemId: model.id)
        self.init(
            id: model.id,
            organizationId: model.organizationId,
            folderId: model.folderId,
            collectionIds: model.collectionIds ?? [],
            key: model.key,
            name: model.name,
            notes: model.notes,
            type: BitwardenSdk.CipherType(type),
            login: model.login.map(Login.init),
            identity: model.identity.map(Identity.init),
            card: model.card.map(Card.init),
            secureNote: model.secureNote.map(SecureNote.init),
            sshKey: model.sshKey.map(SshKey.init),
            bankAccount: model.bankAccount.map(BankAccount.init),
            driversLicense: model.driversLicense.map(DriversLicense.init),
            passport: model.passport.map(Passport.init),
            favorite: model.favorite,
            reprompt: BitwardenSdk.CipherRepromptType(model.reprompt),
            organizationUseTotp: model.organizationUseTotp,
            edit: model.edit,
            permissions: model.permissions.map(CipherPermissions.init),
            viewPassword: model.viewPassword,
            localData: nil,
            attachments: model.attachments?.map(Attachment.init),
            fields: model.fields?.map(Field.init),
            passwordHistory: model.passwordHistory?.map(PasswordHistory.init),
            creationDate: model.creationDate,
            deletedDate: model.deletedDate,
            revisionDate: model.revisionDate,
            archivedDate: model.archivedDate,
            data: model.data,
            partialData: nil,
        )
    }

    /// Creates a `Cipher` from a `CipherMiniResponseModel`, preserving fields from the original cipher
    /// that are not included in the mini response model.
    ///
    /// - Parameters:
    ///   - model: The mini response model from the API.
    ///   - collectionIds: The collection IDs to associate with the cipher.
    ///   - originalCipher: The original cipher to preserve fields from (folderId, favorite, edit,
    ///     permissions, viewPassword, localData).
    /// - Throws: An `UnknownEnumValueError` if the cipher's type isn't recognized by this version
    ///   of the app.
    ///
    init(
        cipherMiniResponseModel model: CipherMiniResponseModel,
        collectionIds: [String],
        originalCipher: Cipher?,
    ) throws {
        let type = try model.$type.requireKnown(itemId: model.id)
        self.init(
            id: model.id,
            organizationId: model.organizationId,
            folderId: originalCipher?.folderId,
            collectionIds: collectionIds,
            key: model.key,
            name: model.name,
            notes: model.notes,
            type: BitwardenSdk.CipherType(type),
            login: model.login.map(Login.init),
            identity: model.identity.map(Identity.init),
            card: model.card.map(Card.init),
            secureNote: model.secureNote.map(SecureNote.init),
            sshKey: model.sshKey.map(SshKey.init),
            bankAccount: model.bankAccount.map(BankAccount.init),
            driversLicense: model.driversLicense.map(DriversLicense.init),
            passport: model.passport.map(Passport.init),
            favorite: originalCipher?.favorite ?? false,
            reprompt: BitwardenSdk.CipherRepromptType(model.reprompt),
            organizationUseTotp: model.organizationUseTotp,
            edit: originalCipher?.edit ?? true,
            permissions: originalCipher?.permissions,
            viewPassword: originalCipher?.viewPassword ?? true,
            localData: originalCipher?.localData,
            attachments: model.attachments?.map(Attachment.init),
            fields: model.fields?.map(Field.init),
            passwordHistory: model.passwordHistory?.map(PasswordHistory.init),
            creationDate: model.creationDate,
            deletedDate: model.deletedDate,
            revisionDate: model.revisionDate,
            archivedDate: model.archivedDate,
            data: model.data,
            partialData: nil,
        )
    }
}

extension BitwardenSdk.CipherListView: @retroactive Identifiable, Fido2UserVerifiableCipherView {}

extension BitwardenSdk.CipherListViewType {
    /// Whether the type is a bankAccount.
    var isBankAccount: Bool {
        switch self {
        case .bankAccount:
            true
        default:
            false
        }
    }

    /// Whether the type is card.
    var isCard: Bool {
        switch self {
        case .card:
            true
        default:
            false
        }
    }

    /// Whether the type is login.
    var isLogin: Bool {
        switch self {
        case .login:
            true
        default:
            false
        }
    }

    /// The `LoginListView` if this type is a `.login`, otherwise `nil`.
    var loginListView: BitwardenSdk.LoginListView? {
        guard case let .login(loginListView) = self else {
            return nil
        }
        return loginListView
    }
}

extension BitwardenSdk.CipherView: @retroactive Identifiable, Fido2UserVerifiableCipherView {
    /// Initializes a new `CipherView` based on a `Fido2CredentialNewView`
    /// - Parameters:
    ///   - fido2CredentialNewView: The `Fido2CredentialNewView` for the Fido2 creation flow
    ///   - organizationId: The organization ID to assign to the cipher, if any.
    ///   - collectionIds: The collection IDs to assign to the cipher.
    ///   - timeProvider: The time provider.
    init(
        fido2CredentialNewView: Fido2CredentialNewView,
        organizationId: String? = nil,
        collectionIds: [String] = [],
        timeProvider: TimeProvider,
    ) {
        self = CipherView(
            id: nil,
            organizationId: organizationId,
            folderId: nil,
            collectionIds: collectionIds,
            key: nil,
            name: fido2CredentialNewView.rpName ?? fido2CredentialNewView.rpId,
            notes: nil,
            type: .login,
            login: BitwardenSdk.LoginView(
                username: fido2CredentialNewView.userName ?? "",
                password: nil,
                passwordRevisionDate: nil,
                uris: [
                    LoginUriView(uri: fido2CredentialNewView.rpId, match: nil, uriChecksum: nil),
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
        )
    }
}

extension BitwardenSdk.CipherType {
    init(_ cipherType: CipherType) {
        switch cipherType {
        case .login:
            self = .login
        case .secureNote:
            self = .secureNote
        case .card:
            self = .card
        case .identity:
            self = .identity
        case .sshKey:
            self = .sshKey
        case .bankAccount:
            self = .bankAccount
        case .driversLicense:
            self = .driversLicense
        case .passport:
            self = .passport
        }
    }
}

extension BitwardenSdk.CipherRepromptType {
    init(_ cipherRepromptType: CipherRepromptType) {
        switch cipherRepromptType {
        case .none:
            self = .none
        case .password:
            self = .password
        }
    }
}

extension BitwardenSdk.Fido2Credential: @retroactive Identifiable {
    public var id: String { credentialId }

    init(cipherLoginFido2Credential model: CipherLoginFido2Credential) {
        self.init(
            credentialId: model.credentialId,
            keyType: model.keyType,
            keyAlgorithm: model.keyAlgorithm,
            keyCurve: model.keyCurve,
            keyValue: model.keyValue,
            rpId: model.rpId,
            userHandle: model.userHandle,
            userName: model.userName,
            counter: model.counter,
            rpName: model.rpName,
            userDisplayName: model.userDisplayName,
            discoverable: model.discoverable,
            creationDate: model.creationDate,
        )
    }
}

extension BitwardenSdk.Field {
    init(cipherFieldModel model: CipherFieldModel) {
        self.init(
            name: model.name,
            value: model.value,
            type: BitwardenSdk.FieldType(fieldType: model.type),
            linkedId: model.linkedId?.rawValue,
        )
    }
}

extension BitwardenSdk.FieldType {
    init(fieldType: FieldType) {
        switch fieldType {
        case .boolean:
            self = .boolean
        case .hidden:
            self = .hidden
        case .linked:
            self = .linked
        case .text:
            self = .text
        }
    }
}

extension BitwardenSdk.Identity {
    init(cipherIdentityModel model: CipherIdentityModel) {
        self.init(
            title: model.title,
            firstName: model.firstName,
            middleName: model.middleName,
            lastName: model.lastName,
            address1: model.address1,
            address2: model.address2,
            address3: model.address3,
            city: model.city,
            state: model.state,
            postalCode: model.postalCode,
            country: model.country,
            company: model.company,
            email: model.email,
            phone: model.phone,
            ssn: model.ssn,
            username: model.username,
            passportNumber: model.passportNumber,
            licenseNumber: model.licenseNumber,
        )
    }
}

extension BitwardenSdk.LocalUserDataKeyState {
    init(_ value: UserKeyData) {
        self.init(wrappedKey: value.wrappedKey)
    }
}

extension BitwardenSdk.Login {
    init(cipherLoginModel model: CipherLoginModel) {
        self.init(
            username: model.username,
            password: model.password,
            passwordRevisionDate: model.passwordRevisionDate,
            uris: model.uris?.map(LoginUri.init),
            totp: model.totp,
            autofillOnPageLoad: model.autofillOnPageLoad,
            fido2Credentials: model.fido2Credentials?.map(Fido2Credential.init),
        )
    }
}

extension BitwardenSdk.LoginUri {
    init(cipherLoginUriModel model: CipherLoginUriModel) {
        self.init(
            uri: model.uri,
            match: model.match.map(BitwardenSdk.UriMatchType.init),
            uriChecksum: model.uriChecksum,
        )
    }
}

extension BitwardenSdk.LoginListView: CipherDecorativeIconDataView {}

extension BitwardenSdk.LoginView: CipherDecorativeIconDataView {}

extension BitwardenSdk.PasswordHistory {
    init(cipherPasswordHistoryModel model: CipherPasswordHistoryModel) {
        self.init(
            password: model.password,
            lastUsedDate: model.lastUsedDate,
        )
    }

    init(passwordHistoryData: PasswordHistoryData) throws {
        guard let password = passwordHistoryData.password,
              let lastUsedDate = passwordHistoryData.lastUsedDate else {
            throw DataMappingError.invalidData
        }
        self.init(
            password: password,
            lastUsedDate: lastUsedDate,
        )
    }
}

extension BitwardenSdk.CipherPermissions {
    init(cipherPermissionsModel model: CipherPermissionsModel) {
        self.init(delete: model.delete, restore: model.restore)
    }
}

extension BitwardenSdk.SecureNote {
    init(cipherSecureNoteModel model: CipherSecureNoteModel) {
        self.init(type: BitwardenSdk.SecureNoteType(type: model.type))
    }
}

extension BitwardenSdk.SecureNoteType {
    init(type: SecureNoteType) {
        switch type {
        case .generic:
            self = .generic
        }
    }
}

extension BitwardenSdk.SshKey {
    init(sshKeyModel model: CipherSSHKeyModel) {
        self.init(
            privateKey: model.privateKey,
            publicKey: model.publicKey,
            fingerprint: model.keyFingerprint,
        )
    }
}

extension BitwardenSdk.UriMatchType {
    init(type: UriMatchType) {
        switch type {
        case .domain:
            self = .domain
        case .exact:
            self = .exact
        case .host:
            self = .host
        case .never:
            self = .never
        case .regularExpression:
            self = .regularExpression
        case .startsWith:
            self = .startsWith
        }
    }
}

// MARK: Collections

extension CollectionDetailsResponseModel {
    init(collection: Collection) throws {
        guard let id = collection.id else { throw DataMappingError.missingId }
        self.init(
            defaultUserCollectionEmail: collection.defaultUserCollectionEmail,
            externalId: collection.externalId,
            hidePasswords: collection.hidePasswords,
            id: id,
            manage: collection.manage,
            name: collection.name,
            organizationId: collection.organizationId,
            readOnly: collection.readOnly,
            type: BitwardenShared.CollectionType(type: collection.type),
        )
    }
}

extension CollectionType {
    init(type: BitwardenSdk.CollectionType) {
        switch type {
        case .sharedCollection:
            self = .sharedCollection
        case .defaultUserCollection:
            self = .defaultUserCollection
        }
    }
}

// MARK: Collections (BitwardenSdk)

extension BitwardenSdk.Collection {
    init(collectionData: CollectionData) throws {
        guard let model = collectionData.model else {
            throw DataMappingError.invalidData
        }
        self.init(collectionDetailsResponseModel: model)
    }

    init(collectionDetailsResponseModel model: CollectionDetailsResponseModel) {
        self.init(
            id: model.id,
            organizationId: model.organizationId,
            name: model.name,
            externalId: model.externalId,
            hidePasswords: model.hidePasswords,
            readOnly: model.readOnly,
            manage: model.manage ?? !model.readOnly,
            defaultUserCollectionEmail: model.defaultUserCollectionEmail,
            type: BitwardenSdk.CollectionType(type: model.type),
        )
    }
}

extension BitwardenSdk.CollectionType {
    init(type: CollectionType) {
        switch type {
        case .sharedCollection:
            self = .sharedCollection
        case .defaultUserCollection:
            self = .defaultUserCollection
        }
    }
}

extension BitwardenSdk.CollectionView: @retroactive Identifiable, TreeNodeModel {}

// MARK: - Folders (BitwardenSdk)

extension BitwardenSdk.Folder {
    init(folderResponseModel model: FolderResponseModel) {
        self.init(
            id: model.id,
            name: model.name,
            revisionDate: model.revisionDate,
        )
    }

    init(folderData: FolderData) throws {
        guard let id = folderData.id,
              let name = folderData.model?.name,
              let revisionDate = folderData.model?.revisionDate else {
            throw DataMappingError.invalidData
        }
        self.init(
            id: id,
            name: name,
            revisionDate: revisionDate,
        )
    }
}

extension BitwardenSdk.FolderView: @retroactive Menuable, TreeNodeModel {
    public static var defaultValueLocalizedName: String {
        Localizations.folderNone
    }

    public var localizedName: String {
        name
    }
}
