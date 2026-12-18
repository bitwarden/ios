import BitwardenKit
import BitwardenSdk
import Foundation

extension CipherView {
    // MARK: Properties

    /// A computed array of `CustomFieldState`, representing the custom fields of the cipher.
    ///
    var customFields: [CustomFieldState] {
        fields?.map(CustomFieldState.init) ?? []
    }

    // MARK: Methods

    /// Creates a `BankAccountItemState` representation of the cipher.
    ///
    /// This function converts the `bankAccount` information of the cipher into a
    /// `BankAccountItemState`, which is used to manage and display bank account data in the UI.
    ///
    /// - Returns: A `BankAccountItemState` representing the bank account information of the cipher.
    ///
    func bankAccountItemState() -> BankAccountItemState {
        guard let bankAccount else { return BankAccountItemState() }
        return BankAccountItemState(
            accountNumber: bankAccount.accountNumber ?? "",
            accountType: {
                guard let accountType = bankAccount.accountType,
                      let value = BankAccountType(rawValue: accountType) else {
                    return .default
                }
                return .custom(value)
            }(),
            bankContactPhone: bankAccount.bankContactPhone ?? "",
            bankName: bankAccount.bankName ?? "",
            branchNumber: bankAccount.branchNumber ?? "",
            iban: bankAccount.iban ?? "",
            nameOnAccount: bankAccount.nameOnAccount ?? "",
            pin: bankAccount.pin ?? "",
            routingNumber: bankAccount.routingNumber ?? "",
            swiftCode: bankAccount.swiftCode ?? "",
        )
    }

    /// Creates a `CardItemState` representation of the cipher.
    ///
    /// This function converts the `card` information of the cipher into a `CardItemState`, which
    /// is used to manage and display card data in the UI.
    ///
    /// - Returns: A `CardItemState` representing the card information of the cipher.
    ///
    func cardItemState() -> CardItemState {
        guard let card else { return CardItemState() }
        return CardItemState(
            brand: {
                var result: DefaultableType<CardComponent.Brand> = .default
                guard let brand = card.brand,
                      let value = CardComponent.Brand(rawValue: brand) else {
                    return result
                }
                result = .custom(value)
                return result
            }(),
            cardholderName: card.cardholderName ?? "",
            cardNumber: card.number ?? "",
            cardSecurityCode: card.code ?? "",
            expirationMonth: {
                var result: DefaultableType<CardComponent.Month> = .default
                guard let month = card.expMonth,
                      let intMonth = Int(month),
                      let value = CardComponent.Month(rawValue: intMonth) else {
                    return result
                }
                result = .custom(value)
                return result
            }(),
            expirationYear: card.expYear ?? "",
        )
    }

    /// Creates a `DriversLicenseItemState` representation of the cipher.
    ///
    /// This function converts the `driversLicense` information of the cipher into a
    /// `DriversLicenseItemState`, which is used to manage and display driver's license data in the
    /// UI.
    ///
    /// - Returns: A `DriversLicenseItemState` representing the driver's license information of the cipher.
    ///
    func driversLicenseItemState() -> DriversLicenseItemState {
        guard let driversLicense else { return DriversLicenseItemState() }
        return DriversLicenseItemState(
            dateOfBirth: driversLicense.dateOfBirth,
            expirationDate: driversLicense.expirationDate,
            firstName: driversLicense.firstName ?? "",
            issueDate: driversLicense.issueDate,
            issuingAuthority: driversLicense.issuingAuthority ?? "",
            issuingCountry: driversLicense.issuingCountry ?? "",
            issuingState: driversLicense.issuingState ?? "",
            lastName: driversLicense.lastName ?? "",
            licenseClass: driversLicense.licenseClass ?? "",
            licenseNumber: driversLicense.licenseNumber ?? "",
            middleName: driversLicense.middleName ?? "",
        )
    }

