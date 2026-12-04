//
// Copyright © 2026 Anonyome Labs, Inc. All rights reserved.
//
// SPDX-License-Identifier: Apache-2.0
//

import Foundation
import SudoApiClient
import SudoTelephonyCommon

/// `ConfigurationRepository` backed by the telephony service's `getTelephonyConfig` query.
final class DefaultConfigurationRepository: ConfigurationRepository, SudoApiGraphQLExecutor {

    // MARK: - Properties

    let sudoApiClient: SudoApiClient

    // MARK: - Lifecycle

    /// Create the repository.
    ///
    /// - Parameter sudoApiClient: The client used to reach the AppSync endpoint.
    init(sudoApiClient: SudoApiClient) {
        self.sudoApiClient = sudoApiClient
    }

    // MARK: - ConfigurationRepository

    func getConfigurationData() async throws -> TelephonyConfigurationData {
        let data = try await fetch(GraphQL.GetTelephonyConfigQuery())
        let configuration = ConfigurationTransformer.transform(data.getTelephonyConfig)
        let batchLimits = [
            ("blockPhoneNumbersLimit", configuration.blockPhoneNumbersLimit),
            ("unblockPhoneNumbersLimit", configuration.unblockPhoneNumbersLimit),
            ("deletePhoneMessagesLimit", configuration.deletePhoneMessagesLimit),
            ("updatePhoneMessagesLimit", configuration.updatePhoneMessagesLimit)
        ]
        if let (name, value) = batchLimits.first(where: { $0.1 < 1 }) {
            throw SudoTelephonyError.internalError("The service returned \(name) \(value), which is not a positive integer")
        }
        return configuration
    }
}
