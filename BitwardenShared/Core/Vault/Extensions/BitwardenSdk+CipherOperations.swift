// swiftlint:disable:this file_name

import BitwardenKit
import BitwardenSdk

// MARK: - AttachmentsClientProtocol

extension AttachmentsClientProtocol {
    /// Creates an attachment on a cipher with the SDK. This creates the attachment on the server,
    /// but the attachment's file still needs to be uploaded to the returned upload URL.
    ///
    /// - Parameters:
    ///   - request: The request containing the encrypted attachment's details.
    ///   - cipherId: The ID of the cipher to add the attachment to.
    /// - Returns: The created attachment, including the URL and method for uploading its file.
    /// - Throws: A `ServerError` if the server rejected the request, otherwise the underlying error.
    ///
    func createAttachment(_ request: CreateAttachmentRequest, cipherId: String) async throws -> CreatedAttachment {
        try await ServerError.mappingSdkApiErrors {
            try await createAttachment(cipherId: cipherId, request: request)
        }
    }

    /// Deletes an attachment from a cipher with the SDK, which deletes it from the server and local
    /// storage.
    ///
    /// - Parameters:
    ///   - id: The ID of the attachment to delete.
    ///   - cipherId: The ID of the cipher that the attachment belongs to.
    /// - Returns: The updated cipher.
    /// - Throws: A `ServerError` if the server rejected the request, otherwise the underlying error.
    ///
    @discardableResult
    func deleteAttachment(id: String, cipherId: String) async throws -> Cipher {
        try await ServerError.mappingSdkApiErrors {
            try await deleteAttachment(cipherId: cipherId, attachmentId: id)
        }
    }
}

// MARK: - CipherCreateRequest

extension CipherCreateRequest {
    /// Initializes a `CipherCreateRequest` from a new `CipherView`.
    ///
    /// The SDK generates a new cipher key when creating the cipher and encrypts all of the cipher's
    /// data with it, so any `key` on the view isn't sent. Attachments aren't sent since their keys
    /// are encrypted with the view's cipher key; attachments are added after the cipher is created.
    ///
    /// - Parameter cipherView: The cipher view to create.
    /// - Throws: `DataMappingError.invalidData` if the view's type-specific data is missing.
    ///
    init(cipherView: CipherView) throws {
        try self.init(
            organizationId: cipherView.organizationId,
            collectionIds: cipherView.collectionIds,
            folderId: cipherView.folderId,
            name: cipherView.name,
            notes: cipherView.notes,
            favorite: cipherView.favorite,
            reprompt: cipherView.reprompt,
            type: CipherViewType(cipherView: cipherView),
            fields: cipherView.fields ?? [],
            archivedDate: cipherView.archivedDate,
        )
    }
}

// MARK: - CipherEditRequest

extension CipherEditRequest {
    /// Initializes a `CipherEditRequest` from an existing `CipherView`.
    ///
    /// This mirrors the SDK's `CipherView` to `CipherEditRequest` conversion. The cipher's `key` is
    /// preserved so data encrypted with it (e.g. Fido2 credentials and attachment keys) remains
    /// decryptable. Password history isn't sent; the SDK derives it from the stored cipher.
    ///
    /// - Parameter cipherView: The cipher view containing the edits.
    /// - Throws: `DataMappingError.missingId` if the view doesn't have an ID, or
    ///   `DataMappingError.invalidData` if the view's type-specific data is missing.
    ///
    init(cipherView: CipherView) throws {
        guard let id = cipherView.id else { throw DataMappingError.missingId }
        try self.init(
            id: id,
            organizationId: cipherView.organizationId,
            folderId: cipherView.folderId,
            favorite: cipherView.favorite,
            reprompt: cipherView.reprompt,
            name: cipherView.name,
            notes: cipherView.notes,
            fields: cipherView.fields ?? [],
            type: CipherViewType(cipherView: cipherView),
            revisionDate: cipherView.revisionDate,
            archivedDate: cipherView.archivedDate,
            attachments: cipherView.attachments ?? [],
            key: cipherView.key,
        )
    }
}

