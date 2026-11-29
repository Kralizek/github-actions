#!/usr/bin/env bash
set -euo pipefail

: "${CHANGELOG_VERSION:?version required}"
: "${GITHUB_OUTPUT:?GITHUB_OUTPUT required}"
changelog_file="${CHANGELOG_FILE:-CHANGELOG.md}"
required="${CHANGELOG_REQUIRED:-true}"
summary="${CHANGELOG_SUMMARY:-true}"

for flag in "$required" "$summary"; do
  if [[ "$flag" != true && "$flag" != false ]]; then
    echo "::error::required and summary must be true or false" >&2
    exit 1
  fi
done
if [[ ! -f "$changelog_file" ]]; then
  echo "::error::Changelog file does not exist: $changelog_file" >&2
  exit 1
fi

output_file="${CHANGELOG_OUTPUT_FILE:-}"
if [[ -z "$output_file" ]]; then
  output_file="${RUNNER_TEMP:-$(mktemp -d)}/changelog-section.md"
fi

# Prints the body of the "## <heading>" section: everything up to the next level-1
# or level-2 heading outside a code fence, without surrounding blank lines or a
# trailing block of Markdown link reference definitions.
extract_section() {
  TARGET="$1" awk '
    function normalize(text) {
      sub(/^##[ \t]+/, "", text)
      sub(/^\[/, "", text)
      sub(/[] \t].*$/, "", text)
      sub(/^[vV]/, "", text)
      return text
    }
    BEGIN { target = ENVIRON["TARGET"]; sub(/^[vV]/, "", target); in_section = 0; fence = 0 }
    { sub(/\r$/, "") }
    /^(```|~~~)/ { if (in_section) print; fence = !fence; next }
    !fence && /^##?([ \t]|$)/ {
      if (in_section) exit
      if ($0 ~ /^##[ \t]/ && normalize($0) == target) { in_section = 1 }
      next
    }
    in_section { print }
  ' "$changelog_file" | awk '
    { lines[NR] = $0 }
    END {
      last = NR
      while (last > 0 && (lines[last] ~ /^[ \t]*$/ || lines[last] ~ /^\[[^]]+\]:[ \t]/)) last--
      first = 1
      while (first <= last && lines[first] ~ /^[ \t]*$/) first++
      for (i = first; i <= last; i++) print lines[i]
    }
  '
}

candidates=("$CHANGELOG_VERSION")
while IFS= read -r candidate; do
  candidate="${candidate#"${candidate%%[![:space:]]*}"}"
  candidate="${candidate%"${candidate##*[![:space:]]}"}"
  [[ -n "$candidate" ]] && candidates+=("$candidate")
done <<< "${CHANGELOG_FALLBACKS:-}"

found=false
heading=''
for candidate in "${candidates[@]}"; do
  notes=$(extract_section "$candidate")
  if [[ -n "${notes//[[:space:]]/}" ]]; then
    found=true
    heading="$candidate"
    break
  fi
  echo "No non-empty section for '$candidate' in $changelog_file."
done

if [[ "$found" != true ]]; then
  if [[ "$required" == true ]]; then
    echo "::error file=$changelog_file::No non-empty changelog section found for: ${candidates[*]}" >&2
    exit 1
  fi
  echo "::notice::No changelog section found for: ${candidates[*]}"
  {
    echo "found=false"
    echo "heading="
    echo "notes-file="
  } >> "$GITHUB_OUTPUT"
  exit 0
fi

mkdir -p "$(dirname "$output_file")"
printf '%s\n' "$notes" > "$output_file"
echo "Extracted the '$heading' section of $changelog_file to $output_file."

if [[ "$summary" == true && -n "${GITHUB_STEP_SUMMARY:-}" ]]; then
  {
    echo "## Changelog notes ($heading)"
    echo
    cat "$output_file"
  } >> "$GITHUB_STEP_SUMMARY"
fi

{
  echo "found=true"
  echo "heading=$heading"
  echo "notes-file=$output_file"
} >> "$GITHUB_OUTPUT"
