#!/bin/sh
# Decides whether the commit just pushed to main has to be published.
# Reads the version from the VERSION file; publishes when no tag of that
# name exists yet. Writes "version" and "publish" to $GITHUB_OUTPUT.
set -eu

version="$(tr -d ' \t\r\n' < VERSION)"
if ! printf '%s' "$version" | grep -Eq '^[0-9]+\.[0-9]+\.[0-9]+(-(alpha|beta)[0-9]*)?$'; then
    echo "VERSION holds \"$version\": expected something like 0.3.0 or 0.3.0-beta1." >&2
    exit 1
fi

out="${GITHUB_OUTPUT:-/dev/stdout}"
echo "version=$version" >> "$out"

# Not on CurseForge yet: nothing leaves this repository.
if ! grep -Eq '^## X-Curse-Project-ID: *[0-9]+' ./*.toc; then
    echo "No X-Curse-Project-ID in the .toc: nothing to publish."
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

echo "Version $version will be published."
echo "publish=true" >> "$out"
