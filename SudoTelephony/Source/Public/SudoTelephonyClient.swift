//
// Copyright © 2026 Anonyome Labs, Inc. All rights reserved.
//
// SPDX-License-Identifier: Apache-2.0
//

import Foundation
import SudoTelephonyCommon
import SudoUser

/// The consumer-facing API for the Sudo Telephony SDK.
///
/// Consumers should code to this protocol, not to the concrete
/// `DefaultSudoTelephonyClient`.
public protocol SudoTelephonyClient: AnyObject {

    // MARK: - Supported Countries

    /// Fetch the countries the telephony service currently supports.
    ///
    /// - Returns: The supported countries as ISO 3166-1 alpha-2 country codes.
    /// - Throws: `SudoTelephonyError` if the operation fails.
    func getSupportedCountries() async throws -> [String]

    // MARK: - Configuration

    /// Fetch how the telephony service is configured, for example whether provisioning
    /// requires a Sudo ownership proof, and the search and list limits.
    ///
    /// - Throws: `SudoTelephonyError.internalError` if the service returns a block, unblock, delete or update limit that is not a
    ///   positive integer.
    func getConfigurationData() async throws -> TelephonyConfigurationData

    // MARK: - Phone Number Management

    /// Search the carrier for phone numbers available to provision.
    func searchAvailablePhoneNumbers(
        withInput input: SearchAvailablePhoneNumbersInput
    ) async throws -> PhoneNumberSearchResult

    /// Provision a number returned by a prior search. The SDK generates and registers
    /// the key its inbound messages are sealed to.
    func provisionPhoneNumber(withInput input: ProvisionPhoneNumberInput) async throws -> PhoneNumber

    /// Release a provisioned number back to the carrier. Without a singleton key pair, the
    /// number's key pair is then removed from the device. If that fails, this throws
    /// `SudoTelephonyError.keyPairRemovalFailed`, which carries the released number.
    func deprovisionPhoneNumber(withId id: String) async throws -> PhoneNumber

    /// Fetch a single provisioned number by ID (`nil` if absent or not the caller's).
    func getPhoneNumber(withId id: String) async throws -> PhoneNumber?

    /// List the caller's provisioned numbers, including any belonging to their Sudos.
    /// Use `PhoneNumber.sudoId` to find a Sudo's numbers.
    func listPhoneNumbers(withInput input: ListPhoneNumbersInput) async throws -> ListOutput<PhoneNumber>

    /// List the numbers a Sudo owns, oldest first. Released numbers aren't included,
    /// and another user's Sudo lists nothing.
    func listPhoneNumbersForSudoId(withInput input: ListPhoneNumbersForSudoIdInput) async throws -> ListOutput<PhoneNumber>

    // MARK: - SMS

    /// Fetch and unseal a single message by ID (`nil` if absent or not the caller's).
    func getPhoneMessage(withId id: String) async throws -> PhoneMessage?

    /// List and unseal a phone number's messages, newest first by default.
    ///
    /// - Returns: `success` with the page if every message was unsealed, or `partial`
    ///   with the readable messages and, for each message that couldn't be unsealed
    ///   (for example because this device doesn't have its key), a
    ///   `PartialPhoneMessage` and the reason.
    func listPhoneMessagesForPhoneNumberId(
        withInput input: ListPhoneMessagesForPhoneNumberIdInput
    ) async throws -> ListAPIResult<PhoneMessage, PartialPhoneMessage>

    /// List and unseal the messages of one conversation, newest first by default,
    /// with partial results as for `listPhoneMessagesForPhoneNumberId(withInput:)`.
    func listPhoneMessagesForConversationId(
        withInput input: ListPhoneMessagesForConversationIdInput
    ) async throws -> ListAPIResult<PhoneMessage, PartialPhoneMessage>

    /// Delete a batch of the caller's messages, up to
    /// `TelephonyConfigurationData.deletePhoneMessagesLimit`.
    func deletePhoneMessages(withInput input: DeletePhoneMessagesInput) async throws -> PhoneMessageBatchResult

    /// Set the read state of a batch of the caller's messages, up to
    /// `TelephonyConfigurationData.updatePhoneMessagesLimit`.
    func updatePhoneMessages(withInput input: UpdatePhoneMessagesInput) async throws -> PhoneMessageBatchResult

