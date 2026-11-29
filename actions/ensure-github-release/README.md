# Ensure GitHub release

Creates or reuses a GitHub release for a selected tag and **exact commit**.
The caller supplies the release identity and expected commit. The action verifies
that the tag identifies that commit before returning the release details.

Requires checkout with Git history/tags, `gh`, `git`, `jq`, a token with
`contents: write` permission, and network access to the repository remote.
The caller remains responsible for packaging and attaching assets.

## Example

```yaml
permissions:
  contents: write

steps:
  - uses: actions/checkout@v7
    with:
      fetch-depth: 0
  - id: release
    uses: Kralizek/github-actions/actions/ensure-github-release@v0.5
    with:
      tag: v1.2.3
      target: ${{ github.sha }}
      prerelease: 'false'
      draft: 'true' # Optional; defaults to false
```

The action reference is illustrative; use a published version or commit SHA.

## Release notes

By default, the action generates release notes. Supply `body` for Markdown text or
`body-file` for a path to an existing Markdown file; these two inputs are mutually
exclusive. Existing releases retain their current notes.

`generate-notes` controls whether GitHub's generated notes are included:

| Value | Behavior |
|---|---|
| `auto` (default) | Generate notes only when neither `body` nor `body-file` is supplied. |
| `true` | Always generate notes. Explicit notes, when supplied, are placed above the generated notes. |
| `false` | Use only the explicit notes; `body` or `body-file` is required. |

`release-notes-start-tag` sets the baseline of generated notes and is rejected when
notes are not generated.

```yaml
- uses: Kralizek/github-actions/actions/ensure-github-release@v0.7
  with:
    tag: v1.2.3
    body-file: ${{ runner.temp }}/release-notes.md
    generate-notes: 'true'
    release-notes-start-tag: v1.2.2
```

## Behavior

* Missing release: creates it, optionally creating the tag, using explicit or generated notes. By default the release is published; `draft: 'true'` creates a draft.
* Existing release: preserves its metadata (including the draft/published state) and returns its identity. The `draft` input applies only on creation.
* Existing tag pointing to another commit: fails without moving the tag.
* API lookup errors other than a verified HTTP 404: fail closed.
* Verifies the tag's resolved commit after creation/reuse.

Outputs are `created` (`true`/`false`), `release-id`,
`release-url`, and `tag`.

This action does **not** upload assets, edit an existing release, or deduplicate
publication to external services. Callers should serialize competing release
operations for the same tag.
