#!/usr/bin/env bash
# Copies this directory's config to the VM and applies it. Run from your own machine:
#   bash deploy/install.sh [ssh-destination]
set -euo pipefail

host="${1:-ubuntu@jackpalaia.com}"
key="${DEPLOY_SSH_KEY:-$HOME/.ssh/oracle.key}"
here="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
ssh_opts=(-i "$key" -o IdentitiesOnly=yes)

ssh "${ssh_opts[@]}" "$host" 'rm -rf ~/website/.incoming && mkdir -p ~/website/.incoming'
scp "${ssh_opts[@]}" -q \
  "$here/compose.yaml" "$here/nginx/conf/nginx.conf" \
  "$here/cron/website-cert-renew" "$here/cron/website-data-backup" \
  "$host:website/.incoming/"

ssh "${ssh_opts[@]}" "$host" bash -s <<'REMOTE'
set -euo pipefail
cd ~/website

# Nothing is replaced unless the image the new compose file names can be pulled.
sudo -n docker pull -q jackpalaia/website:latest

stamp="$(date +%Y%m%d_%H%M%S)"
mkdir -p "backup/$stamp"
cp compose.yaml nginx/conf/nginx.conf "backup/$stamp/"

if [ ! -f .env ]; then
  (umask 077 && echo "CHORD_API_TOKEN=$(openssl rand -hex 24)" > .env)
  echo "created ~/website/.env with a new CHORD_API_TOKEN"
fi

# The app container runs as uid 10001.
sudo -n chown -R 10001:10001 data

cp .incoming/compose.yaml compose.yaml
cp .incoming/nginx.conf nginx/conf/nginx.conf
sudo -n install -m 644 -o root -g root .incoming/website-cert-renew .incoming/website-data-backup /etc/cron.d/
rm -rf .incoming

sudo -n docker compose config -q
sudo -n docker compose up -d --remove-orphans
sleep 5
# exec would otherwise read the rest of this script from stdin.
sudo -n docker compose exec -T nginx nginx -t </dev/null
sudo -n docker compose ps -a
sudo -n docker compose logs --tail 5 app
REMOTE
