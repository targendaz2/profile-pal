# Plan: enforcing Swift style

## Status

**Complete** as of 2026-12-01. Every step is done or dropped, and no follow-ups are open.

| Step | State |
| --- | --- |
| A: swift-format rules, lint in CI, pre-commit hook | Done in [#24](https://github.com/targendaz2/profile-pal/pull/24), merged on 2026-12-01. |
| B: Compiler-enforced rules | Done in [#25](https://github.com/targendaz2/profile-pal/pull/25), merged on 2026-12-01. |
| C: Style-check script | Dropped on 2026-12-01; its checks move to step D. |
| D: Claude rule for what tools can't check | Done in [#26](https://github.com/targendaz2/profile-pal/pull/26), merged on 2026-12-01. |

## Open follow-ups

None. The two follow-ups found along the way are done:

- **App warnings in CI:** [#27](https://github.com/targendaz2/profile-pal/pull/27) builds the app and runs `ProfilePalTests` with CI's warning flags.
- **Claude Code formatting hook:** [#28](https://github.com/targendaz2/profile-pal/pull/28) runs `swift-format format` on each Swift file Claude writes or edits, through a `PostToolUse` hook in `.claude/settings.json`.

## Context

The baseline is the [Google Swift Style Guide](https://google.github.io/swift/). Each of its rules is enforced by the first tool that can check it:

1. **swift-format**, through `.swift-format`.
2. **The compiler**, run by CI.
3. **Claude**, through a rule in `.claude/rules/`, only for what tools can't check.

The project's deviations from Google's guide:
- **4-space indentation**, not 2. Continuation lines use one indent (4 spaces) where Google uses +2.
- **`case` labels indented** one level inside `switch`. Google keeps them flush with `switch`.

These deviations are stated in the step D rule so nobody "fixes" them back to Google's style.

On 2026-11-30, `.swift-format` already matched swift-format's defaults (which follow Google's guide) except for indentation, switch indentation, and `multilineTrailingCommaBehavior`. The 18 Swift files linted clean.

## Step A: swift-format

**Config changes:**
- `multilineTrailingCommaBehavior` → `keptAsWritten`, matching Google: trailing commas are required in multi-line collection literals (still enforced by `multiElementCollectionTrailingCommas`). Multi-line parameter and argument lists are left as written. Tested in a scratch file: collections gain the comma, existing parameter-list commas stay.
- Turn on these rules, which had no violations on 2026-11-30: `NeverForceUnwrap`, `NeverUseForceTry`, `NeverUseImplicitlyUnwrappedOptionals`, `UseEarlyExits`, `UseWhereClausesInForLoops`, `NoLeadingUnderscores`, `ValidateDocumentationComments`, `AlwaysUseLiteralForEmptyCollectionInit`.
  - The three `Never*` rules skip test files, matching Google's exemption for tests. A scratch test confirmed that files importing `Testing` are skipped, as well as files importing `XCTest`.
  - A justified force unwrap in app code takes `// swift-format-ignore: NeverForceUnwrap` plus a comment stating the invariant, as Google asks.
- `BeginDocumentationCommentWithOneLineSummary`: 3 violations. Two are real: summaries with a second sentence (`ManifestField.targets`, `Manifest.targets`). One is a false positive on `PlistValue.converted(to:at:key:issues:)`, likely from the code spans in its summary. Turn the rule on and fix the two real ones. The false positive takes a `swift-format-ignore` or a reworded summary.

**Leave off:**
- `AllPublicDeclarationsHaveDocumentation`: its 6 violations are all protocol implementations (`init(from:)`, `encode(to:)`, `description`, `==`, `hash(into:)`, `<`), which Google exempts. The rule also can't exempt self-explanatory enum cases. Google's documentation requirement goes to step D.
- `NoEmptyLinesOpeningClosingBraces`: Google allows a blank line before a type's first member.
- `lineBreakBetweenDeclarationAttributes`: Google puts only parameterized attributes on their own line, and this setting moves every attribute. Step D covers it.

**Enforcement:**
- **CI:** a lint job in `.github/workflows/` running `xcrun swift-format lint --strict -r` over all six source folders. `--strict` turns warnings into a failing exit code.
- **Pre-commit hook:** `scripts/hooks/pre-commit` lints the staged `.swift` files with `--strict`. Each clone opts in once with `git config core.hooksPath scripts/hooks`. CLAUDE.md documents this, and CI is the backstop for clones that don't opt in.
- **CLAUDE.md:** the "Build, test, format" section adds `--strict` to the lint command and documents the hook setup.

## Step B: compiler-enforced rules

- **Warnings fail CI** (Google: "compile without warnings"), with deprecation warnings exempt as Google allows. CI's `xcodebuild` commands set `OTHER_SWIFT_FLAGS` to `$(inherited) -warnings-as-errors -Wwarning DeprecatedDeclaration`.
  - With Swift 6.4, `-Wwarning` overrides `-warnings-as-errors` only when it comes after it. `SWIFT_TREAT_WARNINGS_AS_ERRORS` leaves the order to Xcode, so both flags go in `OTHER_SWIFT_FLAGS`.
  - Checked locally on 2026-12-01: both framework schemes build and test clean with the flags, and a probe file's unused variable failed the build while its deprecated call stayed a warning.
  - Warnings stay warnings in local builds, so work in progress isn't blocked.
  - CI first covered only the two framework schemes. [#27](https://github.com/targendaz2/profile-pal/pull/27) added a step that builds the app and runs `ProfilePalTests` with the same flags.
- **Explicit imports** (Google: import exactly what the file uses; don't rely on transitive imports): the `MemberImportVisibility` upcoming feature was already on in all six targets, set per target by Xcode's templates. No change needed; a new target must keep it on.

## Step C: style-check script (dropped)

A custom `scripts/check-style.sh` was written and tested, then dropped on 2026-12-01: a hand-written checker is a maintenance burden the project doesn't want. Its checks move to step D, except UTF-8 encoding, which Xcode already guarantees by saving Swift files as UTF-8. See [decisions.md](../decisions.md).

## Step D: Claude rule

`.claude/rules/coding-swift-style.md`, scoped to `**/*.swift`. It names Google's guide as the baseline, states the project's deviations, and covers only what steps A and B can't check:

- **Ordering:** members in a logical order the author can explain; overloads kept together; enum cases in a logical order, alphabetical when none exists.
- **Naming:** Apple's API Design Guidelines; delegate-method shapes; no type-name suffix on static properties returning the type; initializer parameters named after the properties they set.
- **Documentation:** every `public` declaration is documented, except protocol implementations, overrides, and self-explanatory enum cases. Method summaries are verb phrases and property summaries are noun phrases; no "This method…". The existing `coding-model-doc-comments.md` rule still governs model types.
- **Practices:** no sentinel values; `Optional` only for one obvious failure, `throws` otherwise; literal type via annotation or `as`, not an initializer call (`UInt64(5)`); no new operators, and operator overloads only with standard meaning.
- **Line wrapping:** where swift-format keeps a break the author wrote, follow Google's wrapping rules.
- **File names:** a file with one non-private top-level type is named after it; a file of extensions to one type is `Type+Something.swift`. Files with several related types or free functions keep a descriptive name, as Google allows.
- **MARK comments:** written `// MARK: - Title`.
- **Attributes:** parameterized attributes go on their own line above the declaration. Property wrappers on properties (`@Environment(\.dismiss) private var dismiss`) may stay inline; compiler attributes such as `@available(…)` may not.
- **Access levels:** no bare `internal`. `internal(set)` on a public property and `internal import` are allowed, since they change behavior.
- **Test imports:** `@testable import` only in test targets.
- **Masking operators:** `&+`, `&-`, `&*`, `&<<`, `&>>` only with a comment saying why wrapping arithmetic is wanted.
