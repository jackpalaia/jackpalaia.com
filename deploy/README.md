# Server setup

The site runs on one Oracle Cloud VM (`ubuntu@jackpalaia.com`) as a Docker Compose project in `~/website`. This directory is the source of truth for that project's config; `bash deploy/install.sh` copies it to the VM and applies it.

## What runs

| Service | Image | Role |
| --- | --- | --- |
| `app` | `jackpalaia/website:latest` | Rust backend serving the static frontend and the chord trainer API on port 3000 |
| `nginx` | `nginx:1.31-alpine` | TLS termination and proxy to `app` |
| `certbot` | `certbot/certbot` | Run on demand to issue or renew the certificate |
| `watchtower` | `containrrr/watchtower` | Pulls a new `app` image within a minute of it being pushed |

## Deploying

A push to `main` builds the image, smoke-tests it in CI and pushes it to Docker Hub as `latest` and as the commit SHA. Watchtower then replaces the `app` container. Only `app` is labelled for Watchtower; nginx changes version when `compose.yaml` does.

Watchtower does not replace a container that is crash-looping. To recover by hand, or to roll back to an earlier commit's image:

```sh
cd ~/website
sudo docker compose pull app && sudo docker compose up -d app
# roll back: set the image tag in compose.yaml to an earlier commit SHA, then
sudo docker compose up -d app
```

## Files on the VM that are not in git

- `~/website/.env` holds `CHORD_API_TOKEN`, the key the chord trainer needs to save scores to the server. `install.sh` creates it once. Enter the same value under "Server key" on the chords page.
- `~/website/data` holds the saved scores and chord selection. It must be owned by uid 10001, the user the app runs as.
- `~/website/certbot` holds the Let's Encrypt account and certificates.

## Certificate

One certificate, `jackpalaia.com`, covers `jackpalaia.com` and `www.jackpalaia.com`. `/etc/cron.d/website-cert-renew` renews it weekly and reloads nginx; output goes to `/var/log/website-cert-renew.log`. To renew by hand:

```sh
cd ~/website
sudo docker compose run --rm certbot renew
sudo docker compose exec nginx nginx -s reload
```

Run without a terminal (cron, or `ssh host 'command'`), `certbot renew` waits a random time of up to eight minutes before it starts.

## Backups

`/etc/cron.d/website-data-backup` writes a daily archive of `~/website/data` to `~/backups` and keeps 30 days. The archives stay on the VM, so they protect against a bad write, not against losing the VM.
