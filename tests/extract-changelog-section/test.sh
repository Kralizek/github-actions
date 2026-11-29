#!/usr/bin/env bash
set -euo pipefail

root="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
script="$root/actions/extract-changelog-section/extract.sh"
work="$(mktemp -d)"
trap 'rm -rf "$work"' EXIT

cat > "$work/CHANGELOG.md" <<'MD'
# Changelog

All notable changes are documented here.

## Unreleased

### Added

- Upcoming feature.

## 1.2.0

### Added

- Feature one.

```markdown
## Not a heading inside a fence
```

### Fixed

- Bug fix.

## [1.1.0] - 2026-01-01

- Bracketed heading with a date.

## v1.0.1

- Prefixed heading.

## 1.0.0-rc.1

## 1.0.0

- Initial release.

[1.1.0]: https://example.invalid/compare/v1.0.1...v1.1.0
[1.0.0]: https://example.invalid/releases/v1.0.0
MD

export CHANGELOG_FILE="$work/CHANGELOG.md" RUNNER_TEMP="$work/tmp"
mkdir -p "$RUNNER_TEMP"

run_case() {
  export GITHUB_OUTPUT="$work/output" GITHUB_STEP_SUMMARY="$work/summary"
  : > "$GITHUB_OUTPUT"
  : > "$GITHUB_STEP_SUMMARY"
  bash "$script"
}

reset_inputs() {
  export CHANGELOG_VERSION='' CHANGELOG_FALLBACKS='' CHANGELOG_REQUIRED=true
  export CHANGELOG_OUTPUT_FILE="$work/notes.md" CHANGELOG_SUMMARY=true CHANGELOG_TITLE=''
  rm -f "$work/notes.md"
}

expect_failure() {
  if run_case >/dev/null 2>&1; then
    echo "Expected failure: $1" >&2
    exit 1
  fi
}

echo "Extracts a plain version section with subheadings and fenced headings"
reset_inputs
export CHANGELOG_VERSION=1.2.0
run_case >/dev/null
cat > "$work/expected" <<'MD'
### Added

- Feature one.

```markdown
## Not a heading inside a fence
```

### Fixed

- Bug fix.
MD
diff -u "$work/expected" "$work/notes.md"
grep -qx 'found=true' "$GITHUB_OUTPUT"
grep -qx 'heading=1.2.0' "$GITHUB_OUTPUT"
grep -qx "notes-file=$work/notes.md" "$GITHUB_OUTPUT"
grep -qx '## Changelog notes (1.2.0)' "$GITHUB_STEP_SUMMARY"
grep -qx -- '- Bug fix.' "$GITHUB_STEP_SUMMARY"

echo "Matches bracketed headings with a date"
reset_inputs
export CHANGELOG_VERSION=1.1.0
run_case >/dev/null
test "$(cat "$work/notes.md")" = '- Bracketed heading with a date.'

echo "Matches v-prefixed headings and versions"
reset_inputs
export CHANGELOG_VERSION=1.0.1
run_case >/dev/null
test "$(cat "$work/notes.md")" = '- Prefixed heading.'
reset_inputs
export CHANGELOG_VERSION=v1.0.1
run_case >/dev/null
test "$(cat "$work/notes.md")" = '- Prefixed heading.'

echo "Does not match a version prefix"
reset_inputs
export CHANGELOG_VERSION=1.2
expect_failure 'partial version'

echo "Drops trailing link reference definitions from the last section"
reset_inputs
export CHANGELOG_VERSION=1.0.0
run_case >/dev/null
test "$(cat "$work/notes.md")" = '- Initial release.'

echo "Fails when the required section is missing"
reset_inputs
export CHANGELOG_VERSION=9.9.9
expect_failure 'missing section'
test ! -e "$work/notes.md"

echo "Fails when the required section is empty"
reset_inputs
export CHANGELOG_VERSION=1.0.0-rc.1
expect_failure 'empty section'

echo "Falls back in order when the version section is missing or empty"
reset_inputs
export CHANGELOG_VERSION=1.0.0-rc.1 CHANGELOG_FALLBACKS=$'  9.9.9\n\nUnreleased\n1.2.0'
run_case >/dev/null
grep -qx 'heading=Unreleased' "$GITHUB_OUTPUT"
test "$(cat "$work/notes.md")" = $'### Added\n\n- Upcoming feature.'

echo "Reports not found when the section is optional"
reset_inputs
export CHANGELOG_VERSION=9.9.9 CHANGELOG_FALLBACKS=9.9 CHANGELOG_REQUIRED=false
run_case >/dev/null
grep -qx 'found=false' "$GITHUB_OUTPUT"
grep -qx 'heading=' "$GITHUB_OUTPUT"
grep -qx 'notes-file=' "$GITHUB_OUTPUT"
test ! -e "$work/notes.md"
test ! -s "$GITHUB_STEP_SUMMARY"

echo "Skips the job summary when disabled"
reset_inputs
export CHANGELOG_VERSION=1.2.0 CHANGELOG_SUMMARY=false
run_case >/dev/null
test ! -s "$GITHUB_STEP_SUMMARY"

echo "Defaults the output file to RUNNER_TEMP"
reset_inputs
export CHANGELOG_VERSION=1.2.0 CHANGELOG_OUTPUT_FILE=''
run_case >/dev/null
grep -qx "notes-file=$RUNNER_TEMP/changelog-section.md" "$GITHUB_OUTPUT"
test -s "$RUNNER_TEMP/changelog-section.md"

