# Plan: enforcing Swift style

## Status

| Step | State |
| --- | --- |
| A: swift-format rules, lint in CI, pre-commit hook | Done in [#24](https://github.com/targendaz2/profile-pal/pull/24), merged on 2026-12-01. |
| B: Compiler-enforced rules | **In review** in [#25](https://github.com/targendaz2/profile-pal/pull/25), branch `chore/compiler-style-rules`. |
| C: Style-check script | Not started. |
| D: Claude rule for what tools can't check | Not started. |

## Open follow-ups

- **Claude Code formatting hook:** a `PostToolUse` hook in `.claude/settings.json` that runs `swift-format format` on each Swift file Claude edits, so Claude's edits are formatted before the git hook runs.
- **App warnings in CI:** CI builds only the two framework schemes, so warnings in the `ProfilePal` app target aren't caught there. Add an app build step once the app has real code.
- **Scripting existing Claude rules:** parts of `testing-plist-fixtures.md` (`plutil -lint`, kebab-case names, tab indentation, Copy Files membership) and `testing-unit-test-style.md` (Given/When/Then order, `@Suite` naming) could move into the step C script.

## Context

The baseline is the [Google Swift Style Guide](https://google.github.io/swift/). Each of its rules is enforced by the first tool that can check it:

1. **swift-format**, through `.swift-format`.
2. **The compiler or a script**, run by a git pre-commit hook and by CI.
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
- `lineBreakBetweenDeclarationAttributes`: Google puts only parameterized attributes on their own line, and this setting moves every attribute. Step C checks it.

**Enforcement:**
- **CI:** a lint job in `.github/workflows/` running `xcrun swift-format lint --strict -r` over all six source folders. `--strict` turns warnings into a failing exit code.
- **Pre-commit hook:** `scripts/hooks/pre-commit` lints the staged `.swift` files with `--strict`. Each clone opts in once with `git config core.hooksPath scripts/hooks`. CLAUDE.md documents this, and CI is the backstop for clones that don't opt in.
- **CLAUDE.md:** the "Build, test, format" section adds `--strict` to the lint command and documents the hook setup.

## Step B: compiler-enforced rules

- **Warnings fail CI** (Google: "compile without warnings"), with deprecation warnings exempt as Google allows. CI's `xcodebuild` commands set `OTHER_SWIFT_FLAGS` to `$(inherited) -warnings-as-errors -Wwarning DeprecatedDeclaration`.
  - With Swift 6.4, `-Wwarning` overrides `-warnings-as-errors` only when it comes after it. `SWIFT_TREAT_WARNINGS_AS_ERRORS` leaves the order to Xcode, so both flags go in `OTHER_SWIFT_FLAGS`.
  - Checked locally on 2026-12-01: both framework schemes build and test clean with the flags, and a probe file's unused variable failed the build while its deprecated call stayed a warning.
  - Warnings stay warnings in local builds, so work in progress isn't blocked.
- **Explicit imports** (Google: import exactly what the file uses; don't rely on transitive imports): the `MemberImportVisibility` upcoming feature was already on in all six targets, set per target by Xcode's templates. No change needed; a new target must keep it on.

## Step C: style-check script

`scripts/check-style.sh`, run by the pre-commit hook and a CI step. Each check prints `file:line: message` and fails the run:

- **File names:** a file declaring one top-level type is named after it; an extension-only file is `Type+Something.swift`.
- **Encoding:** Swift files are UTF-8.
- **MARK comments:** `// MARK:` is followed by ` - `.
- **Attributes:** parameterized attributes (`@available(…)`, `@objc(…)`) are on their own line.
- **Access levels:** no explicit `internal`.
- **Test imports:** `@testable import` appears only in test targets.
- **Masking operators:** `&+`, `&-`, `&*`, `&<<`, `&>>` have a comment on the same or the previous line.

## Step D: Claude rule

`.claude/rules/coding-swift-style.md`, scoped to `**/*.swift`. It names Google's guide as the baseline, states the project's deviations, and covers only what steps A–C can't check:

- **Ordering:** members in a logical order the author can explain; overloads kept together; enum cases in a logical order, alphabetical when none exists.
- **Naming:** Apple's API Design Guidelines; delegate-method shapes; no type-name suffix on static properties returning the type; initializer parameters named after the properties they set.
- **Documentation:** every `public` declaration is documented, except protocol implementations, overrides, and self-explanatory enum cases. Method summaries are verb phrases and property summaries are noun phrases; no "This method…". The existing `coding-model-doc-comments.md` rule still governs model types.
- **Practices:** no sentinel values; `Optional` only for one obvious failure, `throws` otherwise; literal type via annotation or `as`, not an initializer call (`UInt64(5)`); no new operators, and operator overloads only with standard meaning.
- **Line wrapping:** where swift-format keeps a break the author wrote, follow Google's wrapping rules.
