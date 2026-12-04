//
// Copyright © 2026 Anonyome Labs, Inc. All rights reserved.
//
// SPDX-License-Identifier: Apache-2.0
//

import CommonCrypto
import CryptoKit
import Foundation

/// Seals and unseals values with raw symmetric key bytes, in the JS SDK's format.
///
/// A sealed value is the IV followed by the ciphertext. For AES-GCM the ciphertext ends with its 16-byte tag. This
/// type does no key store access and no Base64 encoding.
enum SymmetricSealing {

    // MARK: - Constants

    /// The smallest ciphertext, after the IV, either algorithm produces: the AES-GCM tag, or one padded AES-CBC block.
    static let minimumCiphertextSize = 16

    /// The size of the AES-GCM authentication tag at the end of the ciphertext.
    private static let gcmTagSize = 16

    // MARK: - Methods

    /// The size of the random IV at the start of a value sealed with `algorithm`.
    ///
    /// - Parameter algorithm: The sealing algorithm.
    /// - Returns: 12 for AES-GCM, 16 for AES-CBC.
    static func ivSize(for algorithm: SymmetricSealingAlgorithm) -> Int {
        switch algorithm {
        case .aesGcmNoPadding:
            12
        case .aesCbcPkcs7Padding:
            kCCBlockSizeAES128
        }
    }

    /// Seal `plaintext` with `key` and `iv`.
    ///
    /// - Parameters:
    ///   - plaintext: The bytes to seal.
    ///   - key: The raw AES key.
    ///   - iv: The IV, `ivSize(for: algorithm)` bytes long.
    ///   - algorithm: The sealing algorithm.
    /// - Returns: The IV followed by the ciphertext.
    /// - Throws: `SudoTelephonyError.internalError` if sealing fails.
    static func seal(_ plaintext: Data, key: Data, iv: Data, algorithm: SymmetricSealingAlgorithm) throws -> Data {
        guard iv.count == ivSize(for: algorithm) else {
            throw SudoTelephonyError.internalError(
                "\(algorithm.rawValue) needs a \(ivSize(for: algorithm))-byte IV, not \(iv.count) bytes"
            )
        }
        do {
            switch algorithm {
            case .aesGcmNoPadding:
                let box = try AES.GCM.seal(plaintext, using: SymmetricKey(data: key), nonce: AES.GCM.Nonce(data: iv))
                return iv + box.ciphertext + box.tag
            case .aesCbcPkcs7Padding:
                return try iv + cbc(CCOperation(kCCEncrypt), plaintext, key: key, iv: iv)
            }
        } catch {
            throw SudoTelephonyError.internalError("Sealing with \(algorithm.rawValue) failed: \(error)")
        }
    }

    /// Unseal a value sealed by `seal(_:key:iv:algorithm:)`.
    ///
    /// - Parameters:
    ///   - sealed: The IV followed by the ciphertext.
    ///   - key: The raw AES key.
    ///   - algorithm: The algorithm the value was sealed with.
    /// - Returns: The unsealed bytes.
    /// - Throws: `SudoTelephonyError.unsealingFailed` if the value is too short or can't be unsealed with `key`.
    static func unseal(_ sealed: Data, key: Data, algorithm: SymmetricSealingAlgorithm) throws -> Data {
        let ivSize = ivSize(for: algorithm)
        guard sealed.count >= ivSize + minimumCiphertextSize else {
            throw SudoTelephonyError.unsealingFailed(
                "Sealed value is \(sealed.count) bytes, which cannot hold an IV and a ciphertext"
            )
        }
        let iv = Data(sealed.prefix(ivSize))
        let ciphertext = Data(sealed.dropFirst(ivSize))
        do {
            switch algorithm {
            case .aesGcmNoPadding:
                let box = try AES.GCM.SealedBox(
                    nonce: AES.GCM.Nonce(data: iv),
                    ciphertext: ciphertext.dropLast(gcmTagSize),
                    tag: ciphertext.suffix(gcmTagSize)
                )
                return try AES.GCM.open(box, using: SymmetricKey(data: key))
            case .aesCbcPkcs7Padding:
                return try cbc(CCOperation(kCCDecrypt), ciphertext, key: key, iv: iv)
            }
        } catch {
            throw SudoTelephonyError.unsealingFailed(String(describing: error))
        }
    }

    // MARK: - Private

    /// AES-CBC with PKCS#7 padding, encrypting or decrypting `input`.
    private static func cbc(_ operation: CCOperation, _ input: Data, key: Data, iv: Data) throws -> Data {
        var output = Data(count: input.count + kCCBlockSizeAES128)
        var outputLength = 0
        let status = output.withUnsafeMutableBytes { outputBytes in
            input.withUnsafeBytes { inputBytes in
                key.withUnsafeBytes { keyBytes in
                    iv.withUnsafeBytes { ivBytes in
                        CCCrypt(
                            operation,
                            CCAlgorithm(kCCAlgorithmAES),
                            CCOptions(kCCOptionPKCS7Padding),
                            keyBytes.baseAddress,
                            key.count,
                            ivBytes.baseAddress,
                            inputBytes.baseAddress,
                            input.count,
                            outputBytes.baseAddress,
                            outputBytes.count,
                            &outputLength
                        )
                    }
                }
            }
        }
        guard status == kCCSuccess else {
            throw CommonCryptoError(status: status)
        }
        return output.prefix(outputLength)
    }

    /// A CommonCrypto call that returned a status other than `kCCSuccess`.
    private struct CommonCryptoError: Error, CustomStringConvertible {
        let status: CCCryptorStatus

        var description: String {
            "CommonCrypto failed with status \(status)"
        }
    }
}
