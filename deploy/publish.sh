#!/usr/bin/env bash
# Puts the latest pushed commit live: push to GitHub first, then run this.
set -euo pipefail
HOST="${HOST:-root@159.223.88.219}"
KEY="${KEY:-$HOME/.ssh/id_ed25519_syahmilab}"
ssh -i "$KEY" -o IdentitiesOnly=yes "$HOST" 'git -C /var/www/birdtour pull --ff-only && git -C /var/www/birdtour log --oneline -1'
