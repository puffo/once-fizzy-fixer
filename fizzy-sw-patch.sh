#!/bin/bash
#
# Patches the Fizzy service worker to remove `fetchOptions: { mode: "cors" }`,
# which breaks inline image loading on self-hosted instances using S3-compatible
# storage (Hetzner, MinIO, etc.) where the redirect to the storage host is
# cross-origin and does not return CORS headers.
#
# See: https://github.com/basecamp/fizzy/blob/main/app/views/pwa/service_worker.js.erb
#
set -euo pipefail

CONTAINER=$(docker ps --format '{{.Names}}' | grep '^once-app-fizzy' | head -1 || true)

if [ -z "$CONTAINER" ]; then
  echo "No fizzy container found"
  exit 0
fi

if ! docker exec "$CONTAINER" grep -q 'fetchOptions: { mode: "cors" }' app/views/pwa/service_worker.js.erb 2>/dev/null; then
  echo "Service worker already patched or pattern not found in $CONTAINER"
  exit 0
fi

echo "Patching service worker in $CONTAINER"
docker exec "$CONTAINER" sed -i 's/fetchOptions: { mode: "cors" }/fetchOptions: {}/' app/views/pwa/service_worker.js.erb

echo "Restarting $CONTAINER to flush Rails view cache"
docker restart "$CONTAINER" > /dev/null

echo "Waiting for $CONTAINER to be healthy"
for i in {1..30}; do
  if docker exec "$CONTAINER" curl -sf http://localhost/up > /dev/null 2>&1; then
    echo "Container is healthy"
    break
  fi
  sleep 2
done

echo "Patch complete"
