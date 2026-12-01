//
//  ManifestField.swift
//  ProfileManifestKit
//
//  Created by David Rosenberg on 10/26/26.
//

import Foundation

/// A single field in the manifest schema.
public struct ManifestField: Decodable, Sendable {
    // MARK: - Apple-defined keys

    /// The name of the field.
    ///
    /// Required on all fields except immediate subkeys of an array.
    public let name: String?

    /// The human-readable title of the field.
    public let title: String?

    /// A description of the field.
    public let description: String?

    /// The data type of the field's value.
    public let type: ManifestFieldType

    /// The field's default value.
    ///
    /// Only set when the app's source or documentation confirms a real default; use
    /// `placeholder` for example values. Don't combine with `require`.
    ///
    /// - Important: Must match the field's `type`.
    ///
    /// - Note: Loaded as the field's `type` only through `Manifest.load(from:)`.
    public internal(set) var defaultValue: PlistValue?

    /// The allowed values for the field.
    ///
    /// - Important: Each value must match the field's `type`.
    ///
    /// - Note: Loaded as the field's `type` only through `Manifest.load(from:)`.
    public internal(set) var rangeList: [PlistValue]?

    /// The minimum value for the field.
    public let rangeMin: Double?

    /// The maximum value for the field.
    public let rangeMax: Double?

    /// A regular expression the field's value must match.
    public let format: String?

    /// The field's nested fields.
    public internal(set) var subkeys: [ManifestField]?

    /// The minimum number of items allowed in an array.
    public let repetitionMin: Int?

    /// The maximum number of items allowed in an array.
    public let repetitionMax: Int?

    /// When the field must be present in the payload.
    public let require: ManifestRequirement?

    /// Whether the field must be present in the payload.
    ///
    /// `true` is equivalent to setting `require` to `.always`.
    public let required: Bool?

    /// The conditions under which the field is required.
    ///
    /// - Note: Through `Manifest.load(from:)`, a rule that can't be evaluated as written is left
    ///   out, and recorded in `Manifest.issues`.
    public internal(set) var conditionals: [ManifestConditionalRule]?

    /// The conditions under which the field is excluded from the payload.
    ///
    /// - Note: Through `Manifest.load(from:)`, a rule that can't be evaluated as written is left
    ///   out, and recorded in `Manifest.issues`.
    public internal(set) var exclude: [ManifestExclusionRule]?

    /// The scopes where the field is valid.
    ///
    /// Defaults to `.user`.
    public let targets: [ManifestTarget]?

    // MARK: - Extended keys

    /// An example value shown to the user, never included in the exported payload.
    ///
    /// Use instead of `defaultValue` when the app doesn't define a real default.
    /// Ignored when `defaultValue` is set.
    ///
    /// - Note: Loaded as decoded, whatever its type, since it's only displayed.
    public let placeholder: PlistValue?

    /// The human-readable titles for the values in `rangeList`.
    ///
    /// `Manifest.load(from:)` drops the title at the position of each `rangeList` value it drops,
    /// so the titles that are left still pair with their values by position.
    ///
    /// - Important: Must contain the same number of items as `rangeList`.
    public internal(set) var rangeListTitles: [String]?

    /// The unit the field's value represents, such as milliseconds, hours, or characters.
    public let valueUnit: String?

    /// Whether the user's value is inverted before it's written to the payload.
    ///
    /// Set when `title` or `description` is worded as the opposite of the field's value.
    ///
    /// - Important: Only valid when `type` is `.boolean`.
    public let valueInverted: Bool?

    /// A note that draws the user's attention to something specific about the field.
    public let note: String?

    /// A URL to additional documentation for the field.
    public let documentationURL: String?

    /// Whether the field's value may be sensitive enough to warrant encrypting the profile.
    public let sensitive: Bool?

    /// Whether the device must be supervised for the field to work.
    ///
    /// - Note: Supervision isn't available on macOS; see `userApproved`.
    public let supervised: Bool?

    /// Whether the device must be user approved, or enrolled using DEP, for the field to work.
    public let userApproved: Bool?

    /// The platforms that support the field, such as `iOS`, `macOS`, or `tvOS`.
    public let platforms: [String]?

