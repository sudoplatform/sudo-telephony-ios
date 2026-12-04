//
// Copyright © 2026 Anonyome Labs, Inc. All rights reserved.
//
// SPDX-License-Identifier: Apache-2.0
//

import Foundation
import SudoTelephonyCommon

/// Business operation: block numbers. The numbers are sealed with the user's symmetric
/// key, then sent in requests of at most `blockPhoneNumbersLimit`, one after another.
final class BlockPhoneNumbersUseCase {

    private let repository: BlockedPhoneNumberRepository
    private let sealer: BlockedPhoneNumberSealer
    private let configurationRepository: ConfigurationRepository

    init(
        repository: BlockedPhoneNumberRepository,
        sealer: BlockedPhoneNumberSealer,
        configurationRepository: ConfigurationRepository
    ) {
        self.repository = repository
        self.sealer = sealer
        self.configurationRepository = configurationRepository
    }

    /// Execute the block. An error from a request is thrown, and the requests sent
    /// before it stay applied.
    func execute(_ input: BlockPhoneNumbersInput) async throws -> BlockedPhoneNumberBatchResult {
        if input.phoneNumbers.isEmpty {
            return BlockedPhoneNumberBatchResult(succeededIds: [], failedIds: [])
        }
        let limit = try await configurationRepository.getConfigurationData().blockPhoneNumbersLimit
        let sealedValues = try sealer.seal(input.phoneNumbers)
        let entries = zip(input.phoneNumbers, sealedValues).map { BlockPhoneNumberEntry(phoneNumber: $0, sealedValue: $1) }
        var succeededIds: [String] = []
        var failedIds: [String] = []
        for chunk in entries.chunked(into: limit) {
            let batch = try await repository.blockPhoneNumbers(chunk, phoneNumberId: input.phoneNumberId)
            succeededIds.append(contentsOf: batch.succeededIds)
            failedIds.append(contentsOf: batch.failedIds)
        }
        return BlockedPhoneNumberBatchResult(succeededIds: succeededIds, failedIds: failedIds)
    }
}

/// Business operation: remove blocks. The IDs are sent in requests of at most
/// `unblockPhoneNumbersLimit`, one after another.
final class UnblockPhoneNumbersUseCase {

    private let repository: BlockedPhoneNumberRepository
    private let configurationRepository: ConfigurationRepository

    init(repository: BlockedPhoneNumberRepository, configurationRepository: ConfigurationRepository) {
        self.repository = repository
        self.configurationRepository = configurationRepository
    }

    /// Execute the unblock. An error from a request is thrown, and the requests sent
    /// before it stay applied.
    func execute(_ input: UnblockPhoneNumbersInput) async throws -> BlockedPhoneNumberBatchResult {
        if input.ids.isEmpty {
            return BlockedPhoneNumberBatchResult(succeededIds: [], failedIds: [])
        }
        let limit = try await configurationRepository.getConfigurationData().unblockPhoneNumbersLimit
        var succeededIds: [String] = []
        var failedIds: [String] = []
        for chunk in input.ids.chunked(into: limit) {
            let batch = try await repository.unblockPhoneNumbers(ids: chunk)
            succeededIds.append(contentsOf: batch.succeededIds)
            failedIds.append(contentsOf: batch.failedIds)
        }
        return BlockedPhoneNumberBatchResult(succeededIds: succeededIds, failedIds: failedIds)
    }
}

/// Business operation: list the caller's blocks and unseal their numbers.
final class ListBlockedPhoneNumbersUseCase {

    private let repository: BlockedPhoneNumberRepository
    private let sealer: BlockedPhoneNumberSealer

    init(repository: BlockedPhoneNumberRepository, sealer: BlockedPhoneNumberSealer) {
        self.repository = repository
        self.sealer = sealer
    }

    /// Execute the list. A block that can't be unsealed is returned in a `partial`
    /// result rather than failing the page.
    func execute(_ input: ListBlockedPhoneNumbersInput) async throws -> ListAPIResult<BlockedPhoneNumber, PartialBlockedPhoneNumber> {
        let page = try await repository.listBlockedPhoneNumbers(input)
        let result = sealer.unseal(page.items)
        if result.failed.isEmpty {
            return .success(.init(items: result.unsealed, nextToken: page.nextToken))
        }
        return .partial(.init(items: result.unsealed, failed: result.failed, nextToken: page.nextToken))
    }
}

private extension Array {

    /// The elements in consecutive slices of at most `size`, in order.
    func chunked(into size: Int) -> [[Element]] {
        stride(from: 0, to: count, by: size).map { Array(self[$0 ..< Swift.min($0 + size, count)]) }
    }
}
