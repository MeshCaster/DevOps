#!/usr/bin/env bash
# Create the env files and data directory that the Meshcaster.Gza containers are deployed with.
#
# Run this ON the CONTABO host, once, before the first deploy. deploy-container.yml
# passes these to `docker run --env-file`, so they must exist or the run aborts.
#
#   ./bootstrap-env.sh                 # domain defaults to gza.in-vent.online
#   ./bootstrap-env.sh gza.example.com
#
# Generates GZA_ADMIN_KEY (shared by gza-api and gza-admin) and the admin site's basic-auth
# password (user "admin"). Neither is printed: read ADMIN_PASSWORD from
# /opt/meshcaster/gza-admin.env on the server when you need it.
#
# Existing files are left alone, so re-running never rotates secrets by accident.
# Delete a file first to regenerate it (rotate the key in BOTH files together).
#
# SMTP is left empty: onboarding emails then go to the admin Outbox instead of being sent.
# Fill in Smtp__Host/User/Password in gza-api.env and redeploy gza-api to send real mail.

set -euo pipefail

DOMAIN="${1:-gza.in-vent.online}"
ENV_DIR=/opt/meshcaster
DATA_DIR=/var/www/gza/data   # SQLite lives here (mounted at /data in gza-api)

die() { echo "error: $*" >&2; exit 1; }
command -v openssl >/dev/null || die "openssl not found"

mkdir -p "$ENV_DIR" "$DATA_DIR"
umask 077   # the files hold the admin key and password

API_ENV="$ENV_DIR/gza-api.env"
ADMIN_ENV="$ENV_DIR/gza-admin.env"

if [ -e "$API_ENV" ] || [ -e "$ADMIN_ENV" ]; then
  [ -e "$API_ENV" ] && [ -e "$ADMIN_ENV" ] \
    || die "only one of $API_ENV / $ADMIN_ENV exists; the admin key must match in both. Remove the other and re-run."
  echo "env files already exist; leaving them unchanged:"
  echo "  $API_ENV"
  echo "  $ADMIN_ENV"
  exit 0
fi

ADMIN_KEY="$(openssl rand -hex 48)"
ADMIN_PASSWORD="$(openssl rand -base64 24 | tr -d '/+=' | cut -c1-24)"

cat > "$API_ENV" <<ENV
Gza__InstructorAppUrl=https://instructor.$DOMAIN
Gza__AdminKey=$ADMIN_KEY
Gza__CorsOrigins=https://$DOMAIN,https://instructor.$DOMAIN,https://admin.$DOMAIN
Gza__ShowLinkWithoutSmtp=false
Smtp__Host=
Smtp__Port=587
Smtp__User=
Smtp__Password=
Smtp__From=no-reply@$DOMAIN
ENV

cat > "$ADMIN_ENV" <<ENV
GZA_ADMIN_KEY=$ADMIN_KEY
ADMIN_PASSWORD=$ADMIN_PASSWORD
ENV

chmod 600 "$API_ENV" "$ADMIN_ENV"

echo
echo "wrote (mode 600):"
echo "  $API_ENV"
echo "  $ADMIN_ENV   (ADMIN_PASSWORD for the admin site, user 'admin')"
echo "data dir: $DATA_DIR"
echo
echo "Run the Deploy workflow in MeshCaster/Meshcaster.Gza."
