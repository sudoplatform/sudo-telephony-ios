//
// Copyright © 2026 Anonyome Labs, Inc. All rights reserved.
//
// SPDX-License-Identifier: Apache-2.0
//

import Foundation

/// A public key the SDK generated on the device and will register with the service
/// so inbound messages are sealed to it.
public struct RegisteredPublicKey: Equatable, Sendable {

    /// The client-generated key identifier. The service echoes it back on sealed
    /// messages as `keyId`, and it names the key pair in the key store for unsealing.
    public let keyId: String

    /// The sealing algorithm the service should use, for example
    /// `RSAEncryptionOAEPAESGCM`.
    public let algorithm: String

    /// The encoding of `publicKey`. `RSA_PUBLIC_KEY` (PKCS#1) or `SPKI`.
    public let keyFormat: PublicKeyFormat

    /// The base64-encoded public key bytes.
    public let publicKey: String

    /// Create a registered public key descriptor.
    public init(keyId: String, algorithm: String, keyFormat: PublicKeyFormat, publicKey: String) {
        self.keyId = keyId
        self.algorithm = algorithm
        self.keyFormat = keyFormat
        self.publicKey = publicKey
    }
}

/// The encoding of a registered public key. Mirrors the service's `KeyFormat` enum.
public enum PublicKeyFormat: String, Equatable, Sendable {

    /// PKCS#1 RSA public key.
    case rsaPublicKey = "RSA_PUBLIC_KEY"

    /// X.509 SubjectPublicKeyInfo.
    case spki = "SPKI"
}

/// On-device key management and unsealing for the telephony SDK.
///
/// This is the seam over `SudoKeyManager`. Core/data code depends on this protocol,
/// not on `SudoKeyManager` directly, so repositories and use cases stay unit-testable
/// with a mock and the concrete crypto is wired at the composition root.
public protocol DeviceKeyManager: Sendable {

    /// Generate a new RSA key pair for sealing a phone number's messages and return
    /// the public half to register with the service.
    ///
    /// The private half is stored under `keyId` and used later to unseal.
    ///
    /// - Returns: The registered public key descriptor to send when provisioning.
    /// - Throws: `SudoTelephonyError` if key generation fails.
    func generateKeyPair() throws -> RegisteredPublicKey

    /// Return the singleton key pair shared by every phone number provisioned while
    /// the client enforces one, or `nil` if this device doesn't have it.
    ///
    /// Never creates the key pair; see `createSingletonKeyPairIfAbsent()`.
    ///
    /// - Returns: The registered public key descriptor to send when provisioning, or
    ///   `nil` if there is no singleton key pair on this device.
    /// - Throws: `SudoTelephonyError` if the key store can't be read, or holds the
    ///   singleton's private key without its public key.
    func getSingletonKeyPair() throws -> RegisteredPublicKey?

    /// Create the singleton key pair if this device doesn't have it.
    ///
    /// The singleton key's ID is recorded in the key store, so it is carried by
    /// `exportKeys()` / `importKeys(archiveData:)` and cleared by `removeAllKeys()`.
    ///
    /// - Returns: Whether the key pair was created, and its ID.
    /// - Throws: `SudoTelephonyError` if the key pair can't be read or created.
    func createSingletonKeyPairIfAbsent() throws -> CreateSingletonKeysIfAbsentResult.KeyResult

    /// Remove the key pair named by `keyId`, unless it is the singleton key pair,
    /// which other phone numbers may still be sealed to.
    ///
    /// Removing a key pair that doesn't exist succeeds.
    ///
    /// - Parameter keyId: The key pair to remove.
    /// - Throws: `SudoTelephonyError` if the removal fails.
    func removeKeyPair(keyId: String) throws

    /// Unseal a base64 `RSAEncryptionOAEPAESGCM` envelope sealed to the key pair named
    /// by `keyId`, returning the plaintext string.
    ///
    /// The envelope is `[RSA-OAEP-sealed AES key][AES-GCM-sealed payload]`: the first
    /// RSA block is decrypted with the private key to recover the AES key, which then
    /// decrypts the remainder (`[nonce][ciphertext][tag]`).
    ///
    /// - Parameters:
    ///   - sealed: The base64-encoded sealed value.
    ///   - keyId: The key pair the value was sealed to.
    ///   - algorithm: The sealing algorithm reported by the service.
    /// - Returns: The decrypted UTF-8 string.
    /// - Throws: `SudoTelephonyError` if the value cannot be unsealed.
    func unsealString(_ sealed: String, withKeyId keyId: String, algorithm: String) throws -> String

    /// Remove every key this SDK holds in the key store, including the user's symmetric key and the record of its ID.
    ///
    /// Used to tear down local key material when the user resets or signs out.
    ///
    /// - Throws: `SudoTelephonyError` if the removal fails.
    func removeAllKeys() throws

