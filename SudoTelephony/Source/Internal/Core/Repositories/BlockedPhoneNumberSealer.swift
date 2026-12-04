//
// Copyright © 2026 Anonyome Labs, Inc. All rights reserved.
//
// SPDX-License-Identifier: Apache-2.0
//

import Foundation
import SudoTelephonyCommon

/// The outcome of unsealing a page of blocks.
struct UnsealedBlockedPhoneNumbers {

    /// The blocks whose number was unsealed, in input order.
    let unsealed: [BlockedPhoneNumber]

    /// The blocks whose number couldn't be unsealed, in input order, each with the reason.
    let failed: [PartialResult<PartialBlockedPhoneNumber>]
}

/// Port for sealing and unsealing blocked numbers with the user's symmetric key.
///
/// Declared in the core; implemented in the data layer by
/// `DefaultBlockedPhoneNumberSealer`.
protocol BlockedPhoneNumberSealer {

    /// Seal numbers with the user's symmetric key, creating the key if this device has
    /// none.
    ///
    /// - Parameter phoneNumbers: The numbers to seal.
    /// - Returns: One sealed value per number, in input order, all sealed with the same key.
    /// - Throws: `SudoTelephonyError` if the key can't be read or created, or sealing fails.
    func seal(_ phoneNumbers: [String]) throws -> [SealedAttribute]

    /// Unseal the numbers of a page of blocks. A block that can't be unsealed is
    /// returned in `failed` rather than failing the page.
    ///
    /// - Parameter sealed: The blocks to unseal.
    /// - Returns: The unsealed blocks and the blocks that failed, each in input order.
    func unseal(_ sealed: [SealedBlockedPhoneNumber]) -> UnsealedBlockedPhoneNumbers
}
