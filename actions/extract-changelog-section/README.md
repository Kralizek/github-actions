# Extract changelog section

Extracts the notes for one version from a Markdown changelog, such as a
[Keep a Changelog](https://keepachangelog.com/) `CHANGELOG.md`, and writes them to a file
that can be used as release notes.

Requires `bash` and `awk`; no checkout options beyond the changelog file are needed.

## Inputs

| Input | Required | Default | Description |
|---|---:|---|---|
| `version` | Yes | | Version whose section is extracted, for example `1.2.0`. |
| `fallback-versions` | No | `''` | Newline-separated headings tried in order when the `version` section is missing or empty, for example `1.2.0` and `Unreleased`. |
| `changelog-file` | No | `CHANGELOG.md` | Path to the changelog. |
| `required` | No | `true` | Fail when no non-empty section is found. With `false`, the action succeeds and reports `found=false`. |
| `output-file` | No | `$RUNNER_TEMP/changelog-section.md` | Where the extracted notes are written. |
| `summary` | No | `true` | Also write the extracted notes to the job summary, so dry runs show the notes a release would use. |

## Outputs

| Output | Description |
|---|---|
| `found` | `true` when a non-empty section was found, otherwise `false`. |
| `heading` | The `version` or fallback whose section was extracted, or empty. |
| `notes-file` | Path to the extracted notes, or empty when nothing was found. |

## Section matching

A section starts at a level-2 heading whose first word is the requested version and ends
at the next level-1 or level-2 heading. These headings all match version `1.2.0`:

```markdown
## 1.2.0
## [1.2.0] - 2026-11-29
## v1.2.0
```

A leading `v` on the input is ignored, and the match is exact: `1.2` does not match
`## 1.2.0`. Lower-level headings (`### Added`, `### Fixed`) are kept, headings inside code
fences are ignored, and surrounding blank lines and a trailing block of link reference
definitions (`[1.2.0]: https://…`) are removed. A section containing only whitespace
counts as empty.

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

- uses: Kralizek/github-actions/actions/ensure-github-release@v0.7
  with:
    tag: ${{ steps.version.outputs.tag }}
    body-file: ${{ steps.changelog.outputs.notes-file }}
    generate-notes: 'true'
    release-notes-start-tag: ${{ steps.version.outputs.release-notes-start-tag }}
```

The action reference is illustrative; use a published version or commit SHA.
