// swiftlint:disable:this file_name
import BitwardenKit
import SwiftUI
import ViewInspector
import XCTest

class BitwardenMenuFieldTests: BitwardenTestCase {
    // MARK: Types

    enum TestValue: String, CaseIterable, Menuable {
        case value1
        case value2

        var localizedName: String {
            rawValue
        }
    }

    // MARK: Properties

    var selection: TestValue!
    var subject: BitwardenMenuField<TestValue, EmptyView, EmptyView, EmptyView, Text>!

    // MARK: Setup & Teardown

    override func setUp() {
        super.setUp()
        selection = .value1
        let binding = Binding {
            self.selection!
        } set: { newValue in
            self.selection = newValue
        }
        subject = BitwardenMenuField(
            options: TestValue.allCases,
            selection: binding,
        )
    }

    override func tearDown() {
        super.tearDown()
        selection = nil
        subject = nil
    }

    // MARK: Tests

    func test_newSelection() throws {
        let picker = try subject.inspect().find(ViewType.Picker.self)
        try picker.select(value: TestValue.value2)
        XCTAssertEqual(selection, .value2)

        let menu = try subject.inspect().find(ViewType.Menu.self)
        let label = try menu.labelView().find(ViewType.Text.self).string()
        XCTAssertEqual(label, "value2")
    }

    /// An option the subtitle closure returns a value for shows that subtitle under its name in the menu.
    func test_optionSubtitle_shownForOption() throws {
        let field = subject.optionSubtitle { $0 == .value2 ? "subtitle" : nil }
        let toggles = try field.inspect().findAll(ViewType.Toggle.self)
        XCTAssertEqual(try toggles[0].findAll(ViewType.Text.self).map { try $0.string() }, ["value1"])
        XCTAssertEqual(try toggles[1].findAll(ViewType.Text.self).map { try $0.string() }, ["value2", "subtitle"])
    }

    /// Without a subtitle closure, the menu is a picker.
    func test_optionSubtitle_notSet() throws {
        XCTAssertNoThrow(try subject.inspect().find(ViewType.Picker.self))
        XCTAssertThrowsError(try subject.inspect().find(ViewType.Toggle.self))
    }

    /// A subtitle closure that returns no subtitle for any option leaves the menu a picker.
    func test_optionSubtitle_noneReturned() throws {
        let field = subject.optionSubtitle { _ in nil }
        XCTAssertNoThrow(try field.inspect().find(ViewType.Picker.self))
        XCTAssertThrowsError(try field.inspect().find(ViewType.Toggle.self))
    }

    /// With a subtitle closure, selecting an option updates the selection.
    func test_optionSubtitle_selectOption() throws {
        let field = subject.optionSubtitle { $0 == .value2 ? "subtitle" : nil }
        let toggles = try field.inspect().findAll(ViewType.Toggle.self)
        XCTAssertEqual(toggles.count, 2)
        try toggles[1].tap()
        XCTAssertEqual(selection, .value2)
    }
}
