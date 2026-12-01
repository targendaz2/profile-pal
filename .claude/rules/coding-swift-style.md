---
paths:
  - "**/*.swift"
---

# Swift style

Applies to all Swift code. The baseline is the [Google Swift Style Guide](https://google.github.io/swift/), which includes Apple's [API Design Guidelines](https://www.swift.org/documentation/api-design-guidelines/). The other rules in `.claude/rules/` add to it and win where they're more specific.

- **Deviations from Google:** 4-space indentation (continuation lines also use 4, not +2), and `case` labels indented one level inside `switch`. Don't "fix" either back to Google's style.
- **Already enforced by tools:** swift-format (`.swift-format`, run with `--strict`) handles formatting and its enabled rules. CI fails on compiler warnings other than deprecations, and `MemberImportVisibility` requires each file to import what it uses. Run `xcrun swift-format format -i` instead of formatting by hand. This rule covers only what those tools can't check.

## Files and structure

- **File names:** a file with one non-private top-level type is named after it (`ManifestIssue.swift`). A file of extensions to one type is `Type+Something.swift` (`PlistValue+Conversion.swift`). A file with several related types or only free functions takes a descriptive name (`ManifestCondition.swift`, `FixtureLoading.swift`).
- **Order:** order members in a sequence you could explain, never just appending new ones at the end. Keep overloads of the same name (including multiple `init`s) together, with nothing between them. Order enum cases logically, or alphabetically when there's no natural order.
- **MARK comments:** write `// MARK: - Title`, with the dash, so Xcode draws a divider.
- **Attributes:** an attribute with arguments (`@available(…)`, `@objc(…)`, `@Test(…)`) goes on its own line above the declaration. Property wrappers on properties may stay inline (`@Environment(\.dismiss) private var dismiss`). Attributes without arguments may share the line if it fits.

## Naming

- **Follow the API Design Guidelines:** names read as grammatical phrases at the call site, with argument labels where they clarify.
- **Static properties:** don't repeat the type name in a static property that returns the type (`Color.red`, not `Color.redColor`).
- **Initializers:** a parameter that sets a stored property has the property's name (`self.name = name`), unless a protocol requirement fixes the parameter's name (`Version.init?(_ description:)` from `LosslessStringConvertible`).
- **Delegate methods:** take the source object as the unlabeled first argument (`func tableView(_ tableView: TableView, didSelectRowAt index: Int)`).
- **No naming tricks for access:** hide things with `private` or `fileprivate`, not with a leading underscore.

## Access levels

- **Omit `internal`:** it's the default. `internal(set)` on a public property and `internal import` change behavior, so they stay.
- **Imports:** `@testable import` appears only in test targets.

## Documentation

- **What to document:** every `public` declaration, except protocol implementations (`init(from:)`, `description`, `==`), overrides, and enum cases whose names already say everything. `coding-model-doc-comments.md` asks for more on model types.
- **Summaries:** methods start with a verb phrase, and properties and types with a noun phrase. Never write "This method…" or "This property…". The summary is one sentence; put any detail in a following paragraph after a blank `///` line.
- **Define terms, don't restate:** a doc comment that only rephrases the name ("The canonical name.") should instead say what the term means.

## Practices

- **Force unwrap and force cast:** avoid `!` and `as!` outside tests. When one is truly safe, add `// swift-format-ignore: NeverForceUnwrap` and a comment stating the invariant that makes it safe.
- **Absence and failure:** use `Optional` for an expected absence or a single obvious failure, never a sentinel such as `-1`. Use `throws` with an error enum when there are several ways to fail.
- **Literal types:** give a literal its type with an annotation or `as` (`let mask: UInt64 = 5`, `5 as UInt64`), not an initializer call (`UInt64(5)`).
- **Operators:** don't define new operators. Overload an existing operator only when the meaning matches the standard one (`==`, `<`, arithmetic on number-like types).
- **Masking arithmetic:** use `&+`, `&-`, `&*`, `&<<`, and `&>>` only where wrapping is the point (hashing, checksums), with a comment saying so.
- **Line wrapping:** swift-format keeps line breaks you write. When you break a line yourself, follow Google's wrapping rules: a list goes either all on one line or one item per line, and a closing `)` either stays on the last item's line or sits alone.
