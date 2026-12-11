import BitwardenKitMocks
import Foundation
import Testing

@testable import BitwardenKit

struct SequenceErrorReportingTests {
    // MARK: Types

    /// An error thrown by the transform in tests.
    struct TestError: Error, Equatable {
        let value: Int
    }

    // MARK: Tests

    /// `compactMap(reportingErrorsTo:_:)` returns an empty array and reports every error if the
    /// transform throws for every element.
    @Test
    func compactMap_allErrors() {
        let errorReporter = MockErrorReporter()

        let subject = [1, 2].compactMap(reportingErrorsTo: errorReporter) { value -> Int in
            throw TestError(value: value)
        }

        #expect(subject.isEmpty)
        #expect(errorReporter.errors as? [TestError] == [TestError(value: 1), TestError(value: 2)])
    }

    /// `compactMap(reportingErrorsTo:_:)` returns an empty array for an empty sequence.
    @Test
    func compactMap_empty() {
        let errorReporter = MockErrorReporter()

        let subject = [Int]().compactMap(reportingErrorsTo: errorReporter) { $0 }

        #expect(subject.isEmpty)
        #expect(errorReporter.errors.isEmpty)
    }

    /// `compactMap(reportingErrorsTo:_:)` skips the elements the transform throws for, reports
    /// each error in order, and returns the remaining results in order.
    @Test
    func compactMap_errors() {
        let errorReporter = MockErrorReporter()

        let subject = [1, 2, 3, 4, 5].compactMap(reportingErrorsTo: errorReporter) { value in
            guard value.isMultiple(of: 2) else { throw TestError(value: value) }
            return value * 10
        }

        #expect(subject == [20, 40])
        #expect(errorReporter.errors as? [TestError] == [
            TestError(value: 1),
            TestError(value: 3),
            TestError(value: 5),
        ])
    }

    /// `compactMap(reportingErrorsTo:_:)` skips the elements the transform returns `nil` for,
    /// without reporting an error, alongside the elements it throws for.
    @Test
    func compactMap_nils() {
        let errorReporter = MockErrorReporter()

        let subject = [1, 2, 3, 4, 5].compactMap(reportingErrorsTo: errorReporter) { value -> Int? in
            if value == 1 { throw TestError(value: value) }
            return value.isMultiple(of: 2) ? value : nil
        }

        #expect(subject == [2, 4])
        #expect(errorReporter.errors as? [TestError] == [TestError(value: 1)])
    }

    /// `compactMap(reportingErrorsTo:_:)` returns every result in order and reports nothing if the
    /// transform doesn't throw.
    @Test
    func compactMap_noErrors() {
        let errorReporter = MockErrorReporter()

        let subject = [1, 2, 3].compactMap(reportingErrorsTo: errorReporter) { $0 * 2 }

        #expect(subject == [2, 4, 6])
        #expect(errorReporter.errors.isEmpty)
    }
}
