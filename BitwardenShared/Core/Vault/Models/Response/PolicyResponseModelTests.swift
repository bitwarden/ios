import Foundation
import Testing

@testable import BitwardenShared
@testable import BitwardenSharedMocks

struct PolicyResponseModelTests {
    // MARK: Tests

    /// `init(from:)` decodes a policy with a known type.
    @Test
    func decode_knownType() throws {
        let json = #"{"enabled": true, "id": "1", "organizationId": "org-1", "type": 6}"#

        let subject = try JSONDecoder().decode(PolicyResponseModel.self, from: Data(json.utf8))

        #expect(subject.type == .disableSend)
        #expect(subject.$type == .known(.disableSend))
    }

    /// `init(from:)` throws a `keyNotFound` error for a policy with a missing type.
    @Test
    func decode_missingType() {
        let json = #"{"enabled": true, "id": "1", "organizationId": "org-1"}"#

        #expect {
            try JSONDecoder().decode(PolicyResponseModel.self, from: Data(json.utf8))
        } throws: { error in
            guard case let DecodingError.keyNotFound(key, _) = error else { return false }
            return key.stringValue == "type"
        }
    }

    /// `init(from:)` throws a `valueNotFound` error for a policy with a `null` type.
    @Test
    func decode_nullType() {
        let json = #"{"enabled": true, "id": "1", "organizationId": "org-1", "type": null}"#

        #expect {
            try JSONDecoder().decode(PolicyResponseModel.self, from: Data(json.utf8))
        } throws: { error in
            guard case let DecodingError.valueNotFound(_, context) = error else { return false }
            return context.codingPath.last?.stringValue == "type"
        }
    }

    /// `init(from:)` decodes a list of policies containing a policy type the app doesn't
    /// recognize without failing, preserving the unrecognized raw value.
    @Test
    func decode_unknownType() throws {
        let json = """
        [
          {"enabled": true, "id": "1", "organizationId": "org-1", "type": 6},
          {"enabled": true, "id": "2", "organizationId": "org-1", "type": 99}
        ]
        """

        let subject = try JSONDecoder().decode([PolicyResponseModel].self, from: Data(json.utf8))

        #expect(subject.map(\.type) == [.disableSend, nil])
        #expect(subject[1].$type == .unknown(99))
    }

    /// `encode(to:)` encodes an unrecognized policy type with its original raw value.
    @Test
    func encode_unknownType_roundTripsRawValue() throws {
        var subject = PolicyResponseModel.fixture()
        subject.$type = .unknown(99)

        let data = try JSONEncoder().encode(subject)
        let json = try #require(JSONSerialization.jsonObject(with: data) as? [String: Any])
        #expect(json["type"] as? Int == 99)

        let decoded = try JSONDecoder().decode(PolicyResponseModel.self, from: data)
        #expect(decoded == subject)
        #expect(decoded.$type == .unknown(99))
    }
}
