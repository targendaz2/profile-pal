//
//  ManifestConditionTests.swift
//  ProfileManifestKitTests
//
//  Created by David Rosenberg on 11/20/26.
//

import Foundation
import Testing

@testable import ProfileManifestKit

@Suite("ManifestCondition")
struct ManifestConditionTests {
    // Each list can hold values of any plist type, since it's compared against another field's
    // value, so the lists mix types to show each element decodes on its own.
    @Test("Decodes every target condition key into its property")
    func targetConditionAllKeys() async throws {
        // Given a target condition with every key set to a distinct value
        // And range lists that mix value types
        let data = try fixtureData(
            subject: "ManifestCondition",
            named: "target-condition-all-keys",
        )

        // When the condition is decoded as a ManifestTargetCondition
        let condition = try PropertyListDecoder().decode(ManifestTargetCondition.self, from: data)

        // Then each key's value is in its property
        #expect(condition.target == "Mode")
        #expect(condition.present == false)
        #expect(condition.rangeList == [.string("auto"), .int(2)])
        #expect(condition.negatedRangeList == [.bool(true), .double(1.5)])
        #expect(condition.containsAny == [.string("wifi")])
        #expect(condition.negatedContainsAny == [.int(7)])
        #expect(condition.platforms == ["macOS"])
    }

    // The spec requires pfm_target, but real manifests leave it out of conditions that test the
    // platform instead of a field, so the models accept it missing (see docs/decisions.md).
    @Test("Decodes a target condition without pfm_target")
    func targetConditionMissingTarget() async throws {
        // Given a target condition whose only key is pfm_present
        let data = try fixtureData(
            subject: "ManifestCondition",
            named: "target-condition-missing-target",
        )

        // When the condition is decoded as a ManifestTargetCondition
        let condition = try PropertyListDecoder().decode(ManifestTargetCondition.self, from: data)

        // Then it has no target
        #expect(condition.target == nil)

        // And its other keys still decode
        #expect(condition.present == true)
    }

    // Apple's manifests use this shape for conditions that test the platform instead of a field.
    @Test("Decodes a target condition with only pfm_platforms")
    func targetConditionPlatformsOnly() async throws {
        // Given a target condition whose only key is pfm_platforms
        let data = try fixtureData(
            subject: "ManifestCondition",
            named: "target-condition-platforms-only",
        )

        // When the condition is decoded as a ManifestTargetCondition
        let condition = try PropertyListDecoder().decode(ManifestTargetCondition.self, from: data)

        // Then its platforms are the key's value, in order
        #expect(condition.platforms == ["iOS", "macOS"])

        // And it has no target
        #expect(condition.target == nil)
    }

    @Test("Decodes a conditional rule with only target conditions")
    func conditionalRuleMinimal() async throws {
        // Given a conditional rule whose only key is pfm_target_conditions
        let data = try fixtureData(subject: "ManifestCondition", named: "conditional-rule-minimal")

        // When the rule is decoded as a ManifestConditionalRule
        let rule = try PropertyListDecoder().decode(ManifestConditionalRule.self, from: data)

        // Then its target conditions are the key's value
        #expect(rule.targetConditions.map(\.target) == ["Enabled"])

        // And it has no requirement, since pfm_require is optional
        #expect(rule.require == nil)
    }

    @Test("Throws when a conditional rule's pfm_target_conditions is missing")
    func conditionalRuleMissingConditions() async throws {
        // Given a conditional rule with pfm_require but no pfm_target_conditions key
        let data = try fixtureData(
            subject: "ManifestCondition",
            named: "conditional-rule-missing-conditions",
        )

        // When the rule is decoded as a ManifestConditionalRule
        let error = try #require(throws: DecodingError.self) {
            try PropertyListDecoder().decode(ManifestConditionalRule.self, from: data)
        }

        // Then decoding fails because a required key is absent
        guard case .keyNotFound(let key, _) = error else {
            Issue.record("Expected keyNotFound, got \(error)")
            return
        }

