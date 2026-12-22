//
// Copyright © 2026 Anonyome Labs, Inc. All rights reserved.
//
// SPDX-License-Identifier: Apache-2.0
//

import Foundation

/// A number the user has blocked, with the blocked number unsealed.
///
/// A block covers all inbound communication from the number to the phone numbers the
/// block covers. Sending is not affected.
public struct BlockedPhoneNumber: Equatable, Sendable {

    /// ID of the block. The same number blocked in the same scope always has the same ID.
    public let id: String

    /// The user who blocked the number: their subject.
    public let owner: String

    /// Owners of the phone number, for a block of one phone number. Empty for a block of
    /// every phone number of the user.
    public let owners: [Owner]

    /// ID of the phone number the block applies to, or `nil` when the block covers every
    /// phone number of the user, including numbers provisioned later.
    public let phoneNumberId: String?

    /// The blocked number, as it was given to `blockPhoneNumbers(withInput:)`. Unsealed
    /// on the device.
    public let phoneNumber: String

    /// Version of the record, increased on each change.
    public let version: Int

    /// When the block was created.
    public let createdAt: Date

    /// When the block was last updated.
    public let updatedAt: Date

    /// ID of the Sudo that owns the phone number the block applies to, or `nil` for a
    /// block of every phone number of the user, or when the phone number belongs only to
    /// the user.
    public var sudoId: String? {
        owners.sudoId
    }

    /// Create a blocked phone number.
    public init(
        id: String,
        owner: String,
        owners: [Owner],
        phoneNumberId: String?,
        phoneNumber: String,
        version: Int,
        createdAt: Date,
        updatedAt: Date
    ) {
        self.id = id
        self.owner = owner
        self.owners = owners
        self.phoneNumberId = phoneNumberId
        self.phoneNumber = phoneNumber
        self.version = version
        self.createdAt = createdAt
        self.updatedAt = updatedAt
    }
}

extension BlockedPhoneNumber: CustomStringConvertible, CustomDebugStringConvertible {
    /// Describes the block with `phoneNumber` redacted, so it can be logged.
    public var description: String {
        Redaction.describe(self, redacting: "phoneNumber")
    }

    /// The same as `description`, so debug output redacts the same values.
    public var debugDescription: String {
        description
    }
}

/// A block whose blocked number couldn't be unsealed, for example because this device
/// doesn't hold the user's symmetric key that sealed it.
///
/// It has every field of `BlockedPhoneNumber` except `phoneNumber`, so the block can
/// still be shown and removed by its `id`.
public struct PartialBlockedPhoneNumber: Equatable, Sendable {

    /// ID of the block. The same number blocked in the same scope always has the same ID.
    public let id: String

    /// The user who blocked the number: their subject.
    public let owner: String

    /// Owners of the phone number, for a block of one phone number. Empty for a block of
    /// every phone number of the user.
    public let owners: [Owner]

    /// ID of the phone number the block applies to, or `nil` when the block covers every
    /// phone number of the user, including numbers provisioned later.
    public let phoneNumberId: String?

    /// Version of the record, increased on each change.
    public let version: Int

    /// When the block was created.
    public let createdAt: Date

    /// When the block was last updated.
    public let updatedAt: Date

    /// ID of the Sudo that owns the phone number the block applies to, or `nil` for a
    /// block of every phone number of the user, or when the phone number belongs only to
    /// the user.
    public var sudoId: String? {
        owners.sudoId
    }

    /// Create a partial blocked phone number.
    public init(
        id: String,
        owner: String,
        owners: [Owner],
        phoneNumberId: String?,
        version: Int,
        createdAt: Date,
        updatedAt: Date
    ) {
        self.id = id
        self.owner = owner
        self.owners = owners
        self.phoneNumberId = phoneNumberId
        self.version = version
        self.createdAt = createdAt
        self.updatedAt = updatedAt
    }
}

/// The outcome of blocking or unblocking a batch of phone numbers.
///
/// A batch can partly succeed, so a block the service couldn't act on is reported in
/// `failedIds` rather than failing the whole call.
public struct BlockedPhoneNumberBatchResult: Equatable, Sendable {

    /// IDs of the blocks the operation applied to. When blocking, one ID per distinct
    /// number in each request. Numbers that repeat, or that normalize to the same number,
    /// share one ID, and a number repeated in a later request can appear again.
    public let succeededIds: [String]

    /// IDs of the blocks the operation didn't apply to. When unblocking, a block of
    /// another user.
    public let failedIds: [String]

    /// Create a batch result.
    public init(succeededIds: [String], failedIds: [String]) {
        self.succeededIds = succeededIds
        self.failedIds = failedIds
    }
}

/// Input for blocking numbers from reaching the caller's phone numbers.
public struct BlockPhoneNumbersInput: Equatable, Sendable {

    /// The numbers to block, each in E.164 format or a short code. The service ignores
    /// spaces, dashes, dots and parentheses.
    public let phoneNumbers: [String]

    /// ID of one of the caller's phone numbers in `provisioning`, `active` or
    /// `suspended` state to block the numbers for. `nil` blocks them for every phone
    /// number of the caller, including numbers provisioned later.
    public let phoneNumberId: String?

    /// Create a block input.
    public init(phoneNumbers: [String], phoneNumberId: String? = nil) {
        self.phoneNumbers = phoneNumbers
        self.phoneNumberId = phoneNumberId
    }
}

/// Input for removing blocks.
public struct UnblockPhoneNumbersInput: Equatable, Sendable {

    /// IDs of the blocks to remove, as `BlockedPhoneNumber.id` (or
    /// `PartialBlockedPhoneNumber.id`) returned by `listBlockedPhoneNumbers(withInput:)`.
    public let ids: [String]

    /// Create an unblock input.
    public init(ids: [String]) {
        self.ids = ids
    }
}

/// Input for listing the caller's blocked phone numbers.
public struct ListBlockedPhoneNumbersInput: Equatable, Sendable {

    /// ID of the phone number whose blocks to list. `nil` lists every block of the
    /// caller.
    public let phoneNumberId: String?

    /// Maximum number of blocks per page. See
    /// `TelephonyConfigurationData.listDefaultLimit` and `listMaxLimit`.
    public let limit: Int?

    /// An opaque token from a prior page.
    public let nextToken: String?

    /// Create a list input.
    public init(phoneNumberId: String? = nil, limit: Int? = nil, nextToken: String? = nil) {
        self.phoneNumberId = phoneNumberId
        self.limit = limit
        self.nextToken = nextToken
    }
}
