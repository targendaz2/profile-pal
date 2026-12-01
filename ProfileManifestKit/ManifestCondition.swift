//
//  ManifestCondition.swift
//  ProfileManifestKit
//
//  Created by David Rosenberg on 10/26/26.
//

import Foundation

/// A condition that tests the state of another field, or the platform the profile targets.
public struct ManifestTargetCondition: Decodable, Sendable, Hashable {
    // MARK: - Apple-defined keys

    /// The name of the target field, or a dot-separated path for a nested field.
    ///
    /// `nil` when the condition doesn't test a field, such as one that tests only `platforms`.
    ///
    /// - Note: The spec requires this key; it's optional so real manifests that leave it out load.
    public let target: String?

    /// Whether the target field must be present in the payload.
    public let present: Bool?

    /// The values the target field's value must be one of.
    ///
    /// - Note: Loaded as the target field's `type` only through `Manifest.load(from:)`.
    public internal(set) var rangeList: [PlistValue]?

    /// The values the target field's value must not be one of.
    ///
    /// - Note: Loaded as the target field's `type` only through `Manifest.load(from:)`.
    public internal(set) var negatedRangeList: [PlistValue]?

    /// The values the target field's value must contain at least one of.
    ///
    /// - Note: Loaded as the target array's item type, or the target field's `type` when the field
    ///   isn't an array, only through `Manifest.load(from:)`.
    public internal(set) var containsAny: [PlistValue]?

    /// The values the target field's value must not contain any of.
    ///
    /// - Note: Loaded as the target array's item type, or the target field's `type` when the field
    ///   isn't an array, only through `Manifest.load(from:)`.
    public internal(set) var negatedContainsAny: [PlistValue]?

    // MARK: - Extended keys

    /// The platforms the profile must target for the condition to match, such as `iOS` or `macOS`.
    public let platforms: [String]?

    // MARK: - Loading

    /// The field `target` names, located relative to the field the condition is on.
    ///
    /// `nil` when the condition tests only `platforms`. Every other condition that
    /// `Manifest.load(from:)` returns has one, since a rule whose target can't be resolved is left
    /// out.
    ///
    /// - Note: Filled in only by `Manifest.load(from:)`.
    public internal(set) var resolvedTarget: ManifestTargetReference?

    enum CodingKeys: String, CodingKey {
        case target = "pfm_target"
        case present = "pfm_present"
        case rangeList = "pfm_range_list"
        case negatedRangeList = "pfm_n_range_list"
        case containsAny = "pfm_contains_any"
        case negatedContainsAny = "pfm_n_contains_any"

        case platforms = "pfm_platforms"
    }
}

/// A rule that changes when the field is required once all of its conditions match.
public struct ManifestConditionalRule: Decodable, Sendable, Hashable {
    /// When the field must be present in the payload if the conditions match.
    ///
    /// - Note: The spec allows only `.always` and `.push` here, but `.alwaysNested` decodes too.
    public let require: ManifestRequirement?

    /// The conditions that must all match for the rule to apply.
    public internal(set) var targetConditions: [ManifestTargetCondition]

    enum CodingKeys: String, CodingKey {
        case require = "pfm_require"
        case targetConditions = "pfm_target_conditions"
    }
}

/// A rule that excludes the field from the payload once all of its conditions match.
public struct ManifestExclusionRule: Decodable, Sendable, Hashable {
    /// The conditions that must all match for the field to be excluded.
    public internal(set) var targetConditions: [ManifestTargetCondition]

    enum CodingKeys: String, CodingKey {
        case targetConditions = "pfm_target_conditions"
    }
}
