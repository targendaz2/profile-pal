//
//  Manifest+Conditions.swift
//  ProfileManifestKit
//
//  Created by David Rosenberg on 11/30/26.
//

import Foundation

extension Manifest {
    /// Resolves every condition's target and loads its values as the target's type, leaving out
    /// each rule that can't be evaluated as written.
    ///
    /// Each problem, and each rule left out, is recorded in `issues`.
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
    /// Resolves the conditions of this field's rules, and of its subkeys' rules.
    ///
    /// `scopes` holds the field lists from the manifest's root down to this field's siblings. A
    /// rule with any condition that can't be evaluated as written is left out, since its
    /// conditions must all match and the rest alone would match more often than written.
    mutating func resolveConditions(
        in scopes: [[ManifestField]],
        under parentPath: [String],
        issues: inout [ManifestIssue],
    ) {
        let path = parentPath + [name ?? "[]"]

        if let rules = conditionals {
            var loadedRules: [ManifestConditionalRule] = []

            for rule in rules {
                var loaded = rule

                if ManifestTargetCondition.resolve(
                    &loaded.targetConditions,
                    in: scopes,
                    at: path,
                    issues: &issues,
                ) {
                    loadedRules.append(loaded)
                } else {
                    let key = CodingKeys.conditionals.rawValue
                    let kind = ManifestIssue.Kind.conditionalRuleDropped(rule)
                    issues.append(ManifestIssue(fieldPath: path, key: key, kind: kind))
                }
            }

            conditionals = loadedRules
        }

        if let rules = exclude {
            var loadedRules: [ManifestExclusionRule] = []

            for rule in rules {
                var loaded = rule

                if ManifestTargetCondition.resolve(
                    &loaded.targetConditions,
                    in: scopes,
                    at: path,
                    issues: &issues,
                ) {
                    loadedRules.append(loaded)
                } else {
                    let key = CodingKeys.exclude.rawValue
                    let kind = ManifestIssue.Kind.exclusionRuleDropped(rule)
                    issues.append(ManifestIssue(fieldPath: path, key: key, kind: kind))
                }
            }

            exclude = loadedRules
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
    /// Resolves each of a rule's conditions, and returns whether all of them can be evaluated as
    /// written.
    ///
    /// Every condition is resolved, even after one fails, so each problem is recorded.
    fileprivate static func resolve(
        _ conditions: inout [ManifestTargetCondition],
        in scopes: [[ManifestField]],
        at path: [String],
        issues: inout [ManifestIssue],
    ) -> Bool {
        var allLoaded = true

        for index in conditions.indices
        where !conditions[index].resolve(in: scopes, at: path, issues: &issues) {
            allLoaded = false
        }

        return allLoaded
    }

    /// Resolves `target` against `scopes`, loads the condition's values as the target's type, and
    /// returns whether the condition can be evaluated as written.
    ///
    /// The search starts among the conditioned field's siblings, the last of `scopes`, and moves
    /// outward to the root. A target with a dot is read both ways the spec allows: as a path of
    /// names, and as one field name that contains dots. The first level where the readings reach
    /// exactly one field in all wins. A level where they reach more than one is ambiguous, and
    /// stops the search.
    private mutating func resolve(
        in scopes: [[ManifestField]],
        at path: [String],
        issues: inout [ManifestIssue],
    ) -> Bool {
        let key = CodingKeys.target.rawValue

        guard let target else {
            // A condition that tests only the platform has no field to resolve.
            if platforms != nil {
                return true
            }

            // Nothing the kit models is tested, such as a condition with only unmodeled keys.
            issues.append(ManifestIssue(fieldPath: path, key: key, kind: .targetMissing))
            return false
        }

        let readings = Self.readings(of: target)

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

                // Exactly one field at this level: it's the target.
                case 1:
                    let reference = ManifestTargetReference(
                        levelsUp: levelsUp,
                        path: reached[0].path,
                    )
                    resolvedTarget = reference
                    return typeValues(against: reached[0].field, at: path, issues: &issues)

                // Two fields at the nearest level share the name, or the path and the dotted name
                // each reach a field, so neither can be chosen.
                default:
                    let kind = ManifestIssue.Kind.targetAmbiguous(target)
                    issues.append(ManifestIssue(fieldPath: path, key: key, kind: kind))
                    return false
            }
        }

        let kind = ManifestIssue.Kind.targetUnresolved(target)
        issues.append(ManifestIssue(fieldPath: path, key: key, kind: kind))
        return false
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

    /// Loads the condition's values as the type of `target`, and returns whether every value
    /// loaded.
    ///
    /// Range lists are loaded as the target's type. Contains lists are loaded as the item type of
    /// an array target, and as the target's own type otherwise.
    private mutating func typeValues(
        against target: ManifestField,
        at path: [String],
        issues: inout [ManifestIssue],
    ) -> Bool {
        var allLoaded = true

        rangeList = Self.converted(
            rangeList,
            to: target,
            at: path,
            key: CodingKeys.rangeList.rawValue,
            allLoaded: &allLoaded,
            issues: &issues,
        )
        negatedRangeList = Self.converted(
            negatedRangeList,
            to: target,
            at: path,
            key: CodingKeys.negatedRangeList.rawValue,
            allLoaded: &allLoaded,
            issues: &issues,
        )

        let containedField: ManifestField

        if target.type != .array {
            // A scalar target: real manifests test it with a contains list, such as Apple's Dock
            // testing a string, so its values are the target's own type.
            containedField = target
        } else if let item = target.subkeys?.first {
            containedField = item
        } else {
            // An array with no item subkey gives the contained values no type to load as.
            let lists = [
                (containsAny, CodingKeys.containsAny), (negatedContainsAny, .negatedContainsAny),
            ]

            for (values, codingKey) in lists where values != nil {
                let issue = ManifestIssue(
                    fieldPath: path,
                    key: codingKey.rawValue,
                    kind: .itemTypeMissing,
                )
                issues.append(issue)
                allLoaded = false
            }

            return allLoaded
        }

        containsAny = Self.converted(
            containsAny,
            to: containedField,
            at: path,
            key: CodingKeys.containsAny.rawValue,
            allLoaded: &allLoaded,
            issues: &issues,
        )
        negatedContainsAny = Self.converted(
            negatedContainsAny,
            to: containedField,
            at: path,
            key: CodingKeys.negatedContainsAny.rawValue,
            allLoaded: &allLoaded,
            issues: &issues,
        )

        return allLoaded
    }

    /// The values loaded as the type of `field`, leaving out each one that can't be.
    ///
    /// `allLoaded` becomes `false` when any value, or any item or entry inside one, is left out.
    private static func converted(
        _ values: [PlistValue]?,
        to field: ManifestField,
        at path: [String],
        key: String,
        allLoaded: inout Bool,
        issues: inout [ManifestIssue],
    ) -> [PlistValue]? {
        guard let values else {
            return nil
        }

        var valueIssues: [ManifestIssue] = []
        var loaded: [PlistValue] = []

        for value in values {
            if let converted = value.converted(to: field, at: path, key: key, issues: &valueIssues)
            {
                loaded.append(converted)
            }
        }

        // A value left out was likely meant as some other value, so the rule may not test what
        // its author meant. A converted value still does.
        for issue in valueIssues {
            if case .valueDropped = issue.kind {
                allLoaded = false
            }
        }

        issues += valueIssues
        return loaded
    }
}
