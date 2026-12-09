#!/usr/bin/env bash
# Switch mevkh.com back to an earlier installed release.
#
#   bash rollback.sh            # the newest release before the current one
#   bash rollback.sh <name>     # a specific folder under releases/
#
# Ghost migrates the database on boot and does not migrate back. Going back
# across a Ghost version usually still works (migrations add, rarely remove),
# but if the old release fails to start, restore the dump taken before the
# deploy: gunzip -c backups/pre-<name>.sql.gz | sudo mysql ghost_prod
set -euo pipefail

GHOST_ROOT=${GHOST_ROOT:-/home/ghost/ghost}
CURRENT=$(readlink -f "$GHOST_ROOT/current")

if [ -n "${1:-}" ]; then
  TARGET="$GHOST_ROOT/releases/$1"
else
  TARGET=$(ls -1dt "$GHOST_ROOT"/releases/*/ | sed 's#/$##' | grep -v -x "$CURRENT" | head -1)
fi
[ -d "$TARGET" ] || { echo "No such release: $TARGET" >&2; ls -1 "$GHOST_ROOT/releases" >&2; exit 1; }

echo "current:  $CURRENT"
echo "rollback: $TARGET"
ln -sfn "$TARGET" "$GHOST_ROOT/current.new"
mv -T "$GHOST_ROOT/current.new" "$GHOST_ROOT/current"
sudo systemctl restart ghost
sleep 15
systemctl is-active ghost
curl -s -o /dev/null -w 'site: %{http_code}\n' -H 'X-Forwarded-Proto: https' http://127.0.0.1:2368/
