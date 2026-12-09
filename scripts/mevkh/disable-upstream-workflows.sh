#!/usr/bin/env bash
# Turn off upstream Ghost's own GitHub Actions workflows in the sithamet/Ghost fork.
# They are built for TryGhost/Ghost (releases, Docker images, stale bots) and only
# fail or waste minutes here. Leaves our mevkh-*.yml workflows on. Re-run after updating
# from upstream: new upstream workflows start out enabled.
set -euo pipefail
REPO=${REPO:-sithamet/Ghost}
gh workflow list --repo "$REPO" --all --json id,path,state \
  --jq '.[] | select(.path | startswith(".github/workflows/mevkh-") | not) | select(.state == "active") | "\(.id) \(.path)"' |
while read -r id wf; do
  gh workflow disable "$id" --repo "$REPO" && echo "disabled $wf"
done
gh workflow list --repo "$REPO" --all
