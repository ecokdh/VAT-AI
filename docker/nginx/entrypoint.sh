#!/bin/sh
set -eu

export DOMAIN_NAME="${DOMAIN_NAME:-_}"
CERT="/etc/letsencrypt/live/${DOMAIN_NAME}/fullchain.pem"

if [ "$DOMAIN_NAME" != "_" ] && [ -f "$CERT" ]; then
  TEMPLATE="/etc/nginx/vat-ai/https.conf.template"
else
  TEMPLATE="/etc/nginx/vat-ai/http.conf.template"
fi

envsubst '${DOMAIN_NAME}' < "$TEMPLATE" > /etc/nginx/conf.d/default.conf
exec nginx -g 'daemon off;'
