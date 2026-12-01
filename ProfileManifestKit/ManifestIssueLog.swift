//
//  ManifestIssueLog.swift
//  ProfileManifestKit
//
//  Created by David Rosenberg on 12/1/26.
//

import Foundation

/// The problems the kit found while loading a manifest, in the order it found them.
///
/// Order matters: a rule left out comes just after the issues that say why.
public struct ManifestIssueLog: Sendable, Hashable {
    private var entries: [ManifestIssue]

    /// Creates an empty log.
    public init() {
        entries = []
    }

    // MARK: - Lookup

    /// The issues recorded for the field at `fieldPath`, in the order they were recorded.
    ///
    /// Only the field itself matches, not its subkeys or array items.
    public func issues(at fieldPath: [String]) -> [ManifestIssue] {
        entries.filter { $0.fieldPath == fieldPath }
    }

    // MARK: - Recording

    /// Records an issue of `kind` for the field at `path`, in the manifest key `key`.
    mutating func record(_ kind: ManifestIssue.Kind, at path: [String], key: String) {
        entries.append(ManifestIssue(fieldPath: path, key: key, kind: kind))
    }

    /// Records how `value` loaded as `type`: a drop when `loaded` is `nil`, a conversion when
    /// it's changed, and nothing when it's unchanged.
    ///
    /// An int loaded as a double for a real field isn't recorded: a whole-number <real> decodes as
    /// an int, so the decoder can't tell it from an <integer>, and it isn't known to be a mismatch.
    mutating func recordLoad(
        of value: PlistValue,
        as loaded: PlistValue?,
        type: ManifestFieldType,
        at path: [String],
        key: String,
    ) {
        guard let loaded else {
            record(.valueDropped(value, expected: type), at: path, key: key)
            return
        }

        let isUnchanged = loaded == value
        let isNumberToReal =
            switch value {
                case .int, .uint: type == .real
                default: false
            }

        guard !isUnchanged, !isNumberToReal else {
            return
        }

        record(.valueConverted(from: value, to: type), at: path, key: key)
    }

    /// Appends the issues of `other`, after the ones already recorded.
    mutating func append(contentsOf other: ManifestIssueLog) {
        entries += other.entries
    }
}

extension ManifestIssueLog: RandomAccessCollection {
    public var startIndex: Int { entries.startIndex }
    public var endIndex: Int { entries.endIndex }

    public subscript(position: Int) -> ManifestIssue {
        entries[position]
    }
}

extension ManifestIssueLog: ExpressibleByArrayLiteral {
    public init(arrayLiteral elements: ManifestIssue...) {
        entries = elements
    }
}
