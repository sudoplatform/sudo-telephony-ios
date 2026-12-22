//
// Copyright © 2026 Anonyome Labs, Inc. All rights reserved.
//
// SPDX-License-Identifier: Apache-2.0
//

import Foundation

/// Descriptions of the SDK's public types that hide sensitive values, so logging an object, or an error that
/// describes one, doesn't leak them.
///
/// Public only so the SDK's other modules can use it.
public enum Redaction {

    /// Printed in place of a value that must not reach logs or crash reports.
    public static let placeholder = "<redacted>"

    /// Describes `value` in the format Swift prints a struct in, with the properties named in `redacted` replaced by
    /// `placeholder`.
    ///
    /// Every stored property is listed, so a property added later is printed without changing the caller. If a name in
    /// `redacted` matches no property, for example after a rename, every value is redacted rather than any printed.
    ///
    /// - Parameters:
    ///   - value: The value to describe.
    ///   - redacted: The names of the properties to redact.
    /// - Returns: For example `PhoneMessage(id: "mockId", body: <redacted>, ...)`. A redacted property with no value
    ///   is printed as `nil`, since its absence reveals nothing.
    public static func describe(_ value: Any, redacting redacted: String...) -> String {
        let properties = Mirror(reflecting: value).children.compactMap { child in
            child.label.map { (name: $0, value: child.value) }
        }
        let redactAll = !Set(redacted).isSubset(of: properties.map(\.name))
        let fields = properties.map { property in
            let shown = redactAll || redacted.contains(property.name)
                ? redact(property.value)
                : String(reflecting: property.value)
            return "\(property.name): \(shown)"
        }
        return "\(type(of: value))(\(fields.joined(separator: ", ")))"
    }

    /// `placeholder` for a value that is present, or `nil` for an optional with no value.
    private static func redact(_ value: Any) -> String {
        let mirror = Mirror(reflecting: value)
        return mirror.displayStyle == .optional && mirror.children.isEmpty ? "nil" : placeholder
    }
}