    /// Creates an `IdentityItemState` representation of the cipher.
    ///
    /// This function converts the `identity` information of the cipher into an `IdentityItemState`,
    /// which is used to manage and display identity data in the UI.
    ///
    /// - Returns: An `IdentityItemState` representing the identity information of the cipher.
    ///
    func identityItemState() -> IdentityItemState {
        var title: DefaultableType<TitleType> = .default
        if let titleStr = identity?.title, let titleType = TitleType(rawValue: titleStr) {
            title = .custom(titleType)
        }

        return .init(
            title: title,
            firstName: identity?.firstName ?? "",
            lastName: identity?.lastName ?? "",
            middleName: identity?.middleName ?? "",
            userName: identity?.username ?? "",
            company: identity?.company ?? "",
            socialSecurityNumber: identity?.ssn ?? "",
            passportNumber: identity?.passportNumber ?? "",
            licenseNumber: identity?.licenseNumber ?? "",
            email: identity?.email ?? "",
            phone: identity?.phone ?? "",
            address1: identity?.address1 ?? "",
            address2: identity?.address2 ?? "",
            address3: identity?.address3 ?? "",
            cityOrTown: identity?.city ?? "",
            state: identity?.state ?? "",
            postalCode: identity?.postalCode ?? "",
            country: identity?.country ?? "",
        )
    }

    /// Creates a `LoginItemState` representation of the cipher.
    ///
    /// This function converts the login-related information of the cipher into a `LoginItemState`,
    /// which is used to manage and display login data in the UI.
    ///
    /// - Parameters:
    ///   - excludeFido2Credentials: Whether to exclude copying any FIDO2 credentials from the login item.
    ///   - showPassword: A Boolean value indicating whether the password should be visible.
    ///   - showTOTP: A Boolean value indicating whether TOTP should be visible.
    ///
    /// - Returns: A `LoginItemState` representing the login information of the cipher.
    ///
    func loginItemState(
        excludeFido2Credentials: Bool = false,
        showPassword: Bool = false,
        showTOTP: Bool,
    ) -> LoginItemState {
        LoginItemState(
            canViewPassword: viewPassword,
            editView: edit,
            fido2Credentials: excludeFido2Credentials ? [] : login?.fido2Credentials ?? [],
            isPasswordVisible: showPassword,
            isTOTPAvailable: showTOTP,
            password: login?.password ?? "",
            passwordHistoryCount: passwordHistory?.count,
            passwordUpdatedDate: login?.passwordRevisionDate,
            totpState: .init(login?.totp),
            uris: login?.uris?.map(UriState.init) ?? [],
            username: login?.username ?? "",
        )
    }

    /// Creates a `PassportItemState` representation of the cipher.
    ///
    /// This function converts the `passport` information of the cipher into a `PassportItemState`,
    /// which is used to manage and display passport data in the UI.
    ///
    /// - Returns: A `PassportItemState` representing the passport information of the cipher.
    ///
    func passportItemState() -> PassportItemState {
        guard let passport else { return PassportItemState() }
        return PassportItemState(
            birthPlace: passport.birthPlace ?? "",
            dateOfBirth: passport.dateOfBirth,
            expirationDate: passport.expirationDate,
            givenName: passport.givenName ?? "",
            issueDate: passport.issueDate,
            issuingAuthority: passport.issuingAuthority ?? "",
            issuingCountry: passport.issuingCountry ?? "",
            nationalIdentificationNumber: passport.nationalIdentificationNumber ?? "",
            nationality: passport.nationality ?? "",
            passportNumber: passport.passportNumber ?? "",
            passportType: passport.passportType ?? "",
            sex: passport.sex ?? "",
            surname: passport.surname ?? "",
        )
    }

    /// Creates an `SSHKeyItemState` representation of the cipher.
    ///
    /// This function converts the `sshKey` information of the cipher into an `SSHKeyItemState`,
    /// which is used to manage and display SSH key data in the UI.
    ///
    /// - Returns: An `SSHKeyItemState` representing the SSH key information of the cipher.
    ///
    func sshKeyItemState() -> SSHKeyItemState {
        guard let sshKey else { return .init() }
        return SSHKeyItemState(
            canViewPrivateKey: viewPassword,
            isPrivateKeyVisible: false,
            privateKey: sshKey.privateKey,
            publicKey: sshKey.publicKey,
            keyFingerprint: sshKey.fingerprint,
        )
    }

