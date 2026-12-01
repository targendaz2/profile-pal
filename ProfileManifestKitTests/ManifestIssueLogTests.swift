//
//  ManifestIssueLogTests.swift
//  ProfileManifestKitTests
//
//  Created by David Rosenberg on 12/1/26.
//

import Foundation
import Testing

@testable import ProfileManifestKit

@Suite("ManifestIssueLog")
struct ManifestIssueLogTests {
    @Test("Keeps recorded issues in the order they were recorded")
    func recordInOrder() async throws {
        // Given an empty log
        var log = ManifestIssueLog()

        // When an unresolved target, then the rule it drops, are recorded
        let rule = ManifestExclusionRule(targetConditions: [])
        log.record(.targetUnresolved("Mode"), at: ["Server"], key: "pfm_target")
        log.record(.exclusionRuleDropped(rule), at: ["Server"], key: "pfm_exclude")

        // Then the log holds both, cause first
        #expect(
            log == [
                ManifestIssue(
                    fieldPath: ["Server"],
                    key: "pfm_target",
                    kind: .targetUnresolved("Mode"),
                ),
                ManifestIssue(
                    fieldPath: ["Server"],
                    key: "pfm_exclude",
                    kind: .exclusionRuleDropped(rule),
                ),
            ]
        )
    }

    @Test("Appends another log's issues after its own")
    func appendContentsOf() async throws {
        // Given a log holding a missing target on Server
        // And a second log holding an unresolved target on Port
        var log = ManifestIssueLog()
        log.record(.targetMissing, at: ["Server"], key: "pfm_target")
        var other = ManifestIssueLog()
        other.record(.targetUnresolved("Mode"), at: ["Port"], key: "pfm_target")

        // When the second log is appended to the first
        log.append(contentsOf: other)

        // Then the first log holds Server's issue, then Port's
        #expect(log.map(\.fieldPath) == [["Server"], ["Port"]])
    }

    @Test("Returns only the issues recorded for the exact field path")
    func issuesAtFieldPath() async throws {
        // Given a log with issues on an array field, its item, and another field
        var log = ManifestIssueLog()
        log.record(.targetMissing, at: ["Ratios"], key: "pfm_target")
        log.record(
            .valueDropped(.string("high"), expected: .real), at: ["Ratios", "[]"],
            key: "pfm_default")
        log.record(.targetUnresolved("Mode"), at: ["Server"], key: "pfm_target")

        // When the issues for the array field are looked up
        let issues = log.issues(at: ["Ratios"])

        // Then only the array field's own issue is returned
        #expect(
            issues == [
                ManifestIssue(fieldPath: ["Ratios"], key: "pfm_target", kind: .targetMissing)
            ]
        )
    }

    @Test("Records nothing for an unchanged value or an int loaded as a real")
    func recordLoadUnchanged() async throws {
        // Given an empty log
        var log = ManifestIssueLog()

        // When a string loads unchanged as a string
        // And an .int loads as a .double for a real field
        log.recordLoad(
            of: .string("a"), as: .string("a"), type: .string, at: ["F"], key: "pfm_default")
        log.recordLoad(of: .int(2), as: .double(2), type: .real, at: ["F"], key: "pfm_default")

        // Then no issue is recorded
        #expect(log.isEmpty)
    }

    @Test("Records a changed value as converted and a missing one as dropped")
    func recordLoadChangedOrDropped() async throws {
        // Given an empty log
        var log = ManifestIssueLog()

        // When an .int 1 loads as a .bool for a boolean field
        // And a .string fails to load for an integer field
        log.recordLoad(of: .int(1), as: .bool(true), type: .boolean, at: ["F"], key: "pfm_default")
        log.recordLoad(of: .string("x"), as: nil, type: .integer, at: ["F"], key: "pfm_default")

        // Then a conversion, then a drop, are recorded
        #expect(
            log.map(\.kind) == [
                .valueConverted(from: .int(1), to: .boolean),
                .valueDropped(.string("x"), expected: .integer),
            ]
        )
    }
}
