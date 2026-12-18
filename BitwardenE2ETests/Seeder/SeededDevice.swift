// MARK: - SeededDevice

/// A device registered for a seeded account, so the server accepts login requests from it.
///
struct SeededDevice {
    /// The device identifier sent with the device's requests.
    let identifier: String

    /// The server's `DeviceType` value of the device.
    let type: Int
}
