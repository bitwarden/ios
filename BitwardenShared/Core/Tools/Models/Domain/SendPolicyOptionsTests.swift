import BitwardenKit
import BitwardenSdk
import Foundation
import TestHelpers
import Testing

@testable import BitwardenShared
@testable import BitwardenSharedMocks

// MARK: - SendPolicyOptionsTests

struct SendPolicyOptionsTests { // swiftlint:disable:this type_body_length
    // MARK: init(sendControlsPolicies:) Tests

    /// `init(sendControlsPolicies:)` reads the allowed domains from the enforcing policy's
    /// comma-separated `allowedDomains` string, trimming whitespace.
    @Test
    func init_sendControlsPolicies_allowedDomains() {
        let subject = SendPolicyOptions(sendControlsPolicies: [
            .fixture(
                data: [
                    PolicyOptionType.whoCanAccess.rawValue: .int(2),
                    PolicyOptionType.allowedDomains.rawValue: .string("acme.com, acme.co"),
                ],
                type: .sendControls,
            ),
        ])
        #expect(subject.allowedDomains == ["acme.com", "acme.co"])
    }

    /// `init(sendControlsPolicies:)` disables the hide email option when a policy enables the
    /// `disableHideEmail` option.
    @Test
    func init_sendControlsPolicies_disableHideEmail() {
        let subject = SendPolicyOptions(sendControlsPolicies: [
            .fixture(data: [PolicyOptionType.disableHideEmail.rawValue: .bool(true)], type: .sendControls),
        ])
        #expect(subject.isHideEmailDisabled)
    }

    /// `init(sendControlsPolicies:)` disables Sends when a policy enables the `disableSend` option.
    @Test
    func init_sendControlsPolicies_disableSend() {
        let subject = SendPolicyOptions(sendControlsPolicies: [
            .fixture(data: [PolicyOptionType.disableSend.rawValue: .bool(true)], type: .sendControls),
        ])
        #expect(subject.isSendDisabled)
    }

    /// `init(sendControlsPolicies:)` disables Sends when *any* applying policy enables it.
    @Test
    func init_sendControlsPolicies_disableSend_multiplePolicies_enforcesIfAny() {
        let subject = SendPolicyOptions(sendControlsPolicies: [
            .fixture(data: [PolicyOptionType.disableSend.rawValue: .bool(false)], id: "a", type: .sendControls),
            .fixture(data: [PolicyOptionType.disableSend.rawValue: .bool(true)], id: "b", type: .sendControls),
        ])
        #expect(subject.isSendDisabled)
    }

    /// `init(sendControlsPolicies:)` enforces no restrictions when there are no applying policies.
    @Test
    func init_sendControlsPolicies_empty() {
        let subject = SendPolicyOptions(sendControlsPolicies: [])
        #expect(subject.allowedDomains.isEmpty)
        #expect(subject.enforcedAccessType == nil)
        #expect(subject.enforcedDeletionDateHours == nil)
        #expect(subject.enforcedSendType == nil)
        #expect(!subject.isHideEmailDisabled)
        #expect(!subject.isSendDisabled)
    }

