#!/bin/sh
# Decides whether the commit just pushed to main has to be published.
# Reads the version from the VERSION file; publishes when no tag of that
# name exists yet. Writes "version" and "publish" to $GITHUB_OUTPUT.
set -eu

version="$(tr -d ' \t\r\n' < VERSION)"
if ! printf '%s' "$version" | grep -Eq '^[0-9]+\.[0-9]+\.[0-9]+(-(alpha|beta)[0-9]*)?$'; then
    echo "VERSION holds \"$version\": expected something like 1.6.2 or 1.6.2-beta1." >&2
    exit 1
fi

out="${GITHUB_OUTPUT:-/dev/stdout}"
echo "version=$version" >> "$out"

# The CurseForge project: its number is in the repository's settings
# (CF_PROJECT_ID), or in the .toc. Without one, nothing leaves this repository.
project="$(printf '%s' "${CF_PROJECT_ID:-}" | tr -d ' \t\r\n')"
if [ -z "$project" ]; then
    project="$(sed -n 's/^## X-Curse-Project-ID: *\([0-9][0-9]*\).*/\1/p' ./*.toc | head -n 1)"
fi
if [ -z "$project" ]; then
    echo "No CurseForge project number: nothing to publish."
    echo "publish=false" >> "$out"
    exit 0
fi

if git rev-parse -q --verify "refs/tags/$version" >/dev/null; then
    echo "Tag $version already exists: nothing to publish."
    echo "publish=false" >> "$out"
    exit 0
fi

# The release notes come from CHANGELOG.md: refuse to publish without them.
base="${version%%-*}"
pattern="^## $(printf '%s' "$base" | sed 's/\./\\./g')([^0-9.]|\$)"
if ! grep -Eq "$pattern" CHANGELOG.md; then
    echo "CHANGELOG.md has no \"## $base\" section: add it before publishing $version." >&2
    exit 1
fi

# Checked before anything is tagged: no half-done release.
if ! printf '%s' "$project" | grep -Eq '^[0-9]+$'; then
    echo "CF_PROJECT_ID must be the number of the CurseForge project, with digits only." >&2
    exit 1
fi
if [ "${HAS_CF_API_KEY:-true}" != "true" ]; then
    echo "The secret CF_API_KEY is missing: the file could not be sent to CurseForge." >&2
    exit 1
fi

echo "Version $version will be published."
echo "publish=true" >> "$out"
