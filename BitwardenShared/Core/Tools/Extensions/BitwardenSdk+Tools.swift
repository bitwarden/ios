// swiftlint:disable:this file_name

import BitwardenKit
import BitwardenSdk
import Foundation

// MARK: - Sends

extension SendDataModel {
    init(sendItem: SendItem) throws {
        // The SDK already hands back the sealed cipher blob the API stores verbatim.
        // TODO: PM-41094 - Share: `SendItemMetadata.itemId` has no counterpart on `SendDataModel`,
        // so it isn't carried over to the API model.
        self.init(
            data: sendItem.data,
            encryptionVersion: Int(sendItem.encryptionVersion.rawValue),
        )
    }
}

extension SendFileModel {
    init(sendFile: SendFile) {
        self.init(
            fileName: sendFile.fileName,
            id: sendFile.id,
            size: sendFile.size,
            sizeName: sendFile.sizeName,
        )
    }
}

extension SendResponseModel {
    init(send: Send) throws {
        guard let id = send.id, let accessId = send.accessId else { throw DataMappingError.missingId }
        guard let type = SendType(sendType: send.type) else { throw DataMappingError.invalidData }
        try self.init(
            accessCount: send.accessCount,
            accessId: accessId,
            authType: SendAuthType(authType: send.authType),
            data: send.data.map(SendDataModel.init),
            deletionDate: send.deletionDate,
            disabled: send.disabled,
            emails: send.emails,
            expirationDate: send.expirationDate,
            file: send.file.map(SendFileModel.init),
            hideEmail: send.hideEmail,
            id: id,
            key: send.key,
            maxAccessCount: send.maxAccessCount,
            name: send.name,
            notes: send.notes,
            password: send.password,
            revisionDate: send.revisionDate,
            text: send.text.map(SendTextModel.init),
            type: type,
        )
    }
}

extension SendTextModel {
    init(sendText: SendText) {
        self.init(
            hidden: sendText.hidden,
            text: sendText.text,
        )
    }
}

extension SendType {
    /// Creates a `SendType` from the SDK's `SendType`.
    ///
    /// - Parameter sendType: The SDK's `SendType`.
    /// - Returns: The matching `SendType`, or `nil` if the app doesn't support the SDK's type yet.
    ///
    init?(sendType: BitwardenSdk.SendType) {
        switch sendType {
        case .file:
            self = .file
        case .text:
            self = .text
        // TODO: PM-41094 - Share: Implement Share panel and vault item menu integration.
        case .item:
            return nil
        }
    }
}

// MARK: - Sends (BitwardenSdk)

extension BitwardenSdk.Send {
    /// Creates a `Send` from a persisted `SendData` object.
    ///
    /// - Parameter sendData: The persisted send data.
    /// - Throws: `DataMappingError.invalidData` if the send data's model can't be decoded, or an
    ///   `UnknownEnumValueError` if the send's type isn't recognized by this version of the app.
    ///
    init(sendData: SendData) throws {
        guard let model = sendData.model else {
            throw DataMappingError.invalidData
        }
        try self.init(sendResponseModel: model)
    }

    /// Creates a `Send` from a `SendResponseModel`.
    ///
    /// - Parameter model: The send response model from the API.
    /// - Throws: An `UnknownEnumValueError` if the send's type isn't recognized by this version of
    ///   the app, or an error if the send's item data can't be mapped.
    ///
    init(sendResponseModel model: SendResponseModel) throws {
        let type = try model.$type.requireKnown(itemId: model.id)
        try self.init(
            id: model.id,
            accessId: model.accessId,
            name: model.name,
            notes: model.notes,
            key: model.key,
            password: model.password,
            type: BitwardenSdk.SendType(type: type),
            file: model.file.map(SendFile.init),
            text: model.text.map(SendText.init),
            data: model.data.map(SendItem.init),
            maxAccessCount: model.maxAccessCount,
            accessCount: model.accessCount,
            disabled: model.disabled,
            hideEmail: model.hideEmail,
            revisionDate: model.revisionDate,
            deletionDate: model.deletionDate,
            expirationDate: model.expirationDate,
            emails: model.emails,
            authType: model.authType?.sdkAuthType ?? .none,
        )
    }
}

extension BitwardenSdk.SendType {
    init(type: SendType) {
        switch type {
        case .file:
            self = .file
        case .text:
            self = .text
        }
    }
}

extension BitwardenSdk.SendItem {
    init(sendDataModel model: SendDataModel) throws {
        guard let data = model.data else {
            throw DataMappingError.invalidData
        }

        // A missing encryption version defaults to v1, matching the SDK.
        var encryptionVersion = BitwardenSdk.SendEncryptionType.v1
        if let rawVersion = model.encryptionVersion {
            guard let version = UInt8(exactly: rawVersion).flatMap(BitwardenSdk.SendEncryptionType.init) else {
                throw DataMappingError.invalidData
            }
            encryptionVersion = version
        }

        // The API model stores the sealed cipher blob verbatim, so it's passed straight through.
        // TODO: PM-41094 - Share: `SendDataModel` carries no item ID, folder, collection,
        // organization or date information, so the metadata can't be round-tripped from the API
        // response yet.
        self.init(
            encryptionVersion: encryptionVersion,
            data: data,
            metadata: SendItemMetadata(
                itemId: "",
                folderName: nil,
                collectionNames: nil,
                organizationName: nil,
                creationDate: nil,
                revisionDate: nil,
            ),
        )
    }
}

extension BitwardenSdk.SendFile {
    init(sendFileModel model: SendFileModel) {
        self.init(
            id: model.id,
            fileName: model.fileName,
            size: model.size,
            sizeName: model.sizeName,
        )
    }
}

extension BitwardenSdk.SendText {
    init(sendTextModel model: SendTextModel) {
        self.init(
            text: model.text,
            hidden: model.hidden,
        )
    }
}