    /// Updates the cipher view with the state information from `AddEditItemState`.
    /// - Parameters:
    ///   - addEditState: The `AddEditItemState` containing the updated state information.
    ///   - timeProvider: The `TimeProvider` to use to get current time.
    /// - Returns: An updated `CipherView` reflecting the changes from the `AddEditItemState`.
    func updatedView( // swiftlint:disable:this function_body_length
        with addEditState: AddEditItemState,
        timeProvider: TimeProvider = CurrentTime(),
    ) -> CipherView {
        var loginState = addEditState.loginState

        // Update the password updated date and the password history if the password has changed.
        var newPasswordHistory = [PasswordHistoryView]()
        let lastUsedDate = timeProvider.presentTime
        if addEditState.type == .login,
           let previousPassword = login?.password,
           addEditState.loginState.password != previousPassword {
            loginState.passwordUpdatedDate = lastUsedDate
            newPasswordHistory.append(PasswordHistoryView(password: previousPassword, lastUsedDate: lastUsedDate))
        }

        // Map new fields
        let newFields = mapToCustomFieldViews(from: addEditState.customFieldsState.customFields)

        newPasswordHistory += passwordHistoryForChangedHiddenFields(
            oldFields: fields,
            newFields: newFields,
            lastUsedDate: lastUsedDate,
        )

        let passwordHistory = passwordHistory(adding: newPasswordHistory)

        // Return the updated cipher.
        return CipherView(
            id: id,
            organizationId: organizationId,
            folderId: addEditState.folderId,
            collectionIds: collectionIds,
            key: key,
            name: addEditState.name,
            notes: addEditState.notes.nilIfEmpty,
            type: BitwardenSdk.CipherType(addEditState.type),
            login: (addEditState.type == .login) ? .init(loginView: login, loginState: loginState) : nil,
            identity: (addEditState.type == .identity) ? addEditState.identityState.identityView : nil,
            card: (addEditState.type == .card) ? addEditState.cardItemState.cardView : nil,
            secureNote: (addEditState.type == .secureNote) ? secureNote : nil,
            sshKey: (addEditState.type == .sshKey) ? sshKey : nil,
            bankAccount: (addEditState.type == .bankAccount) ? addEditState.bankAccountItemState.bankAccountView : nil,
            driversLicense: (addEditState.type == .driversLicense)
                ? addEditState.driversLicenseItemState.driversLicenseView
                : nil,
            passport: (addEditState.type == .passport) ? addEditState.passportItemState.passportView : nil,
            favorite: addEditState.isFavoriteOn,
            reprompt: addEditState.isMasterPasswordRePromptOn ? .password : .none,
            organizationUseTotp: organizationUseTotp,
            edit: edit,
            permissions: permissions,
            viewPassword: viewPassword,
            localData: localData,
            attachments: attachments,
            attachmentDecryptionFailures: attachmentDecryptionFailures,
            fields: newFields,
            passwordHistory: passwordHistory,
            creationDate: creationDate,
            deletedDate: deletedDate,
            revisionDate: revisionDate,
            archivedDate: archivedDate,
            partial: partial,
        )
    }

    /// Returns password history entries for any hidden fields whose values were changed or removed.
    ///
    /// - Parameters:
    ///   - oldFields: The cipher's fields before the update.
    ///   - newFields: The cipher's fields after the update.
    ///   - lastUsedDate: The date to use for the password history entries.
    /// - Returns: The password history entries for the changed or removed hidden fields.
    ///
    private func passwordHistoryForChangedHiddenFields(
        oldFields: [FieldView]?,
        newFields: [FieldView]?,
        lastUsedDate: Date,
    ) -> [PasswordHistoryView] {
        guard let oldFields else { return [] }
        return oldFields
            .filter { field in
                FieldType(fieldType: field.type) == FieldType.hidden &&
                    !field.name.isEmptyOrNil &&
                    !field.value.isEmptyOrNil &&
                    !(newFields?.contains(field) ?? false)
            }.compactMap { hiddenField in
                PasswordHistoryView(
                    password: "\(hiddenField.name ?? ""): \(hiddenField.value ?? "")",
                    lastUsedDate: lastUsedDate,
                )
            }
    }

    /// Maps the array of `CustomFieldState` into the an array of `FieldView`.
    private func mapToCustomFieldViews(from customFields: [CustomFieldState]) -> [FieldView]? {
        guard !customFields.isEmpty else {
            return nil
        }

        return customFields.map { FieldView(customFieldState: $0) }
    }
}