// MARK: - CipherPartialEditRequest

extension CipherPartialEditRequest {
    /// Initializes a `CipherPartialEditRequest` from an existing `CipherView`, used to update the
    /// folder and favorite status of a cipher that the user doesn't have permission to edit.
    ///
    /// - Parameter cipherView: The cipher view containing the edits.
    /// - Throws: `DataMappingError.missingId` if the view doesn't have an ID.
    ///
    init(cipherView: CipherView) throws {
        guard let id = cipherView.id else { throw DataMappingError.missingId }
        self.init(
            id: id,
            folderId: cipherView.folderId,
            favorite: cipherView.favorite,
        )
    }
}

// MARK: - CipherViewType

extension CipherViewType {
    /// Initializes a `CipherViewType` from the type-specific data of a `CipherView`.
    ///
    /// - Parameter cipherView: The cipher view containing the type-specific data.
    /// - Throws: `DataMappingError.invalidData` if the data for the view's type is missing.
    ///
    init(cipherView: CipherView) throws {
        let viewType: CipherViewType? = switch cipherView.type {
        case .bankAccount: cipherView.bankAccount.map(CipherViewType.bankAccount)
        case .card: cipherView.card.map(CipherViewType.card)
        case .driversLicense: cipherView.driversLicense.map(CipherViewType.driversLicense)
        case .identity: cipherView.identity.map(CipherViewType.identity)
        case .login: cipherView.login.map(CipherViewType.login)
        case .passport: cipherView.passport.map(CipherViewType.passport)
        case .secureNote: cipherView.secureNote.map(CipherViewType.secureNote)
        case .sshKey: cipherView.sshKey.map(CipherViewType.sshKey)
        }
        guard let viewType else { throw DataMappingError.invalidData }
        self = viewType
    }
}

// MARK: - CiphersClientProtocol

extension CiphersClientProtocol {
    /// Creates a new cipher with the SDK, which saves it to the server and local storage.
    ///
    /// - Parameter cipherView: The cipher view to create.
    /// - Returns: The created cipher.
    /// - Throws: A `ServerError` if the server rejected the request, otherwise the underlying error.
    ///
    func createCipher(_ cipherView: CipherView) async throws -> CipherView {
        let request = try CipherCreateRequest(cipherView: cipherView)
        return try await ServerError.mappingSdkApiErrors {
            try await create(request: request)
        }
    }

    /// Permanently deletes a cipher with the SDK, which deletes it from the server and local storage.
    ///
    /// - Parameter id: The ID of the cipher to delete.
    /// - Throws: A `ServerError` if the server rejected the request, otherwise the underlying error.
    ///
    func deleteCipher(id: String) async throws {
        try await ServerError.mappingSdkApiErrors {
            try await delete(cipherId: id)
        }
    }

    /// Saves the edits to an existing cipher with the SDK, which saves it to the server and local
    /// storage. If the user doesn't have permission to edit the cipher, only the folder and
    /// favorite status are updated.
    ///
    /// - Parameter cipherView: The cipher view containing the edits.
    /// - Returns: The updated cipher.
    /// - Throws: A `ServerError` if the server rejected the request (e.g. the cipher is out of
    ///   date), otherwise the underlying error.
    ///
    func editCipher(_ cipherView: CipherView) async throws -> CipherView {
        if cipherView.edit {
            let request = try CipherEditRequest(cipherView: cipherView)
            return try await ServerError.mappingSdkApiErrors {
                try await edit(request: request)
            }
        } else {
            let request = try CipherPartialEditRequest(cipherView: cipherView)
            return try await ServerError.mappingSdkApiErrors {
                try await editPartial(request: request)
            }
        }
    }

