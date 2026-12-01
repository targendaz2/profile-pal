//
//  Manifest.swift
//  ProfileManifestKit
//
//  Created by David Rosenberg on 10/27/26.
//

import Foundation

/// A payload manifest describing one payload domain and its fields.
public struct Manifest: Decodable, Sendable {
    // MARK: - Apple-defined keys

    /// The payload's domain, used as its `PayloadType`.
    public let domain: String

    /// The human-readable title of the payload.
    public let title: String?

    /// A description of the payload.
    public let description: String?

    /// The payload's fields.
    public internal(set) var subkeys: [ManifestField]

    /// The scopes where the payload is valid.
    ///
    /// Defaults to `.user`.
    public let targets: [ManifestTarget]?

    /// The version of the manifest file.
    ///
    /// Bump only when subkeys are added or removed.
    public let version: Int?

    /// The version of the manifest format.
    public let formatVersion: Int?

    // MARK: - Extended keys

    /// An identifier that lets one payload domain be split across multiple manifest files.
    ///
    /// Without it, files sharing a `domain` are treated as duplicates and overwrite each other.
    public let subdomain: String?

    /// How settings combine when multiple payloads of this type are installed on a device.
    public let interaction: ManifestInteraction?

    /// Whether only one payload of this type can be installed on a device.
    public let unique: Bool?

    /// A 64×64 pixel image representing the payload.
    public let icon: Data?

    /// A note that draws the user's attention to something specific about the payload.
    public let note: String?

    /// The URL of the app's homepage.
    ///
    /// Use the marketing or product page, never a download link.
    public let appURL: String?

    /// Whether the device must be supervised for the payload to work.
    ///
    /// - Note: Supervision isn't available on macOS; see `userApproved`.
    public let supervised: Bool?

    /// Whether the device must be user approved, or enrolled using DEP, for the payload to work.
    public let userApproved: Bool?

    /// The platforms that support the payload, such as `iOS`, `macOS`, or `tvOS`.
    public let platforms: [String]

    /// The iOS version that started supporting the payload.
    public let iOSMin: String?

    /// The iOS version that deprecated the payload.
    public let iOSDeprecated: String?

    /// The iOS version that stopped supporting the payload.
    public let iOSMax: String?

    /// The macOS version that started supporting the payload.
    public let macOSMin: String?

    /// The macOS version that deprecated the payload.
    public let macOSDeprecated: String?

    /// The macOS version that stopped supporting the payload.
    public let macOSMax: String?

    /// The tvOS version that started supporting the payload.
    public let tvOSMin: String?

    /// The tvOS version that deprecated the payload.
    public let tvOSDeprecated: String?

    /// The tvOS version that stopped supporting the payload.
    public let tvOSMax: String?

    /// The date the manifest was last modified.
    public let lastModified: Date?

    // MARK: - Loading

    /// The problems found while loading the manifest, each handled without failing the load.
    ///
    /// - Note: Filled in only by `load(from:)`.
    public internal(set) var issues: [ManifestIssue] = []

    enum CodingKeys: String, CodingKey {
        case domain = "pfm_domain"
        case title = "pfm_title"
        case description = "pfm_description"
        case subkeys = "pfm_subkeys"
        case targets = "pfm_targets"
        case version = "pfm_version"
        case formatVersion = "pfm_format_version"

        case subdomain = "pfm_subdomain"
        case interaction = "pfm_interaction"
        case unique = "pfm_unique"
        case icon = "pfm_icon"
        case note = "pfm_note"
        case appURL = "pfm_app_url"
        case supervised = "pfm_supervised"
        case userApproved = "pfm_user_approved"
        case platforms = "pfm_platforms"
        case iOSMin = "pfm_ios_min"
        case iOSDeprecated = "pfm_ios_deprecated"
        case iOSMax = "pfm_ios_max"
        case macOSMin = "pfm_macos_min"
        case macOSDeprecated = "pfm_macos_deprecated"
        case macOSMax = "pfm_macos_max"
        case tvOSMin = "pfm_tvos_min"
        case tvOSDeprecated = "pfm_tvos_deprecated"
        case tvOSMax = "pfm_tvos_max"
        case lastModified = "pfm_last_modified"
    }

    /// Decodes a manifest from the property list file at `url`, with its values typed.
    ///
    /// Each default and range-list value is loaded as its field's type, and a value that can't be
    /// is left out. Each condition's target is resolved, and the condition's values are loaded as
    /// the target's type; a rule with a condition that can't be evaluated as written is left out
    /// whole. Each conversion, each value or rule left out, and why, is recorded in `issues`.
    ///
    /// - Throws: An error if the file can't be read or isn't a valid manifest.
    public static func load(from url: URL) throws -> Self {
        let data = try Data(contentsOf: url)
        var manifest = try PropertyListDecoder().decode(Self.self, from: data)
        manifest.typeValues()
        manifest.resolveConditions()
        return manifest
    }
}

/// How settings combine when multiple payloads of the same type are installed on a device.
public enum ManifestInteraction: String, Codable, Sendable {
    /// The settings from every installed payload are merged.
    case combined

    /// Only one payload of this type can be in effect at a time.
    case exclusive

    /// The behavior isn't documented.
    case undefined
}

/// A scope where a payload or field is valid.
public enum ManifestTarget: String, Codable, Sendable {
    /// The user channel, whether installed manually or by MDM.
    case user

    /// The user channel, only when installed by MDM.
    case userManaged = "user-managed"

    /// The device channel, whether installed manually or by MDM.
    case system

    /// The device channel, only when installed by MDM.
    case systemManaged = "system-managed"
}
