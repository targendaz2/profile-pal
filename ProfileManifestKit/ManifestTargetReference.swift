//
//  ManifestTargetReference.swift
//  ProfileManifestKit
//
//  Created by David Rosenberg on 11/30/26.
//

import Foundation

/// The field a condition's `target` names, located relative to the field the condition is on.
///
/// The location is relative, not a path from the manifest's root, so a condition inside an
/// array's item refers to the target in that same item.
public struct ManifestTargetReference: Sendable, Hashable {
    /// The number of levels outward from the conditioned field's siblings to where `path` starts.
    ///
    /// `0` means the path starts among the conditioned field's siblings, `1` among its parent's
    /// siblings, and so on. An array's item counts as a level.
    public let levelsUp: Int

    /// The names of the fields from that level down to the target.
    ///
    /// A target that names one field whose name contains dots has that name as its only element.
    public let path: [String]
}