    // MARK: - Blocked Phone Numbers

    /// Block numbers from reaching the caller's phone numbers.
    ///
    /// A block covers all inbound communication from the number. The service drops a
    /// message from a blocked number without a notification or event. By default a block
    /// applies to every phone number of the caller, including numbers provisioned later;
    /// set `BlockPhoneNumbersInput.phoneNumberId` to limit it to one number. Messages
    /// received before the block are kept, and sending to a blocked number is not
    /// affected.
    ///
    /// Blocking a number that is already blocked in the same scope succeeds with the same
    /// ID, so the call is safe to repeat. The existing block keeps its original sealed
    /// number. If that number was sealed with a key this device doesn't hold, for example
    /// after `reset()`, blocking it again doesn't make it readable; unblock it with
    /// `unblockPhoneNumbers(withInput:)` and then block it again. A list longer than
    /// `TelephonyConfigurationData.blockPhoneNumbersLimit` is sent as several requests,
    /// one after another. If a later request fails, the error is thrown and the earlier
    /// requests stay applied; repeat the call to finish.
    ///
    /// Each number is sealed with the user's symmetric key so that
    /// `listBlockedPhoneNumbers(withInput:)` can show it. The first block on a device that
    /// has no symmetric key creates one, which changes the device's key material, so back
    /// the keys up again with `exportKeys(password:)`.
    ///
    /// - Parameter input: The numbers to block, and optionally the phone number to block
    ///   them for.
    /// - Returns: The IDs of the blocks that succeeded, one per distinct number in each
    ///   request, and of those that failed.
    /// - Throws:
    ///   - `SudoTelephonyError.phoneNumberNotFound` if `phoneNumberId` doesn't name one of
    ///     the caller's phone numbers.
    ///   - `SudoTelephonyError.invalidPhoneNumberState` if the phone number named by
    ///     `phoneNumberId` isn't `provisioning`, `active` or `suspended`.
    ///   - `SudoTelephonyError.invalidArgument` if a number isn't a valid phone number or
    ///     short code.
    ///   - Another `SudoTelephonyError` if the symmetric key can't be read or created, or a
    ///     request fails.
    func blockPhoneNumbers(withInput input: BlockPhoneNumbersInput) async throws -> BlockedPhoneNumberBatchResult

    /// Remove the blocks identified by `input.ids`.
    ///
    /// An ID that has no block is reported in `BlockedPhoneNumberBatchResult.succeededIds`,
    /// so the call is safe to repeat. A block of another user is reported in
    /// `BlockedPhoneNumberBatchResult.failedIds`. A list longer than
    /// `TelephonyConfigurationData.unblockPhoneNumbersLimit` is sent as several requests,
    /// one after another. If a later request fails, the error is thrown and the earlier
    /// requests stay applied; repeat the call to finish.
    ///
    /// - Parameter input: The IDs of the blocks to remove.
    /// - Returns: The IDs of the blocks that succeeded and failed to be removed.
    /// - Throws: `SudoTelephonyError` if a request fails.
    func unblockPhoneNumbers(withInput input: UnblockPhoneNumbersInput) async throws -> BlockedPhoneNumberBatchResult

    /// List the caller's blocked phone numbers, oldest first, with the blocked numbers
    /// unsealed.
    ///
    /// Lists every block of the caller, or only the blocks of one phone number when
    /// `ListBlockedPhoneNumbersInput.phoneNumberId` is set.
    ///
    /// A block whose number can't be unsealed, for example after `reset()` or on a device
    /// that hasn't imported the user's symmetric key, doesn't fail the page. The result is
    /// then `partial`, and returns the block as a `PartialBlockedPhoneNumber` without its
    /// number, with a `SudoTelephonyError.unsealingFailed` explaining why. Such a block can
    /// still be removed by its ID with `unblockPhoneNumbers(withInput:)`.
    ///
    /// - Parameter input: The phone number to list the blocks of, and paging.
    /// - Returns: `success` with the page if every block was unsealed, or `partial` with
    ///   the readable blocks and the blocks that couldn't be unsealed.
    /// - Throws:
    ///   - `SudoTelephonyError.phoneNumberNotFound` if `phoneNumberId` doesn't name one of
    ///     the caller's phone numbers.
    ///   - `SudoTelephonyError.invalidArgument` if `nextToken` wasn't issued by a previous
    ///     call of this list.
    ///   - Another `SudoTelephonyError` if the request fails.
    func listBlockedPhoneNumbers(
        withInput input: ListBlockedPhoneNumbersInput
    ) async throws -> ListAPIResult<BlockedPhoneNumber, PartialBlockedPhoneNumber>

