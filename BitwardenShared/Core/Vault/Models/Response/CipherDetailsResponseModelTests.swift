import Foundation
import Testing

@testable import BitwardenShared

struct CipherDetailsResponseModelTests {
    // MARK: Tests

    /// `init(from:)` decodes a cipher with a type the app doesn't recognize without failing,
    /// preserving the unrecognized raw value.
    @Test
    func decode_unknownType() throws {
        let json = """
        {
          "creationDate": "2023-08-10T08:33:45.3457421Z",
          "edit": true,
          "favorite": false,
          "id": "1",
          "organizationUseTotp": false,
          "revisionDate": "2023-08-10T08:33:45.3457421Z",
          "type": 99,
          "viewPassword": true
        }
        """

        let subject = try CipherDetailsResponseModel.decoder.decode(
            CipherDetailsResponseModel.self,
            from: Data(json.utf8),
        )

        #expect(subject.type == nil)
        #expect(subject.$type == .unknown(99))
    }
}
