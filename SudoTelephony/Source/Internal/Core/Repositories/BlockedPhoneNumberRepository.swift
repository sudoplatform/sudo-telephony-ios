//
// Copyright © 2026 Anonyome Labs, Inc. All rights reserved.
//
// SPDX-License-Identifier: Apache-2.0
//

import Foundation
import SudoTelephonyCommon

/// A value sealed on the device, with what is needed to unseal it.
struct SealedAttribute: Equatable {

    /// The algorithm that sealed the value, as a `SymmetricSealingAlgorithm` raw value.
    let algorithm: String

    /// ID of the key that sealed the value.
    let keyId: String

    /// The type of the plaintext, for example `"string"`.
    let plainTextType: String

    /// The sealed value, Base64 encoded.
    let base64EncodedSealedData: String
}

/// A block as the service returns it, with the blocked number still sealed.
struct SealedBlockedPhoneNumber: Equatable {

    /// ID of the block.
    let id: String

    /// The user who blocked the number: their subject.
    let owner: String

    /// Owners of the phone number, for a block of one phone number.
    let owners: [Owner]

    /// ID of the phone number the block applies to, or `nil` for every phone number.
    let phoneNumberId: String?

    /// The blocked number, sealed with the user's symmetric key.
    let sealedValue: SealedAttribute

    /// Version of the record.
    let version: Int

    /// When the block was created.
    let createdAt: Date

    /// When the block was last updated.
    let updatedAt: Date
}

/// One number to block, with its sealed copy.
struct BlockPhoneNumberEntry: Equatable {

    /// The number to block, as the caller gave it.
    let phoneNumber: String

    /// The number sealed with the user's symmetric key.
    let sealedValue: SealedAttribute
}

/// Port for blocking, unblocking and listing blocked phone numbers.
///
/// Each method makes exactly one request; the use cases split longer lists. Sealing and
/// unsealing are done by `BlockedPhoneNumberSealer`. Declared in the core; implemented in
/// the data layer by `DefaultBlockedPhoneNumberRepository`.
protocol BlockedPhoneNumberRepository {

    /// Block numbers in one request.
    ///
    /// - Parameters:
    ///   - entries: The numbers to block, each with its sealed copy.
    ///   - phoneNumberId: The phone number to block them for, or `nil` for every phone
    ///     number of the caller.
    /// - Returns: Which blocks succeeded and which failed.
    /// - Throws: `SudoTelephonyError` if the request fails.
    func blockPhoneNumbers(_ entries: [BlockPhoneNumberEntry], phoneNumberId: String?) async throws -> BlockedPhoneNumberBatchResult

    /// Remove blocks in one request.
    ///
    /// - Parameter ids: IDs of the blocks to remove.
    /// - Returns: Which removals succeeded and which failed.
    /// - Throws: `SudoTelephonyError` if the request fails.
    func unblockPhoneNumbers(ids: [String]) async throws -> BlockedPhoneNumberBatchResult

    /// Fetch one page of the caller's blocks, still sealed.
    ///
    /// - Parameter input: The phone number to list for and paging.
    /// - Returns: A page of sealed blocks with an optional continuation token.
    /// - Throws: `SudoTelephonyError` if the request fails.
    func listBlockedPhoneNumbers(_ input: ListBlockedPhoneNumbersInput) async throws -> ListOutput<SealedBlockedPhoneNumber>
}