echo "Handles CRLF line endings"
reset_inputs
sed 's/$/\r/' "$work/CHANGELOG.md" > "$work/CHANGELOG.crlf.md"
export CHANGELOG_FILE="$work/CHANGELOG.crlf.md" CHANGELOG_VERSION=1.1.0
run_case >/dev/null
test "$(cat "$work/notes.md")" = '- Bracketed heading with a date.'
export CHANGELOG_FILE="$work/CHANGELOG.md"

echo "Rejects a missing changelog file"
reset_inputs
export CHANGELOG_VERSION=1.2.0 CHANGELOG_FILE="$work/missing.md"
expect_failure 'missing changelog'
export CHANGELOG_FILE="$work/CHANGELOG.md"

echo "Rejects invalid boolean inputs"
reset_inputs
export CHANGELOG_VERSION=1.2.0 CHANGELOG_REQUIRED=maybe
expect_failure 'invalid required'
reset_inputs
export CHANGELOG_VERSION=1.2.0 CHANGELOG_SUMMARY=maybe
expect_failure 'invalid summary'

echo "Supports Keep a Changelog 1.1.0 files"
cat > "$work/KEEPACHANGELOG.md" <<'MD'
# Changelog

All notable changes to this project will be documented in this file.

The format is based on [Keep a Changelog](https://keepachangelog.com/en/1.1.0/),
and this project adheres to [Semantic Versioning](https://semver.org/spec/v2.0.0.html).

## [Unreleased]

### Added

- Upcoming change ([#20]).

## [1.1.0] - 2026-11-29

### Added

- New feature ([#12]).

### Changed

- Behaviour change, see the [migration guide][migration].

### Deprecated

- Old option.

### Removed

- Legacy API.

### Fixed

- Crash on startup ([#10], [#11]).

### Security

- Patched dependency.

## [1.0.1] - 2026-06-01 [YANKED]

### Fixed

- Broken fix.

## [1.0.0](https://example.invalid/releases/v1.0.0) (2026-01-01)

### Added

- Initial release.

[unreleased]: https://example.invalid/compare/v1.1.0...HEAD
[1.1.0]: https://example.invalid/compare/v1.0.1...v1.1.0
[1.0.1]: https://example.invalid/compare/v1.0.0...v1.0.1
[#10]: https://example.invalid/issues/10
[#11]: https://example.invalid/issues/11
[#12]: https://example.invalid/issues/12
[#20]: https://example.invalid/issues/20
[Migration]: https://example.invalid/docs/migration
MD
export CHANGELOG_FILE="$work/KEEPACHANGELOG.md"

reset_inputs
export CHANGELOG_VERSION=1.1.0
run_case >/dev/null
cat > "$work/expected" <<'MD'
### Added

- New feature ([#12]).

### Changed

- Behaviour change, see the [migration guide][migration].

### Deprecated

- Old option.

### Removed

- Legacy API.

### Fixed

- Crash on startup ([#10], [#11]).

### Security

- Patched dependency.

[#10]: https://example.invalid/issues/10
[#11]: https://example.invalid/issues/11
[#12]: https://example.invalid/issues/12
[Migration]: https://example.invalid/docs/migration
MD
diff -u "$work/expected" "$work/notes.md"

echo "Matches [Unreleased] case-insensitively"
for heading in Unreleased unreleased UNRELEASED; do
  reset_inputs
  export CHANGELOG_VERSION="$heading"
  run_case >/dev/null
  test "$(cat "$work/notes.md")" = $'### Added\n\n- Upcoming change ([#20]).\n\n[#20]: https://example.invalid/issues/20'
done

echo "Matches yanked releases"
reset_inputs
export CHANGELOG_VERSION=1.0.1
run_case >/dev/null
test "$(cat "$work/notes.md")" = $'### Fixed\n\n- Broken fix.'

echo "Matches linked headings with a parenthesised date"
reset_inputs
export CHANGELOG_VERSION=1.0.0
run_case >/dev/null
test "$(cat "$work/notes.md")" = $'### Added\n\n- Initial release.'
export CHANGELOG_FILE="$work/CHANGELOG.md"

echo "Writes the title above the notes and link definitions"
reset_inputs
export CHANGELOG_FILE="$work/KEEPACHANGELOG.md" CHANGELOG_VERSION=Unreleased CHANGELOG_TITLE='## Changelog'
run_case >/dev/null
test "$(cat "$work/notes.md")" = $'## Changelog\n\n### Added\n\n- Upcoming change ([#20]).\n\n[#20]: https://example.invalid/issues/20'
grep -qx '## Changelog' "$GITHUB_STEP_SUMMARY"

echo "Does not write the title when no section is found"
reset_inputs
export CHANGELOG_VERSION=9.9.9 CHANGELOG_REQUIRED=false CHANGELOG_TITLE='## Changelog'
run_case >/dev/null
test ! -e "$work/notes.md"

echo "Rejects a multi-line title"
reset_inputs
export CHANGELOG_VERSION=1.1.0 CHANGELOG_TITLE=$'## Changelog\nextra'
expect_failure 'multi-line title'
export CHANGELOG_FILE="$work/CHANGELOG.md"

echo "extract-changelog-section tests passed"
