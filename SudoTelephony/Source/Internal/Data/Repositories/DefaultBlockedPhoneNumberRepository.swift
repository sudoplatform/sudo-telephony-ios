//
// Copyright © 2026 Anonyome Labs, Inc. All rights reserved.
//
// SPDX-License-Identifier: Apache-2.0
//

import Foundation
import SudoApiClient
import SudoTelephonyCommon

/// GraphQL-backed implementation of `BlockedPhoneNumberRepository`.
///
/// Sends one request per call and returns blocks still sealed; sealing and unsealing are
/// done by `BlockedPhoneNumberSealer`.
final class DefaultBlockedPhoneNumberRepository: BlockedPhoneNumberRepository, SudoApiGraphQLExecutor {

    // MARK: - Properties

    let sudoApiClient: SudoApiClient

    // MARK: - Lifecycle

    init(sudoApiClient: SudoApiClient) {
        self.sudoApiClient = sudoApiClient
    }

    // MARK: - BlockedPhoneNumberRepository

    func blockPhoneNumbers(_ entries: [BlockPhoneNumberEntry], phoneNumberId: String?) async throws -> BlockedPhoneNumberBatchResult {
        let mutation = GraphQL.BlockPhoneNumbersMutation(
            input: GraphQL.BlockPhoneNumbersInput(
                phoneNumberId: phoneNumberId,
                phoneNumbers: entries.map(BlockedPhoneNumberTransformer.input)
            )
        )
        let data = try await perform(mutation)
        return BlockedPhoneNumberTransformer.transform(data.blockPhoneNumbers.fragments.blockedPhoneNumberBatchResultFields)
    }

    func unblockPhoneNumbers(ids: [String]) async throws -> BlockedPhoneNumberBatchResult {
        let mutation = GraphQL.UnblockPhoneNumbersMutation(
            input: GraphQL.UnblockPhoneNumbersInput(ids: ids)
        )
        let data = try await perform(mutation)
        return BlockedPhoneNumberTransformer.transform(data.unblockPhoneNumbers.fragments.blockedPhoneNumberBatchResultFields)
    }

    func listBlockedPhoneNumbers(_ input: ListBlockedPhoneNumbersInput) async throws -> ListOutput<SealedBlockedPhoneNumber> {
        let query = GraphQL.ListBlockedPhoneNumbersQuery(
            input: GraphQL.ListBlockedPhoneNumbersInput(
                limit: input.limit,
                nextToken: input.nextToken,
                phoneNumberId: input.phoneNumberId
            )
        )
        let page = try await fetch(query).listBlockedPhoneNumbers
        return ListOutput(
            items: page.items.map { BlockedPhoneNumberTransformer.transform($0.fragments.blockedPhoneNumberFields) },
            nextToken: page.nextToken
        )
    }
}
