public extension Sequence {
    /// Returns the non-`nil` results of calling a transform on each element of the sequence. If
    /// the transform throws for an element, the error is logged to the error reporter and the
    /// element is skipped, rather than failing the whole sequence. Like `compactMap(_:)`, elements
    /// the transform returns `nil` for are also skipped, without reporting an error.
    ///
    /// This is useful when decoding or converting a list of items from the API, where one bad
    /// item (e.g. one with an unrecognized enum value) shouldn't prevent the rest from being used.
    ///
    /// ```swift
    /// let policies = responseModels.compactMap(reportingErrorsTo: errorReporter) { responseModel in
    ///     try Policy(responseModel: responseModel)
    /// }
    /// ```
    ///
    /// - Parameters:
    ///   - errorReporter: The error reporter used to log any errors thrown by the transform.
    ///   - transform: A throwing function that transforms an element of the sequence into an
    ///     optional value.
    /// - Returns: The non-`nil` results of the transform for each element that didn't throw, in
    ///   order.
    ///
    func compactMap<T>(
        reportingErrorsTo errorReporter: ErrorReporter,
        _ transform: (Element) throws -> T?,
    ) -> [T] {
        var values = [T]()
        for element in self {
            do {
                if let value = try transform(element) {
                    values.append(value)
                }
            } catch {
                errorReporter.log(error: error)
            }
        }
        return values
    }
}
