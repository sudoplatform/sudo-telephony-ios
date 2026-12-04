//
// Copyright © 2026 Anonyome Labs, Inc. All rights reserved.
//
// SPDX-License-Identifier: Apache-2.0
//

import Foundation

/// An algorithm the SDK seals values with, using the user's symmetric key.
///
/// Every sealed value starts with a new random IV, followed by the ciphertext, and is Base64 encoded. The raw value is
/// recorded on each sealed value, so the value is always unsealed with the algorithm that sealed it. The raw values
/// match the JS SDK's `EncryptionAlgorithm`.
public enum SymmetricSealingAlgorithm: String, CaseIterable, Equatable, Sendable {

    /// AES-GCM with a 12-byte IV. The ciphertext ends with a 16-byte authentication tag.
    case aesGcmNoPadding = "AES/GCM/NoPadding"

    /// AES-CBC with PKCS#7 padding and a 16-byte IV.
    case aesCbcPkcs7Padding = "AES/CBC/PKCS7Padding"
}
