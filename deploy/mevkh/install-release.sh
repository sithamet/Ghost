#!/usr/bin/env bash
# Install a Ghost release tarball on the mevkh.com server and switch to it.
#
#   bash install-release.sh <tarball> <release-name>
#
# Runs as the `ghost` user (it uses sudo for mysqldump and systemctl).
# Called by .github/workflows/mevkh-deploy.yml; safe to run by hand too.
#
# Server layout (same idea as Ghost-CLI):
#   /home/ghost/ghost/config.production.json   Ghost reads config from its working dir
#   /home/ghost/ghost/content/                 images, themes, settings — never replaced
#   /home/ghost/ghost/releases/<name>/         one folder per installed release
#   /home/ghost/ghost/current -> releases/<name>
#   /home/ghost/ghost/backups/                 DB dump taken before every deploy
#
# Rollback: bash ~/ghost/rollback.sh (switches `current` back to the previous release).
# Ghost migrates the database on boot, so a rollback across migrations may also
# need the pre-deploy dump from backups/.
set -euo pipefail

TARBALL=${1:?usage: install-release.sh <tarball> <release-name>}
NAME=${2:?usage: install-release.sh <tarball> <release-name>}
GHOST_ROOT=${GHOST_ROOT:-/home/ghost/ghost}
KEEP_RELEASES=${KEEP_RELEASES:-3}
KEEP_DUMPS=${KEEP_DUMPS:-5}
REL="$GHOST_ROOT/releases/$NAME"

export CI=true
export pnpm_config_enable_global_virtual_store=false

log() { printf '\n==> %s\n' "$*"; }

[ -f "$GHOST_ROOT/config.production.json" ] || { echo "No $GHOST_ROOT/config.production.json — is the server set up?" >&2; exit 1; }
[ -d "$GHOST_ROOT/content" ] || { echo "No $GHOST_ROOT/content" >&2; exit 1; }

# Keep the operating scripts next to the releases: ~/ghost/rollback.sh etc.
HERE=$(cd "$(dirname "$0")" && pwd)
for script in install-release.sh rollback.sh; do
  if [ -f "$HERE/$script" ] && [ "$HERE" != "$GHOST_ROOT" ]; then
    install -m 755 "$HERE/$script" "$GHOST_ROOT/$script"
  fi
done

log "Unpacking $NAME"
rm -rf "$REL"
mkdir -p "$REL"
tar -xzf "$TARBALL" -C "$REL"

log "Installing production dependencies"
cd "$REL"
pnpm install --prod --frozen-lockfile --no-runtime

log "Updating default themes (casper, source)"
for theme in casper source; do
  if [ -d "$REL/content/themes/$theme" ]; then
    mkdir -p "$GHOST_ROOT/content/themes/$theme"
    rsync -a --delete "$REL/content/themes/$theme/" "$GHOST_ROOT/content/themes/$theme/"
  fi
done

log "Backing up the database"
mkdir -p "$GHOST_ROOT/backups"
DB_NAME=$(node -p "require('$GHOST_ROOT/config.production.json').database.connection.database")
sudo mysqldump --single-transaction --quick "$DB_NAME" | gzip > "$GHOST_ROOT/backups/pre-$NAME.sql.gz"
ls -t "$GHOST_ROOT"/backups/pre-*.sql.gz | tail -n +$((KEEP_DUMPS + 1)) | xargs -r rm -f

PREVIOUS=$(readlink -f "$GHOST_ROOT/current" 2>/dev/null || true)

log "Switching current -> releases/$NAME"
ln -sfn "$REL" "$GHOST_ROOT/current.new"
mv -T "$GHOST_ROOT/current.new" "$GHOST_ROOT/current"

log "Restarting Ghost (migrations run on boot)"
sudo systemctl restart ghost

healthy=no
for i in $(seq 1 60); do
  sleep 3
  code=$(curl -s -o /dev/null -w '%{http_code}' -H 'X-Forwarded-Proto: https' http://127.0.0.1:2368/ghost/api/admin/site/ || true)
  if [ "$code" = 200 ]; then healthy=yes; break; fi
done

if [ "$healthy" != yes ]; then
  echo "Ghost did not come up on $NAME. Last log lines:" >&2
  sudo journalctl -u ghost -n 40 --no-pager >&2 || true
  if [ -n "$PREVIOUS" ] && [ -d "$PREVIOUS" ] && [ "$PREVIOUS" != "$REL" ]; then
    echo "Rolling back to $PREVIOUS" >&2
    ln -sfn "$PREVIOUS" "$GHOST_ROOT/current.new"
    mv -T "$GHOST_ROOT/current.new" "$GHOST_ROOT/current"
    sudo systemctl restart ghost
    echo "Rolled back. If the new release ran migrations, check the site; the dump is backups/pre-$NAME.sql.gz" >&2
  fi
  exit 1
fi
echo "Ghost is up on $NAME after $((i * 3))s"

log "Pruning old releases (keeping $KEEP_RELEASES)"
CURRENT=$(readlink -f "$GHOST_ROOT/current")
ls -1dt "$GHOST_ROOT"/releases/*/ | sed 's#/$##' | tail -n +$((KEEP_RELEASES + 1)) | while read -r old; do
  [ "$old" = "$CURRENT" ] || rm -rf "$old"
done
rm -f "$TARBALL"
ls -1 "$GHOST_ROOT/releases"
