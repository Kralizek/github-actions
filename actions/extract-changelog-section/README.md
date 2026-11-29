# Extract changelog section

Extracts the notes for one version from a Markdown changelog and writes them to a file
that can be used as release notes.

The action is designed for changelogs that follow
[Keep a Changelog 1.1.0](https://keepachangelog.com/en/1.1.0/), and also accepts the
common variants of its headings (see [Supported formats](#supported-formats)).

Requires `bash` and `awk`; no checkout options beyond the changelog file are needed.

## Inputs

| Input | Required | Default | Description |
|---|---:|---|---|
| `version` | Yes | | Version whose section is extracted, for example `1.2.0`. |
| `fallback-versions` | No | `''` | Newline-separated headings tried in order when the `version` section is missing or empty, for example `1.2.0` and `Unreleased`. |
| `changelog-file` | No | `CHANGELOG.md` | Path to the changelog. |
| `required` | No | `true` | Fail when no non-empty section is found. With `false`, the action succeeds and reports `found=false`. |
| `title` | No | `''` | Single Markdown line written above the extracted notes, for example `## Changelog`. See [Release notes headings](#release-notes-headings). |
| `output-file` | No | `$RUNNER_TEMP/changelog-section.md` | Where the extracted notes are written. |
| `summary` | No | `true` | Also write the extracted notes to the job summary, so dry runs show the notes a release would use. |

## Outputs

| Output | Description |
|---|---|
| `found` | `true` when a non-empty section was found, otherwise `false`. |
| `heading` | The `version` or fallback whose section was extracted, or empty. |
| `notes-file` | Path to the extracted notes, or empty when nothing was found. |

## Supported formats

### Keep a Changelog 1.1.0

Every element of the [Keep a Changelog 1.1.0](https://keepachangelog.com/en/1.1.0/)
format is supported:

```markdown
# Changelog

## [Unreleased]

### Added

- Upcoming change.

## [1.1.0] - 2026-11-29

### Added

- New feature ([#12]).

### Fixed

- Crash on startup.

## [1.0.1] - 2026-06-01 [YANKED]

[unreleased]: https://github.com/owner/repo/compare/v1.1.0...HEAD
[1.1.0]: https://github.com/owner/repo/compare/v1.0.1...v1.1.0
[#12]: https://github.com/owner/repo/issues/12
```

- **Version headings** in brackets with an ISO date, `## [1.1.0] - 2026-11-29`, match
  version `1.1.0`.
- **The `## [Unreleased]` section** matches `Unreleased`, which is useful as a
  `fallback-versions` entry for prereleases.
- **Yanked releases**, `## [1.0.1] - 2026-06-01 [YANKED]`, match their version.
- **Change type subsections** (`### Added`, `### Changed`, `### Deprecated`,
  `### Removed`, `### Fixed`, `### Security`) are kept as part of the extracted notes.
- **Link reference definitions** at the end of the file are not copied into the
  section that precedes them. Definitions the extracted notes do use, such as `[#12]`
  above or `[text][label]` links, are appended to the notes so the links still resolve
  in the release body. Labels are matched case-insensitively, as in Markdown.

### Heading variants

A section starts at a level-2 heading whose first word is the requested version and ends
at the next level-1 or level-2 heading. Besides the Keep a Changelog form, these
headings all match version `1.2.0`:

```markdown
## 1.2.0
## v1.2.0
## 1.2.0 - 2026-11-29
## 1.2.0 (2026-11-29)
## [1.2.0](https://github.com/owner/repo/compare/v1.1.0...v1.2.0) (2026-11-29)
```

Matching rules:

- Headings and the requested version are compared case-insensitively, after removing
  the surrounding brackets and a leading `v`.
- The match is exact: `1.2` does not match `## 1.2.0`, and `1.2.0` does not match
  `## 1.2.0-rc.1`.
- Headings inside fenced code blocks are ignored.
- Surrounding blank lines are removed. A section containing only whitespace counts as
  empty.

## Release notes headings

Keep a Changelog sections use `###` subsections (`### Added`, `### Fixed`), while
GitHub's generated release notes start with `## What's Changed`. When both are combined
in one release body, set `title: '## Changelog'` so the two parts sit at the same
heading level:

```markdown
## Changelog

### Added

- New feature.

## What's Changed

* Add new feature by @octocat in #12
```

## Example

Require the stable release's section, and fall back to the base version or `Unreleased`
for prereleases:

```yaml
- id: version
  uses: Kralizek/github-actions/actions/calculate-next-version@v0.7
  with:
    bump: minor

- id: changelog
  uses: Kralizek/github-actions/actions/extract-changelog-section@v0.7
  with:
    version: ${{ steps.version.outputs.version }}
    fallback-versions: |
      ${{ steps.version.outputs.prerelease == 'true' && steps.version.outputs.base-version || '' }}
      ${{ steps.version.outputs.prerelease == 'true' && 'Unreleased' || '' }}
    required: ${{ steps.version.outputs.prerelease != 'true' }}
    title: '## Changelog'

- uses: Kralizek/github-actions/actions/ensure-github-release@v0.7
  with:
    tag: ${{ steps.version.outputs.tag }}
    body-file: ${{ steps.changelog.outputs.notes-file }}
    generate-notes: 'true'
    release-notes-start-tag: ${{ steps.version.outputs.release-notes-start-tag }}
```

The action reference is illustrative; use a published version or commit SHA.