        // And the absent key is pfm_target_conditions
        #expect(key.stringValue == "pfm_target_conditions")
    }

    @Test("Throws when an exclusion rule's pfm_target_conditions is missing")
    func exclusionRuleMissingConditions() async throws {
        // Given an exclusion rule with no keys
        let data = try fixtureData(
            subject: "ManifestCondition",
            named: "exclusion-rule-missing-conditions",
        )

        // When the rule is decoded as a ManifestExclusionRule
        let error = try #require(throws: DecodingError.self) {
            try PropertyListDecoder().decode(ManifestExclusionRule.self, from: data)
        }

        // Then decoding fails because a required key is absent
        guard case .keyNotFound(let key, _) = error else {
            Issue.record("Expected keyNotFound, got \(error)")
            return
        }

        // And the absent key is pfm_target_conditions
        #expect(key.stringValue == "pfm_target_conditions")
    }

    // MARK: - Resolving targets

    @Test("Resolves a bare name to a sibling and types its range list")
    func targetConditionResolveBareName() async throws {
        // Given a manifest whose string field has a condition targeting a boolean sibling by name
        // And a range list holding <integer> 1
        let url = try fixtureURL(subject: "ManifestCondition", named: "manifest-target-bare-name")

        // When it's loaded from its URL
        let manifest = try Manifest.load(from: url)

        // Then the target is the sibling, zero levels up
        let condition = try firstCondition(of: manifest.subkeys[1])
        #expect(condition.resolvedTarget == ManifestTargetReference(levelsUp: 0, path: ["Enabled"]))

        // And the range list is loaded as a boolean
        #expect(condition.rangeList == [.bool(true)])

        // And the conversion is recorded on the conditioned field
        #expect(
            manifest.issues == [
                ManifestIssue(
                    fieldPath: ["Server"],
                    key: "pfm_range_list",
                    kind: .valueConverted(from: .int(1), to: .boolean),
                )
            ]
        )
    }

    @Test("Resolves a name inside an array's item to the item's own field, not a root field")
    func targetConditionResolveArrayItemSibling() async throws {
        // Given a manifest with a string field named Mode at the root
        // And an array whose item holds an integer Mode and an exclusion targeting Mode
        // And the exclusion's negated range list holding <string> "2"
        let url = try fixtureURL(
            subject: "ManifestCondition",
            named: "manifest-target-array-item-sibling",
        )

        // When it's loaded from its URL
        let manifest = try Manifest.load(from: url)

        // Then the target is the item's Mode, zero levels up
        let item = try #require(manifest.subkeys[1].subkeys?.first)
        let path = try #require(item.subkeys?[1])
        let rule = try #require(path.exclude?.first)
        let condition = try #require(rule.targetConditions.first)
        #expect(condition.resolvedTarget == ManifestTargetReference(levelsUp: 0, path: ["Mode"]))

        // And the negated range list is loaded as the item's integer type
        #expect(condition.negatedRangeList == [.int(2)])

        // And the conversion is recorded at the conditioned field's path
        #expect(
            manifest.issues == [
                ManifestIssue(
                    fieldPath: ["Rules", "[]", "Path"],
                    key: "pfm_n_range_list",
                    kind: .valueConverted(from: .string("2"), to: .integer),
                )
            ]
        )
    }

    @Test("Resolves a dotted path from the root when no nearer level matches")
    func targetConditionResolveDottedRootPath() async throws {
        // Given a manifest whose nested field has a condition targeting Network.Proxy.Type
        // And Network a field at the root, not among the conditioned field's siblings
        let url = try fixtureURL(
            subject: "ManifestCondition",
            named: "manifest-target-dotted-root-path",
        )

        // When it's loaded from its URL
        let manifest = try Manifest.load(from: url)

        // Then the target is the full path, one level up
        let host = try #require(manifest.subkeys[1].subkeys?.first)
        let condition = try firstCondition(of: host)
        #expect(
            condition.resolvedTarget
                == ManifestTargetReference(levelsUp: 1, path: ["Network", "Proxy", "Type"])
        )

        // And the range list, already a string, loads with no issue
        #expect(condition.rangeList == [.string("manual")])
        #expect(manifest.issues.isEmpty)
    }

    @Test("Resolves a dotted path that starts among the conditioned field's siblings")
    func targetConditionResolveDottedRelativePath() async throws {
        // Given a dictionary holding ServerSettings and a field targeting ServerSettings.Protocol
        let url = try fixtureURL(
            subject: "ManifestCondition",
            named: "manifest-target-dotted-relative-path",
        )

        // When it's loaded from its URL
        let manifest = try Manifest.load(from: url)

        // Then the target is the path from the sibling, zero levels up
        let serverURL = try #require(manifest.subkeys[0].subkeys?[1])
        let condition = try firstCondition(of: serverURL)
        #expect(
            condition.resolvedTarget
                == ManifestTargetReference(levelsUp: 0, path: ["ServerSettings", "Protocol"])
        )

        // And no issue is recorded
        #expect(manifest.issues.isEmpty)
    }

    // Some apps' preference keys contain dots, so a dotted target can name one field.
    @Test("Resolves a dotted target to a sibling whose name contains the dots")
    func targetConditionResolveDottedName() async throws {
        // Given a manifest whose field has a condition targeting AlwaysOn.Enabled
        // And AlwaysOn.Enabled a sibling boolean field with that whole name
        // And a range list holding <integer> 1
        let url = try fixtureURL(subject: "ManifestCondition", named: "manifest-target-dotted-name")

        // When it's loaded from its URL
        let manifest = try Manifest.load(from: url)

        // Then the target is the sibling, with its whole name as the path's only element
        let condition = try firstCondition(of: manifest.subkeys[1])
        #expect(
            condition.resolvedTarget
                == ManifestTargetReference(levelsUp: 0, path: ["AlwaysOn.Enabled"])
        )

        // And the range list is loaded as a boolean
        #expect(condition.rangeList == [.bool(true)])
    }

    @Test("Types contains lists as the target array's item")
    func targetConditionTypeContains() async throws {
        // Given a condition targeting an array of integers
        // And a contains list holding <string> "80" and a negated one holding <string> "x"
        let url = try fixtureURL(subject: "ManifestCondition", named: "manifest-target-contains")

        // When it's loaded from its URL
        let manifest = try Manifest.load(from: url)

        // Then "80" is loaded as an integer
        let condition = try firstCondition(of: manifest.subkeys[1])
        #expect(condition.containsAny == [.int(80)])

        // And "x" is left out
        #expect(condition.negatedContainsAny == [])

        // And both are recorded against the item's integer type
        #expect(
            manifest.issues == [
                ManifestIssue(
                    fieldPath: ["Firewall"],
                    key: "pfm_contains_any",
                    kind: .valueConverted(from: .string("80"), to: .integer),
                ),
                ManifestIssue(
                    fieldPath: ["Firewall"],
                    key: "pfm_n_contains_any",
                    kind: .valueDropped(.string("x"), expected: .integer),
                ),
            ]
        )
    }

    @Test(
        "Records an issue and leaves values untyped when a target can't be resolved",
        arguments: zip(
            [
                "manifest-target-ambiguous",
                "manifest-target-dotted-collision",
                "manifest-target-missing",
            ],
            [
                ManifestIssue.Kind.targetAmbiguous("Mode"),
                .targetAmbiguous("Proxy.Type"),
                .targetUnresolved("Nope"),
            ],
        ),
    )
    func targetConditionUnresolvable(fileName: String, kind: ManifestIssue.Kind) async throws {
        // Given a condition whose target matches two sibling fields with one name, or one field as
        // a path and another as a dotted name, or no field
        // And a range list holding <integer> 1
        let url = try fixtureURL(subject: "ManifestCondition", named: fileName)

        // When it's loaded from its URL
        let manifest = try Manifest.load(from: url)

        // Then the condition has no resolved target
        let condition = try firstCondition(of: try #require(manifest.subkeys.last))
        #expect(condition.resolvedTarget == nil)

        // And its range list is left as decoded
        #expect(condition.rangeList == [.int(1)])

        // And the target is recorded as the only issue
        #expect(
            manifest.issues == [ManifestIssue(fieldPath: ["Level"], key: "pfm_target", kind: kind)])
    }

    @Test("Skips a condition that tests only the platform")
    func targetConditionResolvePlatformsOnly() async throws {
        // Given a condition with pfm_platforms and no pfm_target
        let url = try fixtureURL(
            subject: "ManifestCondition",
            named: "manifest-target-platforms-only",
        )

        // When it's loaded from its URL
        let manifest = try Manifest.load(from: url)

        // Then the condition has no resolved target
        let condition = try firstCondition(of: manifest.subkeys[0])
        #expect(condition.resolvedTarget == nil)

        // And no issue is recorded
        #expect(manifest.issues.isEmpty)
    }

    /// The first condition in the first conditional rule of `field`.
    private func firstCondition(of field: ManifestField) throws -> ManifestTargetCondition {
        let rule = try #require(field.conditionals?.first)
        return try #require(rule.targetConditions.first)
    }
}