extension CipherView {
    /// Returns a copy of the existing cipher with an updated archived date.
    ///
    /// - Parameter archivedDate: The archived date of the cipher.
    /// - Returns: A copy of the existing cipher, with the specified properties updated.
    ///
    func update(archivedDate: Date?) -> CipherView {
        update(
            archivedDate: archivedDate,
            collectionIds: collectionIds,
            deletedDate: deletedDate,
            folderId: folderId,
            login: login,
            organizationId: organizationId,
            passwordHistory: passwordHistory,
        )
    }

    /// Returns a copy of the existing cipher with an updated list of collection IDs.
    ///
    /// - Parameter collectionIds: The identifiers of any collections containing the cipher.
    /// - Returns: A copy of the existing cipher, with the specified properties updated.
    ///
    func update(collectionIds: [String]) -> CipherView {
        update(
            archivedDate: archivedDate,
            collectionIds: collectionIds,
            deletedDate: deletedDate,
            folderId: folderId,
            login: login,
            organizationId: organizationId,
            passwordHistory: passwordHistory,
        )
    }

    /// Returns a copy of the existing cipher with an updated deleted date.
    ///
    /// - Parameter deletedDate: The deleted date of the cipher.
    /// - Returns: A copy of the existing cipher, with the specified properties updated.
    ///
    func update(deletedDate: Date?) -> CipherView {
        update(
            archivedDate: archivedDate,
            collectionIds: collectionIds,
            deletedDate: deletedDate,
            folderId: folderId,
            login: login,
            organizationId: organizationId,
            passwordHistory: passwordHistory,
        )
    }

    /// Returns a copy of the existing cipher with an updated folder id.
    ///
    /// - Parameter folderId: The id of the folder this cipher belongs to.
    /// - Returns: A copy of the existing cipher, with the specified properties updated.
    ///
    func update(folderId: String?) -> CipherView {
        update(
            archivedDate: archivedDate,
            collectionIds: collectionIds,
            deletedDate: deletedDate,
            folderId: folderId,
            login: login,
            organizationId: organizationId,
            passwordHistory: passwordHistory,
        )
    }

    /// Returns a copy of the existing cipher with updated login properties.
    ///
    /// - Parameter login: The login property to update.
    /// - Returns: A copy of the existing cipher, with the login property updated.
    ///
    func update(login: BitwardenSdk.LoginView) -> CipherView {
        update(
            archivedDate: archivedDate,
            collectionIds: collectionIds,
            deletedDate: deletedDate,
            folderId: folderId,
            login: login,
            organizationId: organizationId,
            passwordHistory: passwordHistory,
        )
    }

    /// Returns a copy of the existing login with an updated password.
    ///
    /// The previous password is added to the start of the password history, which is capped at
    /// `Constants.maxCipherPasswordHistoryCount` entries, and the password revision date is set to
    /// `date`.
    ///
    /// - Parameters:
    ///   - password: The login's new password.
    ///   - date: The date the password was changed.
    /// - Returns: A copy of the existing login, with the password updated.
    ///
    func update(password: String, date: Date) -> CipherView {
        var newPasswordHistory = [PasswordHistoryView]()
        if let previousPassword = login?.password, !previousPassword.isEmpty {
            newPasswordHistory.append(PasswordHistoryView(password: previousPassword, lastUsedDate: date))
        }

        return update(
            archivedDate: archivedDate,
            collectionIds: collectionIds,
            deletedDate: deletedDate,
            folderId: folderId,
            login: login?.update(password: password, passwordRevisionDate: date),
            organizationId: organizationId,
            passwordHistory: passwordHistory(adding: newPasswordHistory),
        )
    }

    // MARK: Private

    /// Returns the cipher's password history with new entries added.
    ///
    /// Password history is stored newest-first. The existing history is sorted by date so that
    /// history in either order is normalized, the new entries are prepended, and the list is capped
    /// at `Constants.maxCipherPasswordHistoryCount` so the oldest entries are dropped. The new
    /// entries are prepended rather than sorted with the existing history so they're always kept,
    /// even if an existing entry has a later date (e.g. clock skew between devices).
    ///
    /// - Parameter newEntries: The entries to add, newest first.
    /// - Returns: The updated password history, or the existing history if there are no new entries.
    ///
    private func passwordHistory(adding newEntries: [PasswordHistoryView]) -> [PasswordHistoryView]? {
        guard !newEntries.isEmpty else { return passwordHistory }
        let existingPasswordHistory = (passwordHistory ?? []).sorted { $0.lastUsedDate > $1.lastUsedDate }
        return Array((newEntries + existingPasswordHistory).prefix(Constants.maxCipherPasswordHistoryCount))
    }