    /// Export the SDK's cryptographic keys to a portable key archive, including the user's symmetric key and the
    /// record of its ID.
    ///
    /// The archive lets the user move their message-sealing keys to another device
    /// (or restore them after a reinstall), so retained sealed messages stay readable.
    /// Public keys are excluded to limit the archive size.
    ///
    /// - Returns: The serialized key archive. It contains private key material and
    ///   must be stored securely by the caller.
    /// - Throws: `SudoTelephonyError` if the export fails.
    func exportKeys() throws -> Data

    /// Export the SDK's cryptographic keys to a key archive encrypted with a key
    /// derived from `password`.
    ///
    /// Public keys are excluded to limit the archive size.
    ///
    /// - Parameter password: The password to protect the archive with. Must not be empty.
    /// - Returns: The serialized, password-protected key archive.
    /// - Throws: `SudoTelephonyError` if the export fails.
    func exportKeys(password: String) throws -> Data

    /// Import cryptographic keys from a key archive produced by `exportKeys()`.
    ///
    /// The archive replaces the existing keys, including the user's symmetric key and the record of its ID. An
    /// archive that is invalid, or contains keys outside this key manager's namespace or that the key store would
    /// otherwise skip, is refused before anything is removed. An archive with no keys imports nothing.
    ///
    /// - Parameter archiveData: The key archive to import.
    /// - Throws: `SudoTelephonyError.keyArchiveNotImportable` if the archive contains keys that can't be imported;
    ///   another `SudoTelephonyError` if the archive is invalid or saving the keys fails.
    func importKeys(archiveData: Data) throws

    /// Import cryptographic keys from a key archive produced by `exportKeys(password:)`.
    ///
    /// Behaves like `importKeys(archiveData:)` once the archive has been decrypted. An archive that can't be
    /// decrypted is refused before anything is removed.
    ///
    /// - Parameters:
    ///   - archiveData: The password-protected key archive to import.
    ///   - password: The password the archive was exported with.
    /// - Throws: `SudoTelephonyError.invalidKeyArchivePassword` if the archive can't be decrypted with `password`;
    ///   `SudoTelephonyError.keyArchiveNotImportable` if it contains keys that can't be imported; another
    ///   `SudoTelephonyError` if the archive is invalid, isn't password protected, or saving the keys fails.
    func importKeys(archiveData: Data, password: String) throws

    // MARK: - Symmetric key

    /// Get the user's symmetric key, creating it first if this device doesn't have it.
    ///
    /// The key's ID is recorded in the key store, so `exportKeys()` and `importKeys(archiveData:)` carry it and
    /// `removeAllKeys()` clears it. If the recorded key is missing, a new key replaces it, and the replacement is
    /// logged as an error.
    ///
    /// - Returns: Whether the key had to be created, and its ID.
    /// - Throws: `SudoTelephonyError` if the key can't be read or created.
    func getOrCreateSymmetricKey() throws -> CreateSingletonKeysIfAbsentResult.KeyResult
    /// Whether this device holds a symmetric key.
    ///
    /// - Parameter keyId: The symmetric key's ID.
    /// - Returns: `true` if the key is held on this device.
    /// - Throws: `SudoTelephonyError` if the key store can't be read.
    func symmetricKeyExists(keyId: String) throws -> Bool
    /// Seal a string with a symmetric key, using a new random IV.
    ///
    /// - Parameters:
    ///   - plainText: The string to seal.
    ///   - keyId: The symmetric key's ID.
    ///   - algorithm: The algorithm to seal with.
    /// - Returns: The Base64-encoded sealed value: the IV followed by the ciphertext.
    /// - Throws: `SudoTelephonyError.internalError` if the key isn't on this device or sealing fails.
    func sealString(
        _ plainText: String,
        withSymmetricKeyId keyId: String,
        algorithm: SymmetricSealingAlgorithm
    ) throws -> String
    /// Unseal a value sealed by `sealString(_:withSymmetricKeyId:algorithm:)`.
    ///
    /// - Parameters:
    ///   - sealed: The Base64-encoded sealed value.
    ///   - keyId: The ID of the symmetric key that sealed the value.
    ///   - algorithm: The algorithm the value was sealed with.
    /// - Returns: The unsealed UTF-8 string.
    /// - Throws: `SudoTelephonyError.unsealingFailed` if the value isn't valid, the key isn't on this device, or the
    ///   value can't be unsealed with it.
    func unsealString(
        _ sealed: String,
        withSymmetricKeyId keyId: String,
        algorithm: SymmetricSealingAlgorithm
    ) throws -> String
}
