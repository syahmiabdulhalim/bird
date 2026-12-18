#!/usr/bin/env bash
# Serves this repo as a static site at birdtour.syahmilab.my on the syahmilab
# droplet, next to syahmilab, checkgaji and gtrburger. Run once as root:
#   scp deploy/cohost-static.sh root@159.223.88.219:/root/ && ssh root@159.223.88.219 bash /root/cohost-static.sh
# It only adds /var/www/birdtour, one Nginx site, one header snippet and a
# certificate. If the new config fails `nginx -t`, the site is removed again.
# Safe to run again.
set -euo pipefail

DOMAIN="${DOMAIN:-birdtour.syahmilab.my}"
REPO="${REPO:-https://github.com/syahmiabdulhalim/bird.git}"
DIR=/var/www/birdtour
SITE=/etc/nginx/sites-available/birdtour

if [ -d "$DIR/.git" ]; then
    git -C "$DIR" pull --ff-only
else
    git clone --depth 1 "$REPO" "$DIR"
fi

cat > /etc/nginx/snippets/birdtour-headers.conf <<'HEADERS'
add_header X-Frame-Options "SAMEORIGIN" always;
add_header X-Content-Type-Options "nosniff" always;
add_header Referrer-Policy "strict-origin-when-cross-origin" always;
add_header Strict-Transport-Security "max-age=31536000" always;
add_header Content-Security-Policy "frame-ancestors 'self'; base-uri 'self'; object-src 'none'" always;
# Still a demo with placeholder contact details: keep it out of search results.
add_header X-Robots-Tag "noindex, nofollow" always;
HEADERS

# Only kept if certbot has not rewritten it yet, so a re-run does not drop HTTPS.
if ! grep -q "managed by Certbot" "$SITE" 2>/dev/null; then
cat > "$SITE" <<NGINX
server {
    listen 80;
    listen [::]:80;
    server_name ${DOMAIN};
    root ${DIR};
    index index.html;
    charset utf-8;
    include snippets/birdtour-headers.conf;

    gzip on;
    gzip_types text/css application/json image/svg+xml;

    # Serve only what the page uses; the repo's .git, deploy scripts and package files stay private.
    location = / { try_files /index.html =404; }
    location ~* ^/[A-Za-z0-9_-]+\\.(html|css|mp4|webp|jpe?g|png|svg|ico|woff2)\$ {
        expires 7d;
        include snippets/birdtour-headers.conf;
    }
    location = /tours-schema.json { expires 1h; include snippets/birdtour-headers.conf; }
    location / { return 404; }
}
NGINX
fi

ln -sf "$SITE" /etc/nginx/sites-enabled/birdtour
if ! nginx -t; then
    echo "nginx -t failed; removing the new site, nothing was reloaded." >&2
    rm -f /etc/nginx/sites-enabled/birdtour
    exit 1
fi
systemctl reload nginx

certbot --nginx -d "$DOMAIN" --redirect --non-interactive --agree-tos --keep-until-expiring
# The other sites listen on 443 with http2; without it here Nginx warns.
sed -i -E 's/listen (\[::\]:)?443 ssl( ipv6only=on)?;/listen \1443 ssl http2\2;/' "$SITE"
nginx -t && systemctl reload nginx
echo "Live: https://${DOMAIN}"