    /// Restores a cipher from the trash with the SDK, which saves it to the server and local storage.
    ///
    /// - Parameter id: The ID of the cipher to restore.
    /// - Returns: The restored cipher.
    /// - Throws: A `ServerError` if the server rejected the request, otherwise the underlying error.
    ///
    @discardableResult
    func restoreCipher(id: String) async throws -> CipherView {
        try await ServerError.mappingSdkApiErrors {
            try await restore(cipherId: id)
        }
    }

    /// Shares a cipher with an organization using the SDK. The SDK moves the cipher to the
    /// organization, adds it to the collections, and saves it to the server and local storage.
    ///
    /// The SDK uses the cipher in local storage as the original cipher when updating the cipher's
    /// password history.
    ///
    /// - Parameters:
    ///   - cipherView: The cipher to share.
    ///   - organizationId: The ID of the organization to share the cipher with.
    ///   - collectionIds: The IDs of the collections to add the cipher to.
    /// - Returns: The shared cipher.
    /// - Throws: A `ServerError` if the server rejected the request, otherwise the underlying error.
    ///
    @discardableResult
    func shareCipher(
        _ cipherView: CipherView,
        organizationId: String,
        collectionIds: [String],
    ) async throws -> CipherView {
        try await ServerError.mappingSdkApiErrors {
            try await shareCipher(
                cipherView: cipherView,
                organizationId: organizationId,
                collectionIds: collectionIds,
                originalCipherView: nil,
            )
        }
    }

    /// Shares multiple ciphers with an organization using the SDK. The SDK moves the ciphers to the
    /// organization, adds them to the collections, and saves them to the server and local storage.
    ///
    /// - Parameters:
    ///   - cipherViews: The ciphers to share.
    ///   - organizationId: The ID of the organization to share the ciphers with.
    ///   - collectionIds: The IDs of the collections to add the ciphers to.
    /// - Returns: The shared ciphers.
    /// - Throws: A `ServerError` if the server rejected the request, otherwise the underlying error.
    ///
    @discardableResult
    func shareCiphers(
        _ cipherViews: [CipherView],
        organizationId: String,
        collectionIds: [String],
    ) async throws -> [CipherView] {
        try await ServerError.mappingSdkApiErrors {
            try await shareCiphersBulk(
                cipherViews: cipherViews,
                organizationId: organizationId,
                collectionIds: collectionIds,
            )
        }
    }

    /// Moves a cipher to the trash with the SDK, which saves it to the server and local storage.
    ///
    /// - Parameter id: The ID of the cipher to move to the trash.
    /// - Throws: A `ServerError` if the server rejected the request, otherwise the underlying error.
    ///
    func softDeleteCipher(id: String) async throws {
        try await ServerError.mappingSdkApiErrors {
            try await softDelete(cipherId: id)
        }
    }

    /// Updates the collections of a cipher with the SDK, which saves it to the server and local
    /// storage.
    ///
    /// - Parameters:
    ///   - id: The ID of the cipher to update.
    ///   - collectionIds: The IDs of the collections the cipher should be in.
    /// - Returns: The updated cipher.
    /// - Throws: A `ServerError` if the server rejected the request, otherwise the underlying error.
    ///   If the user no longer has access to the cipher after the update, the server doesn't return
    ///   it and the SDK throws `BitwardenError.EditCipher(.MissingField)`.
    ///
    @discardableResult
    func updateCipherCollections(id: String, collectionIds: [String]) async throws -> CipherView {
        try await ServerError.mappingSdkApiErrors {
            try await updateCollection(cipherId: id, collectionIds: collectionIds)
        }
    }
}

// MARK: - FileUploadType

extension FileUploadType {
    /// Initializes a `FileUploadType` from the SDK's `AttachmentFileUploadType`.
    ///
    /// - Parameter attachmentFileUploadType: The SDK's method for uploading an attachment's file.
    ///
    init(_ attachmentFileUploadType: AttachmentFileUploadType) {
        switch attachmentFileUploadType {
        case .azure:
            self = .azure
        case .direct:
            self = .direct
        }
    }
}
