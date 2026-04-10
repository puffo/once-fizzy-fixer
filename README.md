# once-fizzy-fixer

A small patching service for [Fizzy](https://github.com/basecamp/fizzy) deployed via [Once](https://github.com/basecamp/once), to work around a service worker bug that breaks inline image loading on self-hosted instances using S3-compatible storage.

## The problem

Fizzy's service worker fetches Active Storage URLs with `fetchOptions: { mode: "cors" }` so it can enforce `maxEntrySize` when caching. This works on 37signals' SaaS infrastructure where their load balancer injects `Access-Control-Allow-Origin` headers on the 302 redirect responses.

On self-hosted Once instances using S3-compatible storage (Hetzner, MinIO, Backblaze, etc.), the redirect goes to a different origin that doesn't return CORS headers. The browser treats this as an opaque redirect, and the service worker's `respondWith` fails with `"Returned response is null"`. Inline images in comments and cards fail to load.

Clicking the image to download it still works (different code path that doesn't go through the service worker).

## What this does

Installs a systemd service that watches Docker events for Fizzy container starts and patches `app/views/pwa/service_worker.js.erb` to remove the `mode: "cors"` option, then restarts the Fizzy container to flush Rails' view cache. Only the Fizzy container is restarted — other Once-managed apps (Campfire, Writebook, etc.) are not affected.

The patch is re-applied automatically whenever Once updates Fizzy, since the patched file lives inside the ephemeral container and is lost on each update.

## Install

The quick way:

```bash
curl -fsSL https://raw.githubusercontent.com/puffo/once-fizzy-fixer/main/install.sh | sudo bash
```

The safer way (recommended) — download, inspect, then run:

```bash
curl -fsSL -o install.sh https://raw.githubusercontent.com/puffo/once-fizzy-fixer/main/install.sh
less install.sh
sudo bash install.sh
```

You should also inspect [`fizzy-sw-patch.sh`](./fizzy-sw-patch.sh) and [`fizzy-sw-watcher.service`](./fizzy-sw-watcher.service) before running, since the installer downloads them at runtime.

## Uninstall

```bash
curl -fsSL https://raw.githubusercontent.com/puffo/once-fizzy-fixer/main/install.sh | sudo bash -s uninstall
```

Note: uninstall stops the watcher and removes the installed files, but the currently running Fizzy container remains patched until its next update.

## Verify

```bash
sudo systemctl status fizzy-sw-watcher.service
sudo journalctl -u fizzy-sw-watcher.service -f
```

## Caveats

- Removes `maxEntrySize` enforcement for storage caching — variants larger than 2MB will still be cached. Not a big deal for a small instance.
- Requires a ~20 second Fizzy container restart on each Once update to flush the Rails view cache. Campfire and Writebook are unaffected.
- This is a workaround. Track the upstream issue at [basecamp/fizzy discussions](https://github.com/basecamp/fizzy/discussions) and remove this once the team ships a proper fix.

## License

MIT