    /// The platforms that don't support the field.
    public let unsupportedPlatforms: [String]?

    /// The iOS version that started supporting the field.
    public let iOSMin: String?

    /// The iOS version that deprecated the field.
    public let iOSDeprecated: String?

    /// The iOS version that stopped supporting the field.
    public let iOSMax: String?

    /// The macOS version that started supporting the field.
    public let macOSMin: String?

    /// The macOS version that deprecated the field.
    public let macOSDeprecated: String?

    /// The macOS version that stopped supporting the field.
    public let macOSMax: String?

    /// The tvOS version that started supporting the field.
    public let tvOSMin: String?

    /// The tvOS version that deprecated the field.
    public let tvOSDeprecated: String?

    /// The tvOS version that stopped supporting the field.
    public let tvOSMax: String?

    /// The app version that started supporting the field.
    public let appMin: String?

    /// The app version that deprecated the field.
    public let appDeprecated: String?

    /// The app version that stopped supporting the field.
    public let appMax: String?

    enum CodingKeys: String, CodingKey {
        case name = "pfm_name"
        case title = "pfm_title"
        case description = "pfm_description"
        case type = "pfm_type"
        case defaultValue = "pfm_default"
        case rangeList = "pfm_range_list"
        case rangeMin = "pfm_range_min"
        case rangeMax = "pfm_range_max"
        case format = "pfm_format"
        case subkeys = "pfm_subkeys"
        case repetitionMin = "pfm_repetition_min"
        case repetitionMax = "pfm_repetition_max"
        case require = "pfm_require"
        case required = "pfm_required"
        case conditionals = "pfm_conditionals"
        case exclude = "pfm_exclude"
        case targets = "pfm_targets"

        case placeholder = "pfm_value_placeholder"
        case rangeListTitles = "pfm_range_list_titles"
        case valueUnit = "pfm_value_unit"
        case valueInverted = "pfm_value_inverted"
        case note = "pfm_note"
        case documentationURL = "pfm_documentation_url"
        case sensitive = "pfm_sensitive"
        case supervised = "pfm_supervised"
        case userApproved = "pfm_user_approved"
        case platforms = "pfm_platforms"
        case unsupportedPlatforms = "pfm_n_platforms"
        case iOSMin = "pfm_ios_min"
        case iOSDeprecated = "pfm_ios_deprecated"
        case iOSMax = "pfm_ios_max"
        case macOSMin = "pfm_macos_min"
        case macOSDeprecated = "pfm_macos_deprecated"
        case macOSMax = "pfm_macos_max"
        case tvOSMin = "pfm_tvos_min"
        case tvOSDeprecated = "pfm_tvos_deprecated"
        case tvOSMax = "pfm_tvos_max"
        case appMin = "pfm_app_min"
        case appDeprecated = "pfm_app_deprecated"
        case appMax = "pfm_app_max"
    }
}

/// The data type of a field's value.
public enum ManifestFieldType: String, Codable, Sendable {
    case string
    case boolean
    case integer
    case real
    case array
    case dictionary
    case data
    case date

    /// Decodes a type from its `pfm_type` string, reading `float` as `real`.
    ///
    /// - Note: `float` isn't in the spec. It's accepted because ProfileCreator, the spec's first
    ///   implementation, treats it as `real`. See `docs/decisions.md`.
    public init(from decoder: any Decoder) throws {
        let container = try decoder.singleValueContainer()
        let rawValue = try container.decode(String.self)

        // ProfileCreator's alias for real, the one undocumented type the kit accepts.
        if rawValue == "float" {
            self = .real
            return
        }

        guard let type = Self(rawValue: rawValue) else {
            throw DecodingError.dataCorruptedError(
                in: container,
                debugDescription: "Unknown pfm_type value: \(rawValue)",
            )
        }

        self = type
    }
}

/// When a field must be present in the payload.
public enum ManifestRequirement: String, Codable, Sendable {
    /// The field is always required.
    case always

    /// The field is always required, even when it's inside a nested dictionary.
    case alwaysNested = "always-nested"

    /// The field is required only when the profile is pushed by MDM.
    case push
}
