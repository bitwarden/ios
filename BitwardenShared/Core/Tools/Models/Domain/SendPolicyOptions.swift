import BitwardenSdk
import Foundation

// MARK: - SendPolicyOptions

/// The set of Send restrictions enforced by the Send Controls policy for the active user.
///
struct SendPolicyOptions: Equatable, Sendable {
    // MARK: Properties

    /// The domains that recipient emails must match when email verification ("Specific people") is
    /// the enforced access type. Empty when there is no domain restriction.
    var allowedDomains: [String] = []

    /// The access type the user is required to use, or `nil` if the access type is unrestricted.
    var enforcedAccessType: SendAccessType?

    /// The number of hours from creation the user is required to use as the Send deletion date, or
    /// `nil` if the deletion date is unrestricted.
    var enforcedDeletionDateHours: Int?

    /// The Send type the user is required to use, or `nil` if both types are allowed (unrestricted)
    /// or no type is allowed (in which case `isSendDisabled` is `true`).
    var enforcedSendType: SendType?

    /// Whether the hide-email option is disabled.
    var isHideEmailDisabled = false

    /// Whether creating and editing Sends is disabled.
    var isSendDisabled = false
}

extension SendPolicyOptions {
    /// Creates the Send policy options from the Send Controls policies that apply to the user.
    ///
    /// When multiple policies apply, a restriction is enforced if *any* applying policy enables it.
    /// Additionally:
    /// - The enforced access type is resolved to the most restrictive across all applying policies
    ///   (email verification > password protection > no access control).
    /// - The enforced access control (`whoCanAccess`) values are ordered by restrictiveness and the
    ///   highest value wins.
    /// - The allowed Send types are the intersection of every policy's `allowedSendTypes`. When
    ///   exactly one type remains, it's enforced; when none remain, Sends are disabled.
    /// - The enforced deletion date is the most restrictive (shortest timeframe, i.e. the minimum
    ///   number of hours) across all applying policies.
    ///
    /// - The allowed domains are the combined domains of every policy that enforces email
    ///   verification, so a user in multiple organizations can send to any of their domains.
    ///
    /// - Parameter sendControlsPolicies: The `sendControls` policies applying to the active user.
    ///
    init(sendControlsPolicies policies: [Policy]) {
        let enforcedAccessType = SendAccessType(
            whoCanAccessPolicyValue: policies.compactMap { $0[.whoCanAccess]?.intValue }.max(),
        )
        let allowedSendTypes = Self.allowedSendTypes(from: policies)

        self.init(
            allowedDomains: enforcedAccessType == .specificPeople ? Self.allowedDomains(from: policies) : [],
            enforcedAccessType: enforcedAccessType,
            enforcedDeletionDateHours: policies.compactMap { $0[.deletionHours]?.intValue }.min(),
            enforcedSendType: allowedSendTypes?.count == 1 ? allowedSendTypes?.first : nil,
            isHideEmailDisabled: policies.contains { $0[.disableHideEmail]?.boolValue == true },
            isSendDisabled: policies.contains { $0[.disableSend]?.boolValue == true }
                || allowedSendTypes?.isEmpty == true,
        )
    }

    /// Determines the domains that recipient emails must match from the applying `sendControls`
    /// policies.
    ///
    /// Domain restrictions only apply to email verification, so only policies enforcing it
    /// contribute. The server sends `allowedDomains` as a comma-separated string
    /// (e.g. "acme.com, acme.co"). Domains from all contributing policies are combined, ordered by
    /// policy revision date and de-duplicated case-insensitively.
    ///
    /// - Parameter policies: The `sendControls` policies applying to the active user.
    /// - Returns: The allowed domains, or an empty array if there is no domain restriction.
    ///
    private static func allowedDomains(from policies: [Policy]) -> [String] {
        var seenDomains = Set<String>()
        return policies
            .filter { SendAccessType(whoCanAccessPolicyValue: $0[.whoCanAccess]?.intValue) == .specificPeople }
            .sorted { ($0.revisionDate ?? .distantFuture) < ($1.revisionDate ?? .distantFuture) }
            .flatMap { ($0[.allowedDomains]?.stringValue ?? "").split(separator: ",") }
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { !$0.isEmpty && seenDomains.insert($0.lowercased()).inserted }
    }

    /// Determines the Send types the user is allowed to create from the applying `sendControls`
    /// policies.
    ///
    /// The server sends `allowedSendTypes` as an array of `SendType` raw values (`0` = text,
    /// `1` = file). The allowed types are the intersection across every policy that specifies
    /// `allowedSendTypes`, so the user can only create types that every organization allows.
    /// Policies without `allowedSendTypes` don't restrict the type and are excluded. Raw values
    /// this app doesn't recognize are dropped, so a policy allowing only unknown types contributes
    /// an empty set.
    ///
    /// - Parameter policies: The `sendControls` policies applying to the active user.
    /// - Returns: The allowed `SendType`s, or `nil` if no policy restricts the type. An empty set
    ///   means no supported type is allowed.
    ///
    private static func allowedSendTypes(from policies: [Policy]) -> Set<SendType>? {
        policies
            .compactMap { $0[.allowedSendTypes]?.arrayValue }
            .map { allowedTypes in
                Set(
                    allowedTypes
                        .compactMap(\.intValue)
                        .compactMap(SendType.init(rawValue:))
                        .filter(SendType.allCases.contains),
                )
            }
            .reduce(nil as Set<SendType>?) { result, allowedTypes in
                result?.intersection(allowedTypes) ?? allowedTypes
            }
    }

    /// Determines whether the given `sendView`'s type is restricted by these Send policy options.
    ///
    /// - Parameter sendView: The `SendView` to check.
    /// - Returns: `true` if the Send's type isn't the one enforced by policy.
    ///
    func isSendTypeRestricted(for sendView: SendView) -> Bool {
        guard let enforcedSendType else { return false }
        return SendType(sendType: sendView.type) != enforcedSendType
    }
}
