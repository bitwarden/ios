import Foundation
import Testing

@testable import BitwardenShared

struct SendResponseModelTests {
    // MARK: Tests

    /// `init(from:)` decodes a send with a type the app doesn't recognize without failing,
    /// preserving the unrecognized raw value.
    @Test
    func decode_unknownType() throws {
        let json = """
        {
          "accessCount": 0,
          "accessId": "ACCESS_ID",
          "deletionDate": "2023-08-10T08:33:45.3457421Z",
          "disabled": false,
          "hideEmail": false,
          "id": "1",
          "key": "KEY",
          "name": "Send",
          "revisionDate": "2023-08-10T08:33:45.3457421Z",
          "type": 99
        }
        """

        let subject = try SendResponseModel.decoder.decode(
            SendResponseModel.self,
            from: Data(json.utf8),
        )

        #expect(subject.type == nil)
        #expect(subject.$type == .unknown(99))
    }
}
