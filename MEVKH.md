# mevkh fork of Ghost

This is the Ghost fork behind https://mevkh.com. Branch `mevkh` is upstream
Ghost (a release tag) plus a small set of our own commits; `main` mirrors
TryGhost/Ghost `main` and gets no commits of its own.

What `mevkh` adds:

| Path                                          | What it is                                                                |
| --------------------------------------------- | ------------------------------------------------------------------------- |
| `.github/workflows/mevkh-deploy.yml`          | Builds the release tarball on push; **Run workflow** also deploys it      |
| `.github/workflows/mevkh-uptime.yml`          | Checks mevkh.com every 10 min; opens/closes a `downtime` issue            |
| `deploy/mevkh/`                               | Server side: install script, rollback script, systemd unit                |
| `scripts/mevkh/link-theme.sh`                 | Links the theme (private repo) into `ghost/content/themes/` for local dev |
| `scripts/mevkh/disable-upstream-workflows.sh` | Keeps upstream's CI workflows off in this fork                            |
| `compose.dev.mevkh-redis.yaml`                | Optional: dev Redis on port 6389 when 6379 is already taken               |

The theme, the operations guide and the server notes live in the private
`sithamet/mevkh_com` repo. Start there.

## Updating to a new Ghost release

```bash
git fetch upstream --tags
git checkout mevkh
git rebase --onto vX.Y.Z <previous-tag> mevkh   # e.g. --onto v6.90.0 v6.82.0
pnpm install && pnpm dev                        # check it locally
git push --force-with-lease origin mevkh        # builds in CI
gh workflow run mevkh-deploy.yml --repo sithamet/Ghost --ref mevkh   # deploys
bash scripts/mevkh/disable-upstream-workflows.sh
```

Base `mevkh` on release tags, not on `main`: upstream `main` moves daily and
is not what they ship.