    /// `init(sendControlsPolicies:)` maps the `whoCanAccess` option to the enforced access type.
    @Test
    func init_sendControlsPolicies_enforcedAccessType() {
        #expect(
            SendPolicyOptions(sendControlsPolicies: [
                .fixture(data: [PolicyOptionType.whoCanAccess.rawValue: .int(1)], type: .sendControls),
            ]).enforcedAccessType == .anyoneWithPassword,
        )
        #expect(
            SendPolicyOptions(sendControlsPolicies: [
                .fixture(data: [PolicyOptionType.whoCanAccess.rawValue: .int(2)], type: .sendControls),
            ]).enforcedAccessType == .specificPeople,
        )
        #expect(
            SendPolicyOptions(sendControlsPolicies: [
                .fixture(data: [PolicyOptionType.whoCanAccess.rawValue: .int(0)], type: .sendControls),
            ]).enforcedAccessType == nil,
        )
        #expect(
            SendPolicyOptions(sendControlsPolicies: [.fixture(type: .sendControls)]).enforcedAccessType == nil,
        )
    }

    /// `init(sendControlsPolicies:)` resolves the access type to the most restrictive across all
    /// applying policies — email verification beats password protection regardless of revision date.
    @Test
    func init_sendControlsPolicies_enforcedAccessType_emailVerificationBeatsPassword() {
        let subject = SendPolicyOptions(sendControlsPolicies: [
            .fixture(
                data: [PolicyOptionType.whoCanAccess.rawValue: .int(1)],
                id: "password-later",
                revisionDate: Date(year: 2024, month: 6, day: 1),
                type: .sendControls,
            ),
            .fixture(
                data: [PolicyOptionType.whoCanAccess.rawValue: .int(2)],
                id: "email-earlier",
                revisionDate: Date(year: 2024, month: 1, day: 1),
                type: .sendControls,
            ),
        ])
        #expect(subject.enforcedAccessType == .specificPeople)
    }

    /// `init(sendControlsPolicies:)` enforces password protection over no access control.
    @Test
    func init_sendControlsPolicies_enforcedAccessType_passwordBeatsNoAccessControl() {
        let subject = SendPolicyOptions(sendControlsPolicies: [
            .fixture(data: [PolicyOptionType.whoCanAccess.rawValue: .int(0)], id: "none", type: .sendControls),
            .fixture(data: [PolicyOptionType.whoCanAccess.rawValue: .int(1)], id: "password", type: .sendControls),
        ])
        #expect(subject.enforcedAccessType == .anyoneWithPassword)
    }

    /// `init(sendControlsPolicies:)` combines the allowed domains of every policy enforcing email
    /// verification, ordered by policy revision date.
    @Test
    func init_sendControlsPolicies_allowedDomains_multipleEmailPolicies_combinesDomains() {
        let subject = SendPolicyOptions(sendControlsPolicies: [
            .fixture(
                data: [
                    PolicyOptionType.whoCanAccess.rawValue: .int(2),
                    PolicyOptionType.allowedDomains.rawValue: .string("later.com, later.co"),
                ],
                id: "later",
                revisionDate: Date(year: 2024, month: 6, day: 1),
                type: .sendControls,
            ),
            .fixture(
                data: [
                    PolicyOptionType.whoCanAccess.rawValue: .int(2),
                    PolicyOptionType.allowedDomains.rawValue: .string("earlier.com"),
                ],
                id: "earlier",
                revisionDate: Date(year: 2024, month: 1, day: 1),
                type: .sendControls,
            ),
        ])
        #expect(subject.enforcedAccessType == .specificPeople)
        #expect(subject.allowedDomains == ["earlier.com", "later.com", "later.co"])
    }

    /// `init(sendControlsPolicies:)` de-duplicates domains shared by multiple policies,
    /// case-insensitively, keeping the first occurrence.
    @Test
    func init_sendControlsPolicies_allowedDomains_multipleEmailPolicies_deduplicates() {
        let subject = SendPolicyOptions(sendControlsPolicies: [
            .fixture(
                data: [
                    PolicyOptionType.whoCanAccess.rawValue: .int(2),
                    PolicyOptionType.allowedDomains.rawValue: .string("Acme.com, shared.com"),
                ],
                id: "a",
                revisionDate: Date(year: 2024, month: 1, day: 1),
                type: .sendControls,
            ),
            .fixture(
                data: [
                    PolicyOptionType.whoCanAccess.rawValue: .int(2),
                    PolicyOptionType.allowedDomains.rawValue: .string("acme.com, other.com"),
                ],
                id: "b",
                revisionDate: Date(year: 2024, month: 6, day: 1),
                type: .sendControls,
            ),
        ])
        #expect(subject.allowedDomains == ["Acme.com", "shared.com", "other.com"])
    }

    /// `init(sendControlsPolicies:)` ignores the allowed domains of policies that don't enforce
    /// email verification.
    @Test
    func init_sendControlsPolicies_allowedDomains_ignoresNonEmailPolicies() {
        let subject = SendPolicyOptions(sendControlsPolicies: [
            .fixture(
                data: [
                    PolicyOptionType.whoCanAccess.rawValue: .int(2),
                    PolicyOptionType.allowedDomains.rawValue: .string("email.com"),
                ],
                id: "email",
                type: .sendControls,
            ),
            .fixture(
                data: [
                    PolicyOptionType.whoCanAccess.rawValue: .int(1),
                    PolicyOptionType.allowedDomains.rawValue: .string("password.com"),
                ],
                id: "password",
                type: .sendControls,
            ),
        ])
        #expect(subject.allowedDomains == ["email.com"])
    }

    /// `init(sendControlsPolicies:)` enforces no domain restriction when email verification isn't
    /// the enforced access type.
    @Test
    func init_sendControlsPolicies_allowedDomains_emailVerificationNotEnforced() {
        let subject = SendPolicyOptions(sendControlsPolicies: [
            .fixture(
                data: [
                    PolicyOptionType.whoCanAccess.rawValue: .int(1),
                    PolicyOptionType.allowedDomains.rawValue: .string("acme.com"),
                ],
                type: .sendControls,
            ),
        ])
        #expect(subject.allowedDomains.isEmpty)
    }

    /// `init(sendControlsPolicies:)` reads the enforced deletion date hours from a policy's
    /// `deletionHours` option.
    @Test
    func init_sendControlsPolicies_enforcedDeletionDateHours() {
        let subject = SendPolicyOptions(sendControlsPolicies: [
            .fixture(data: [PolicyOptionType.deletionHours.rawValue: .int(168)], type: .sendControls),
        ])
        #expect(subject.enforcedDeletionDateHours == 168)
    }

    /// `init(sendControlsPolicies:)` enforces no deletion date when no policy specifies
    /// `deletionHours`.
    @Test
    func init_sendControlsPolicies_enforcedDeletionDateHours_missing() {
        let subject = SendPolicyOptions(sendControlsPolicies: [.fixture(type: .sendControls)])
        #expect(subject.enforcedDeletionDateHours == nil)
    }

    /// `init(sendControlsPolicies:)` enforces the most restrictive deletion date (the shortest
    /// timeframe, i.e. the minimum hours) across applying policies.
    @Test
    func init_sendControlsPolicies_enforcedDeletionDateHours_multiplePolicies_shortestWins() {
        let subject = SendPolicyOptions(sendControlsPolicies: [
            .fixture(
                data: [PolicyOptionType.deletionHours.rawValue: .int(720)],
                id: "thirty-days",
                type: .sendControls,
            ),
            .fixture(
                data: [PolicyOptionType.deletionHours.rawValue: .int(168)],
                id: "seven-days",
                type: .sendControls,
            ),
        ])
        #expect(subject.enforcedDeletionDateHours == 168)
    }

    /// `init(sendControlsPolicies:)` maps a single-element `allowedSendTypes` array to the enforced
    /// Send type.
    @Test
    func init_sendControlsPolicies_enforcedSendType() {
        #expect(SendPolicyOptions(sendControlsPolicies: [policy(allowedSendTypes: [0])]).enforcedSendType == .text)
        #expect(SendPolicyOptions(sendControlsPolicies: [policy(allowedSendTypes: [1])]).enforcedSendType == .file)
    }

    /// `init(sendControlsPolicies:)` enforces no Send type when both types are allowed.
    @Test
    func init_sendControlsPolicies_enforcedSendType_bothAllowed() {
        let subject = SendPolicyOptions(sendControlsPolicies: [policy(allowedSendTypes: [0, 1])])
        #expect(subject.enforcedSendType == nil)
        #expect(!subject.isSendDisabled)
    }

    /// `init(sendControlsPolicies:)` enforces no Send type when no policy specifies `allowedSendTypes`.
    @Test
    func init_sendControlsPolicies_enforcedSendType_missing() {
        let subject = SendPolicyOptions(sendControlsPolicies: [.fixture(type: .sendControls)])
        #expect(subject.enforcedSendType == nil)
        #expect(!subject.isSendDisabled)
    }

    /// `init(sendControlsPolicies:)` disables Sends when the `allowedSendTypes` array is empty, since
    /// no type is allowed.
    @Test
    func init_sendControlsPolicies_allowedSendTypes_emptyArray() {
        let subject = SendPolicyOptions(sendControlsPolicies: [policy(allowedSendTypes: [])])
        #expect(subject.enforcedSendType == nil)
        #expect(subject.isSendDisabled)
    }

    /// `init(sendControlsPolicies:)` ignores policies without `allowedSendTypes`, regardless of
    /// revision date.
    @Test
    func init_sendControlsPolicies_allowedSendTypes_unrestrictedPolicyIgnored() {
        let subject = SendPolicyOptions(sendControlsPolicies: [
            policy(allowedSendTypes: [1], id: "file-only", revisionDate: Date(year: 2026, month: 2, day: 1)),
            .fixture(id: "unrestricted", revisionDate: Date(year: 2026, month: 1, day: 1), type: .sendControls),
        ])
        #expect(subject.enforcedSendType == .file)
        #expect(!subject.isSendDisabled)
    }

    /// `init(sendControlsPolicies:)` enforces the intersection of the allowed types across applying
    /// policies, regardless of revision date.
    @Test
    func init_sendControlsPolicies_allowedSendTypes_intersection() {
        let subject = SendPolicyOptions(sendControlsPolicies: [
            policy(allowedSendTypes: [0, 1], id: "both", revisionDate: Date(year: 2026, month: 1, day: 1)),
            policy(allowedSendTypes: [0], id: "text-only", revisionDate: Date(year: 2026, month: 2, day: 1)),
        ])
        #expect(subject.enforcedSendType == .text)
        #expect(!subject.isSendDisabled)
    }

    /// `init(sendControlsPolicies:)` resolves to the same result regardless of policy order.
    @Test
    func init_sendControlsPolicies_allowedSendTypes_orderIndependent() {
        let both = policy(allowedSendTypes: [0, 1], id: "both")
        let fileOnly = policy(allowedSendTypes: [1], id: "file-only")
        let subject = SendPolicyOptions(sendControlsPolicies: [both, fileOnly])
        #expect(subject == SendPolicyOptions(sendControlsPolicies: [fileOnly, both]))
        #expect(subject.enforcedSendType == .file)
    }

    /// `init(sendControlsPolicies:)` disables Sends when the allowed types of the applying policies
    /// don't overlap.
    @Test
    func init_sendControlsPolicies_allowedSendTypes_noOverlap_disablesSend() {
        let subject = SendPolicyOptions(sendControlsPolicies: [
            policy(allowedSendTypes: [0], id: "text-only"),
            policy(allowedSendTypes: [1], id: "file-only"),
        ])
        #expect(subject.enforcedSendType == nil)
        #expect(subject.isSendDisabled)
    }

    /// `init(sendControlsPolicies:)` disables Sends when a policy only allows types this app doesn't
    /// support, since that policy allows no supported type.
    @Test
    func init_sendControlsPolicies_allowedSendTypes_unknownTypeOnly_disablesSend() {
        let subject = SendPolicyOptions(sendControlsPolicies: [
            policy(allowedSendTypes: [2], id: "unknown"),
            policy(allowedSendTypes: [0, 1], id: "both"),
        ])
        #expect(subject.enforcedSendType == nil)
        #expect(subject.isSendDisabled)
    }

    /// `init(sendControlsPolicies:)` ignores unknown types mixed with supported ones.
    @Test
    func init_sendControlsPolicies_allowedSendTypes_unknownTypeMixed() {
        let subject = SendPolicyOptions(sendControlsPolicies: [policy(allowedSendTypes: [1, 2])])
        #expect(subject.enforcedSendType == .file)
        #expect(!subject.isSendDisabled)
    }

    // MARK: isSendTypeRestricted(for:) Tests

    /// `isSendTypeRestricted(for:)` returns `false` when no Send type is enforced.
    @Test
    func isSendTypeRestricted_unrestricted() {
        let subject = SendPolicyOptions()
        #expect(!subject.isSendTypeRestricted(for: .fixture(type: .text)))
    }

    /// `isSendTypeRestricted(for:)` returns `true` when the Send's type doesn't match the enforced
    /// Send type.
    @Test
    func isSendTypeRestricted_mismatch() {
        let subject = SendPolicyOptions(enforcedSendType: .file)
        #expect(subject.isSendTypeRestricted(for: .fixture(type: .text)))
    }

    /// `isSendTypeRestricted(for:)` returns `false` when the Send's type matches the enforced Send
    /// type.
    @Test
    func isSendTypeRestricted_matches() {
        let subject = SendPolicyOptions(enforcedSendType: .file)
        #expect(!subject.isSendTypeRestricted(for: .fixture(type: .file)))
    }

    // MARK: Private

    /// Returns a `sendControls` policy fixture with the given `allowedSendTypes` raw values.
    private func policy(
        allowedSendTypes: [Int],
        id: String = "policy-1",
        revisionDate: Date? = nil,
    ) -> BitwardenShared.Policy {
        .fixture(
            data: [PolicyOptionType.allowedSendTypes.rawValue: .array(allowedSendTypes.map { .int($0) })],
            id: id,
            revisionDate: revisionDate,
            type: .sendControls,
        )
    }
}