    /// Returns a copy of the existing cipher, updating any of the specified properties.
    ///
    /// - Parameters:
    ///   - archivedDate: The archived date of the cipher.
    ///   - collectionIds: The identifiers of any collections containing the cipher.
    ///   - deletedDate: The deleted date of the cipher.
    ///   - folderId: The identifier of the cipher's folder
    ///   - login: Login data if the cipher is a login.
    ///   - organizationId: The identifier of the cipher's organization.
    ///   - passwordHistory: The cipher's password history.
    /// - Returns: A copy of the existing cipher, with the specified properties updated.
    ///
    private func update( // swiftlint:disable:this function_parameter_count
        archivedDate: Date?,
        collectionIds: [String],
        deletedDate: Date?,
        folderId: String?,
        login: BitwardenSdk.LoginView?,
        organizationId: String?,
        passwordHistory: [PasswordHistoryView]?,
    ) -> CipherView {
        CipherView(
            id: id,
            organizationId: organizationId,
            folderId: folderId,
            collectionIds: collectionIds,
            key: key,
            name: name,
            notes: notes,
            type: type,
            login: login,
            identity: identity,
            card: card,
            secureNote: secureNote,
            sshKey: sshKey,
            bankAccount: bankAccount,
            driversLicense: driversLicense,
            passport: passport,
            favorite: favorite,
            reprompt: reprompt,
            organizationUseTotp: organizationUseTotp,
            edit: edit,
            permissions: permissions,
            viewPassword: viewPassword,
            localData: localData,
            attachments: attachments,
            attachmentDecryptionFailures: attachmentDecryptionFailures,
            fields: fields,
            passwordHistory: passwordHistory,
            creationDate: creationDate,
            deletedDate: deletedDate,
            revisionDate: revisionDate,
            archivedDate: archivedDate,
            partial: partial,
        )
    }
}

extension BitwardenSdk.LoginView {
    /// Returns a copy of the existing login with an updated password.
    ///
    /// - Parameters:
    ///   - password: The login's new password.
    ///   - passwordRevisionDate: The date the password was changed.
    /// - Returns: A copy of the existing login, with the specified properties updated.
    ///
    func update(password: String?, passwordRevisionDate: DateTime?) -> BitwardenSdk.LoginView {
        update(password: password, passwordRevisionDate: passwordRevisionDate, totp: totp, username: username)
    }

    /// Returns a copy of the existing login with an updated TOTP key.
    ///
    /// - Parameter totp: The TOTP key to update.
    /// - Returns: A copy of the existing login, with the specified properties updated.
    ///
    func update(totp: String?) -> BitwardenSdk.LoginView {
        update(password: password, passwordRevisionDate: passwordRevisionDate, totp: totp, username: username)
    }

    /// Returns a copy of the existing login with an updated username.
    ///
    /// - Parameter username: The username to update.
    /// - Returns: A copy of the existing login, with the specified properties updated.
    ///
    func update(username: String?) -> BitwardenSdk.LoginView {
        update(password: password, passwordRevisionDate: passwordRevisionDate, totp: totp, username: username)
    }

    // MARK: Private

    /// Returns a copy of the existing login, updating any of the specified properties.
    ///
    /// - Parameters:
    ///   - password: The login's password.
    ///   - passwordRevisionDate: The date the password was last changed.
    ///   - totp: The login's TOTP key.
    ///   - username: The login's username.
    /// - Returns: A copy of the existing login, with the specified properties updated.
    ///
    private func update(
        password: String?,
        passwordRevisionDate: DateTime?,
        totp: String?,
        username: String?,
    ) -> BitwardenSdk.LoginView {
        BitwardenSdk.LoginView(
            username: username,
            password: password,
            passwordRevisionDate: passwordRevisionDate,
            uris: uris,
            totp: totp,
            autofillOnPageLoad: autofillOnPageLoad,
            fido2Credentials: fido2Credentials,
        )
    }
} // swiftlint:disable:this file_length