    // MARK: - Subscriptions

    /// Subscribe to real-time changes to the caller's phone numbers, for example a number
    /// being provisioned becoming `active` or `failed`.
    ///
    /// The subscriber is told when the subscription connects, and when it disconnects
    /// with the cause. After a disconnect the subscription has ended, and the caller must
    /// subscribe again. Retain the token while updates are wanted; cancel or release it to
    /// stop. The subscriber is held weakly.
    ///
    /// - Throws: `SudoTelephonyError.notSignedIn` if no user is signed in.
    func subscribeToPhoneNumbers(subscriber: PhoneNumberSubscriber) async throws -> SubscriptionToken

    /// Subscribe to real-time changes to the caller's phone messages: received, updated or
    /// deleted. An event carries no message content; fetch the message with
    /// `getPhoneMessage(withId:)` to read its text.
    ///
    /// Connection state and the token behave as for `subscribeToPhoneNumbers(subscriber:)`.
    ///
    /// - Throws: `SudoTelephonyError.notSignedIn` if no user is signed in.
    func subscribeToPhoneMessages(subscriber: PhoneMessageSubscriber) async throws -> SubscriptionToken

    // MARK: - Sign-In Delegate

    /// Set a delegate to sign the user in when an operation is attempted while they
    /// aren't signed in, so an app can launch without waiting to sign in first.
    ///
    /// When set, every operation except subscriptions and the on-device key
    /// operations (`reset()`, `exportKeys`, `importKeys`) first checks
    /// whether the user is signed in, and if not calls the delegate's `signIn()`. If
    /// `signIn()` throws, the error is passed to the caller and the operation doesn't
    /// run.
    ///
    /// - Parameter delegate: The delegate, or `nil` to stop checking.
    func setSignInDelegate(_ delegate: SudoPlatformSignInDelegate?) async

    // MARK: - Lifecycle

    /// Create the singleton key pair every phone number is sealed to, if this device
    /// doesn't have it.
    ///
    /// Requires `SudoTelephonyClientConfig.enforceSingletonKeyPair`. Call it once the
    /// user is signed in, before provisioning: provisioning never creates the key, and
    /// fails with `SudoTelephonyError.singletonKeyPairNotFound` without it.
    ///
    /// The result says whether the key had to be created. If it was, the device's key
    /// material has changed, so back the keys up again with `exportKeys(password:)`. If the
    /// user already has phone numbers, a new key also means this device doesn't have
    /// the one they're sealed to (for example a second device, or one whose keys were
    /// removed), so import the user's key backup with `importKeys(archiveData:)`.
    ///
    /// - Returns: Whether the singleton key pair was created, and its ID.
    /// - Throws: `SudoTelephonyError.invalidConfig` if the client doesn't enforce a
    ///   singleton key pair; otherwise `SudoTelephonyError` if the key can't be
    ///   created.
    func createSingletonKeysIfAbsent() async throws -> CreateSingletonKeysIfAbsentResult

    /// Remove all on-device key material held by the SDK.
    ///
    /// Call when the user signs out or resets, to tear down local keys. This includes
    /// the singleton key pair, so call `createSingletonKeysIfAbsent()` again before
    /// provisioning.
    ///
    /// This also includes the user's symmetric key that seals blocked numbers. The blocks
    /// stay in force on the service, but `listBlockedPhoneNumbers(withInput:)` returns
    /// them as failed items until the key is imported again with
    /// `importKeys(archiveData:)`. They can still be removed by ID. A later
    /// `blockPhoneNumbers(withInput:)` creates a new symmetric key. Blocking an
    /// already-blocked number again keeps its old sealed value, so to make such a block
    /// readable with the new key, unblock it first and then block it again.
    ///
    /// - Throws: `SudoTelephonyError` if the removal fails.
    func reset() throws

