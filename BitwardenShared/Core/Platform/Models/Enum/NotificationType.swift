// MARK: - NotificationType

/// An enum representing the types of push notification data the app might receive.
///
/// This mirrors the server's `PushType` enum. Some types aren't handled by the app, but they're
/// included so that receiving one isn't reported as an unrecognized type.
///
enum NotificationType: Int {
    case syncCipherUpdate = 0
    case syncCipherCreate = 1
    case syncLoginDelete = 2
    case syncFolderDelete = 3
    case syncCiphers = 4

    case syncVault = 5
    case syncOrgKeys = 6
    case syncFolderCreate = 7
    case syncFolderUpdate = 8
    case syncCipherDelete = 9
    case syncSettings = 10

    case logOut = 11

    case syncSendCreate = 12
    case syncSendUpdate = 13
    case syncSendDelete = 14

    case authRequest = 15
    case authRequestResponse = 16

    case syncOrganizations = 17
    case syncOrganizationStatusChanged = 18
    case syncOrganizationCollectionSettingChanged = 19

    case notification = 20
    case notificationStatus = 21

    case refreshSecurityTasks = 22

    case organizationBankAccountVerified = 23
    case providerBankAccountVerified = 24

    case policyChanged = 25

    case autoConfirm = 26

    case premiumStatusChanged = 27

    case refreshApproverInbox = 28
    case refreshAccessRequest = 29
}
