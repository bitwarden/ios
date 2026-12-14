// swiftlint:disable:this file_name
import BitwardenResources
import SwiftUI
import ViewInspector
import ViewInspectorTestHelpers
import XCTest

@testable import BitwardenKit

final class BitwardenTextValueFieldTests: BitwardenTestCase {
    // MARK: Tests

    /// The field displays the footer text when there's a footer.
    @MainActor
    func test_footer() throws {
        let subject = BitwardenTextValueField(
            title: "Title",
            value: "Value",
            footer: "Footer",
        )

        XCTAssertNoThrow(try subject.inspect().find(text: "Title"))
        XCTAssertNoThrow(try subject.inspect().find(text: "Value"))
        XCTAssertNoThrow(try subject.inspect().find(text: "Footer"))
        XCTAssertNoThrow(try subject.inspect().find(ViewType.Divider.self))
    }

    /// The field doesn't display a footer or divider when there's no footer.
    @MainActor
    func test_footer_nil() throws {
        let subject = BitwardenTextValueField(
            title: "Title",
            value: "Value",
        )

        XCTAssertNoThrow(try subject.inspect().find(text: "Value"))
        XCTAssertThrowsError(try subject.inspect().find(ViewType.Divider.self))
    }

    /// The field displays the footer text below accessory content.
    @MainActor
    func test_footer_withAccessoryContent() throws {
        var tapped = false
        let subject = BitwardenTextValueField(
            title: "Title",
            value: "Value",
            footer: "Footer",
        ) {
            Button("Accessory") { tapped = true }
        }

        XCTAssertNoThrow(try subject.inspect().find(text: "Footer"))
        try subject.inspect().find(button: "Accessory").tap()
        XCTAssertTrue(tapped)
    }
}
