//
//  Manifest+Conditions.swift
//  ProfileManifestKit
//
//  Created by David Rosenberg on 11/30/26.
//

import Foundation

extension Manifest {
    /// Resolves every condition's target, and loads its values as the target's type.
    ///
    /// A condition with no target is skipped. One whose target matches no field, or more than one,
    /// keeps its values as decoded, and the problem is recorded in `issues`.
    mutating func resolveConditions() {
        var issues: [ManifestIssue] = []

        // Each field searches the fields as they are now; resolving changes only conditions.
        let rootScope = subkeys

        for index in subkeys.indices {
            subkeys[index].resolveConditions(in: [rootScope], under: [], issues: &issues)
        }

        self.issues += issues
    }
}

extension ManifestField {
    /// Resolves the targets of this field's conditions, and its subkeys' conditions.
    ///
    /// `scopes` holds the field lists from the manifest's root down to this field's siblings.
    mutating func resolveConditions(
        in scopes: [[ManifestField]],
        under parentPath: [String],
        issues: inout [ManifestIssue],
    ) {
        let path = parentPath + [name ?? "[]"]

        for ruleIndex in conditionals?.indices ?? 0..<0 {
            for index in conditionals?[ruleIndex].targetConditions.indices ?? 0..<0 {
                conditionals?[ruleIndex].targetConditions[index]
                    .resolve(in: scopes, at: path, issues: &issues)
            }
        }

        for ruleIndex in exclude?.indices ?? 0..<0 {
            for index in exclude?[ruleIndex].targetConditions.indices ?? 0..<0 {
                exclude?[ruleIndex].targetConditions[index]
                    .resolve(in: scopes, at: path, issues: &issues)
            }
        }

        // No subkeys, so no nested conditions.
        guard let children = subkeys else {
            return
        }

        let childScopes = scopes + [children]

        for index in children.indices {
            subkeys?[index].resolveConditions(in: childScopes, under: path, issues: &issues)
        }
    }

    /// The fields reached by following `path` down from `fields`, by name.
    ///
    /// More than one field is returned only when a level has two fields with the same name.
    fileprivate static func fields(
        at path: ArraySlice<String>,
        in fields: [ManifestField],
    ) -> [ManifestField] {
        guard let name = path.first else {
            return []
        }

        // A linear search per level: a field's subkeys stay small.
        let named = fields.filter { $0.name == name }
        let rest = path.dropFirst()

        guard !rest.isEmpty else {
            return named
        }

        var reached: [ManifestField] = []

        for field in named {
            reached += Self.fields(at: rest, in: field.subkeys ?? [])
        }

        return reached
    }
}

extension ManifestTargetCondition {
    /// Resolves `target` against `scopes`, then loads the condition's values as the target's type.
    ///
    /// The search starts among the conditioned field's siblings, the last of `scopes`, and moves
    /// outward to the root. A target with a dot is read both ways the spec allows: as a path of
    /// names, and as one field name that contains dots. The first level where the readings reach
    /// exactly one field in all wins. A level where they reach more than one is ambiguous, and
    /// stops the search.
    fileprivate mutating func resolve(
        in scopes: [[ManifestField]],
        at path: [String],
        issues: inout [ManifestIssue],
    ) {
        // A condition that tests only the platform has no field to resolve.
        guard let target else {
            return
        }

        let readings = Self.readings(of: target)
        let key = CodingKeys.target.rawValue

        for (levelsUp, scope) in scopes.reversed().enumerated() {
            var reached: [(path: [String], field: ManifestField)] = []

            for reading in readings {
                for field in ManifestField.fields(at: reading[...], in: scope) {
                    reached.append((reading, field))
                }
            }

            switch reached.count {
                // Nothing at this level, so look one level further out.
                case 0:
                    continue

                case 1:
                    let reference = ManifestTargetReference(
                        levelsUp: levelsUp,
                        path: reached[0].path,
                    )
                    resolvedTarget = reference
                    typeValues(against: reached[0].field, at: path, issues: &issues)
                    return

                // Two fields at the nearest level share the name, or the path and the dotted name
                // each reach a field, so neither can be chosen.
                default:
                    let kind = ManifestIssue.Kind.targetAmbiguous(target)
                    issues.append(ManifestIssue(fieldPath: path, key: key, kind: kind))
                    return
            }
        }

        let kind = ManifestIssue.Kind.targetUnresolved(target)
        issues.append(ManifestIssue(fieldPath: path, key: key, kind: kind))
    }

    /// The paths of names `target` can be read as.
    ///
    /// The spec separates a path's names with dots, but a field's name can contain dots too, so a
    /// target with a dot is read both as a path and as one name.
    private static func readings(of target: String) -> [[String]] {
        let names = target.split(separator: ".", omittingEmptySubsequences: false).map(String.init)

        // No dot, so the path and the name are the same reading.
        guard names.count > 1 else {
            return [names]
        }

        return [names, [target]]
    }

    /// Loads the condition's range lists as the type of `target`, and its contains lists as the
    /// type of the item in `target`, an array.
    private mutating func typeValues(
        against target: ManifestField,
        at path: [String],
        issues: inout [ManifestIssue],
    ) {
        rangeList = Self.converted(
            rangeList,
            to: target,
            at: path,
            key: CodingKeys.rangeList.rawValue,
            issues: &issues,
        )
        negatedRangeList = Self.converted(
            negatedRangeList,
            to: target,
            at: path,
            key: CodingKeys.negatedRangeList.rawValue,
            issues: &issues,
        )

        // Only an array's item describes what the target contains, so other targets' values stay
        // as decoded.
        guard target.type == .array, let item = target.subkeys?.first else {
            return
        }

        containsAny = Self.converted(
            containsAny,
            to: item,
            at: path,
            key: CodingKeys.containsAny.rawValue,
            issues: &issues,
        )
        negatedContainsAny = Self.converted(
            negatedContainsAny,
            to: item,
            at: path,
            key: CodingKeys.negatedContainsAny.rawValue,
            issues: &issues,
        )
    }

    /// The values loaded as the type of `field`, leaving out each one that can't be.
    private static func converted(
        _ values: [PlistValue]?,
        to field: ManifestField,
        at path: [String],
        key: String,
        issues: inout [ManifestIssue],
    ) -> [PlistValue]? {
        guard let values else {
            return nil
        }

        var loaded: [PlistValue] = []

        for value in values {
            if let converted = value.converted(to: field, at: path, key: key, issues: &issues) {
                loaded.append(converted)
            }
        }

        return loaded
    }
}
