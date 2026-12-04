//
// Copyright © 2026 Anonyome Labs, Inc. All rights reserved.
//
// SPDX-License-Identifier: Apache-2.0
//

import Foundation
import SudoLogging
import SudoTelephonyCommon

/// Seals and unseals blocked numbers with the user's symmetric key, through the device
/// key manager. Sealing creates the key first if this device doesn't have one.
///
/// Each sealed value names the key that sealed it, so unsealing looks the key up by that
/// ID rather than through a phone number. New values are sealed with the configured
/// algorithm; each value is unsealed with the algorithm recorded on it, so values sealed
/// with another supported algorithm, on another device or before the setting changed,
/// still unseal.
final class DefaultBlockedPhoneNumberSealer: BlockedPhoneNumberSealer {

    // MARK: - Properties

    private let deviceKeyManager: DeviceKeyManager
    private let sealingAlgorithm: SymmetricSealingAlgorithm
    private let logger: Logger

    /// The plaintext type recorded on every sealed number.
    private static let plainTextType = "string"

    // MARK: - Lifecycle

    init(
        deviceKeyManager: DeviceKeyManager,
        sealingAlgorithm: SymmetricSealingAlgorithm = .aesGcmNoPadding,
        logger: Logger = .telephonySDKLogger
    ) {
        self.deviceKeyManager = deviceKeyManager
        self.sealingAlgorithm = sealingAlgorithm
        self.logger = logger
    }

    // MARK: - BlockedPhoneNumberSealer

    func seal(_ phoneNumbers: [String]) throws -> [SealedAttribute] {
        if phoneNumbers.isEmpty {
            return []
        }
        // Resolved once so that every number of the call is sealed with the same key.
        let keyId = try deviceKeyManager.getOrCreateSymmetricKey().keyId
        return try phoneNumbers.map { phoneNumber in
            try SealedAttribute(
                algorithm: sealingAlgorithm.rawValue,
                keyId: keyId,
                plainTextType: Self.plainTextType,
                base64EncodedSealedData: deviceKeyManager.sealString(
                    phoneNumber,
                    withSymmetricKeyId: keyId,
                    algorithm: sealingAlgorithm
                )
            )
        }
    }

    func unseal(_ sealed: [SealedBlockedPhoneNumber]) -> UnsealedBlockedPhoneNumbers {
        var unsealed: [BlockedPhoneNumber] = []
        var failed: [PartialResult<PartialBlockedPhoneNumber>] = []
        for item in sealed {
            do {
                try unsealed.append(unsealOne(item))
            } catch {
                let cause = Self.describe(error)
                logger.error("Couldn't unseal blocked phone number \(item.id): \(cause)")
                failed.append(PartialResult(
                    partial: BlockedPhoneNumberTransformer.partial(item),
                    error: SudoTelephonyError.unsealingFailed("Could not unseal blocked phone number \(item.id): \(cause)")
                ))
            }
        }
        return UnsealedBlockedPhoneNumbers(unsealed: unsealed, failed: failed)
    }

    // MARK: - Helpers

    private func unsealOne(_ sealed: SealedBlockedPhoneNumber) throws -> BlockedPhoneNumber {
        let value = sealed.sealedValue
        guard let algorithm = SymmetricSealingAlgorithm(rawValue: value.algorithm) else {
            throw SudoTelephonyError.unsealingFailed("Unsupported sealing algorithm \(value.algorithm)")
        }
        guard try deviceKeyManager.symmetricKeyExists(keyId: value.keyId) else {
            throw SudoTelephonyError.unsealingFailed("The key that sealed this blocked phone number is not held on this device")
        }
        let phoneNumber = try deviceKeyManager.unsealString(
            value.base64EncodedSealedData,
            withSymmetricKeyId: value.keyId,
            algorithm: algorithm
        )
        return BlockedPhoneNumberTransformer.blockedPhoneNumber(sealed, phoneNumber: phoneNumber)
    }

    /// The message an error carries, for the failed item's reason.
    private static func describe(_ error: Error) -> String {
        switch error as? SudoTelephonyError {
        case .unsealingFailed(let cause?), .internalError(let cause?):
            return cause
        default:
            return String(describing: error)
        }
    }
}
