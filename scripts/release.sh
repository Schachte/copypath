#!/bin/sh
set -eu

# Commit, tag, and push a Copy Path release. Pushing the tag triggers the
# Release workflow on each remote (Gitea, GitHub), which builds the .dmg and
# publishes the release. Bump MARKETING_VERSION in project.yml before running.

cd "$(dirname "$0")/.."

version=$(awk -F'"' '/MARKETING_VERSION:/ {print $2}' project.yml)
: "${version:?could not read MARKETING_VERSION from project.yml}"
tag="v$version"

if git rev-parse -q --verify "refs/tags/$tag" >/dev/null; then
  echo "tag $tag already exists; bump MARKETING_VERSION in project.yml and commit first" >&2
  exit 1
fi

msg=
while getopts m: opt; do
  case $opt in
    m) msg=$OPTARG ;;
    *) exit 2 ;;
  esac
done
shift $((OPTIND - 1))

if [ -n "$(git status --porcelain)" ]; then
  [ -n "$msg" ] || { echo "uncommitted changes; pass -m \"message\" to commit them" >&2; exit 1; }
  git add -A
  git commit -m "$msg"
fi

./scripts/test.sh

git tag "$tag"

for r in $(git remote); do
  git push "$r" HEAD
  git push "$r" "$tag"
done

echo "Pushed $tag; the Release workflow will build and publish on each remote."
