//
// Copyright © 2026 Anonyome Labs, Inc. All rights reserved.
//
// SPDX-License-Identifier: Apache-2.0
//

import Foundation
import SudoTelephonyCommon

/// Maps between the generated blocked phone number GraphQL types, the core's sealed
/// blocks and the public `BlockedPhoneNumber` types.
enum BlockedPhoneNumberTransformer {

    /// Transform a blocked phone number fragment into a sealed block.
    static func transform(_ fragment: GraphQL.BlockedPhoneNumberFields) -> SealedBlockedPhoneNumber {
        SealedBlockedPhoneNumber(
            id: fragment.id,
            owner: fragment.owner,
            owners: fragment.owners.map { Owner(id: $0.id, issuer: $0.issuer) },
            phoneNumberId: fragment.phoneNumberId,
            sealedValue: SealedAttribute(
                algorithm: fragment.sealedValue.algorithm,
                keyId: fragment.sealedValue.keyId,
                plainTextType: fragment.sealedValue.plainTextType,
                base64EncodedSealedData: fragment.sealedValue.base64EncodedSealedData
            ),
            version: fragment.version,
            createdAt: Date(epochMs: fragment.createdAtEpochMs),
            updatedAt: Date(epochMs: fragment.updatedAtEpochMs)
        )
    }

    /// Build the public block from a sealed block and its unsealed number.
    static func blockedPhoneNumber(_ sealed: SealedBlockedPhoneNumber, phoneNumber: String) -> BlockedPhoneNumber {
        BlockedPhoneNumber(
            id: sealed.id,
            owner: sealed.owner,
            owners: sealed.owners,
            phoneNumberId: sealed.phoneNumberId,
            phoneNumber: phoneNumber,
            version: sealed.version,
            createdAt: sealed.createdAt,
            updatedAt: sealed.updatedAt
        )
    }

    /// Drop the sealed value of a block whose number couldn't be unsealed.
    static func partial(_ sealed: SealedBlockedPhoneNumber) -> PartialBlockedPhoneNumber {
        PartialBlockedPhoneNumber(
            id: sealed.id,
            owner: sealed.owner,
            owners: sealed.owners,
            phoneNumberId: sealed.phoneNumberId,
            version: sealed.version,
            createdAt: sealed.createdAt,
            updatedAt: sealed.updatedAt
        )
    }

    /// Transform a number to block into the GraphQL input.
    static func input(_ entry: BlockPhoneNumberEntry) -> GraphQL.BlockPhoneNumberInput {
        GraphQL.BlockPhoneNumberInput(
            phoneNumber: entry.phoneNumber,
            sealedValue: GraphQL.SealedAttributeInput(
                algorithm: entry.sealedValue.algorithm,
                base64EncodedSealedData: entry.sealedValue.base64EncodedSealedData,
                keyId: entry.sealedValue.keyId,
                plainTextType: entry.sealedValue.plainTextType
            )
        )
    }

    /// Transform a batch result selection set into the public type.
    static func transform(_ result: GraphQL.BlockedPhoneNumberBatchResultFields) -> BlockedPhoneNumberBatchResult {
        BlockedPhoneNumberBatchResult(
            succeededIds: result.succeededIds,
            failedIds: result.failedIds
        )
    }
}