    /// Export the SDK's cryptographic keys to a portable key archive.
    ///
    /// Use this to move a user's message-sealing keys to another device or to back
    /// them up before a reinstall, so retained sealed messages remain readable. The
    /// returned data contains private key material and must be stored securely.
    ///
    /// The archive holds the private keys of the phone numbers and the user's symmetric
    /// key that seals blocked numbers.
    ///
    /// - Returns: The serialized key archive.
    /// - Throws: `SudoTelephonyError` if the export fails.
    @available(*, deprecated, message: "The archive is not encrypted. Export a password-protected archive with exportKeys(password:) instead.")
    func exportKeys() throws -> Data

    /// Export the SDK's cryptographic keys to a key archive encrypted with a key
    /// derived from `password`.
    ///
    /// Use this to move a user's message-sealing keys to another device or to back
    /// them up before a reinstall, so retained sealed messages remain readable. The
    /// archive can only be imported with `password`. Its strength depends on the
    /// password, so use a strong one and keep it apart from the archive.
    ///
    /// - Parameter password: The password to protect the archive with.
    /// - Returns: The serialized, password-protected key archive, to be imported with
    ///   `importKeys(archiveData:password:)` and the same password.
    /// - Throws: `SudoTelephonyError.invalidArgument` if `password` is empty; otherwise
    ///   `SudoTelephonyError` if the export fails.
    func exportKeys(password: String) throws -> Data

    /// Import cryptographic keys from an archive produced by `exportKeys()`.
    ///
    /// The archive replaces the on-device keys. It's read and checked first, so an archive that is invalid or that
    /// this client can't import leaves the existing keys in place. An archive with no keys imports nothing and leaves
    /// the existing keys in place.
    ///
    /// The archive's keys must be in this client's key namespace (`keyNamespace` when the client was created).
    ///
    /// The imported keys include the user's symmetric key that seals blocked numbers, so
    /// `listBlockedPhoneNumbers(withInput:)` can unseal blocks made on the exporting device.
    ///
    /// - Parameter archiveData: The key archive to import.
    /// - Throws:
    ///   - `SudoTelephonyError.keyArchiveNotImportable` if the archive contains keys this client can't import, for
    ///     example keys exported under a different key namespace. The existing keys are unchanged.
    ///   - Another `SudoTelephonyError` if the archive is invalid, with the existing keys unchanged, or if saving the
    ///     keys fails. Saving happens after the existing keys are removed, so in that case restore them from the
    ///     app's own copy, such as an archive exported before the import.
    @available(
        *,
        deprecated,
        message: "The archive is not encrypted. Import a password-protected archive with importKeys(archiveData:password:) instead."
    )
    func importKeys(archiveData: Data) throws

    /// Import cryptographic keys from an archive produced by `exportKeys(password:)`.
    ///
    /// The archive replaces the on-device keys. It's decrypted with `password`, read and checked first, so an
    /// archive that can't be decrypted, is invalid, or that this client can't import leaves the existing keys in
    /// place. An archive with no keys imports nothing and leaves the existing keys in place.
    ///
    /// The archive's keys must be in this client's key namespace (`keyNamespace` when the client was created).
    ///
    /// The imported keys include the user's symmetric key that seals blocked numbers, so
    /// `listBlockedPhoneNumbers(withInput:)` can unseal blocks made on the exporting device.
    ///
    /// - Parameters:
    ///   - archiveData: The password-protected key archive to import.
    ///   - password: The password the archive was exported with.
    /// - Throws:
    ///   - `SudoTelephonyError.invalidArgument` if `archiveData` or `password` is empty.
    ///   - `SudoTelephonyError.invalidKeyArchivePassword` if the archive can't be decrypted with `password`, because
    ///     the password is wrong or the archive has been altered. The existing keys are unchanged.
    ///   - `SudoTelephonyError.keyArchiveNotImportable` if the archive contains keys this client can't import, for
    ///     example keys exported under a different key namespace. The existing keys are unchanged.
    ///   - Another `SudoTelephonyError` if the archive is invalid or isn't password protected, with the existing keys
    ///     unchanged, or if saving the keys fails. Saving happens after the existing keys are removed, so in that
    ///     case restore them from the app's own copy, such as an archive exported before the import.
    func importKeys(archiveData: Data, password: String) throws
}
