# Current State

Base version: `0.3.8`

Last verified: 2026-10-06 — Project-owned static embed / dormant-PWA regression gate

## Implemented

- Repository-local KiNoTch Base v0.3.8 and Project Overlay
- `web-app` Surface declaration
- Existing PWA manifest and service-worker artifacts retained
- Existing static HTML, CSS, JavaScript, and weather embed retained
- Project-owned static regression verification for the active embed / dormant-PWA boundary
- The existing static scanner checks the literal `weatherwidget-io` class token and Tokyo forecast `href` on the same complete anchor start tag (#13 / PR #20); the separate forecast-URL assertion is no longer needed. This remains a bounded static regression check, not full DOM/namespace/entity or browser validation. No runtime/PWA activation change.
- Existing Domain files remain at their original root paths; no bulk move was performed

## Default state

- `web-app`: `OVERRIDE` — existing static Web implementation is authoritative
- `pwa`: `OVERRIDE` — checked-in manifest/service-worker artifacts remain Project-owned, but the current HTML does not activate them

## Known constraints

- PWA cache policy, browser behavior, and weather data handling remain Project-owned.
- The current HTML does not link the manifest or register the service worker, so installability is not currently claimed.
- Approved app icon v1 at `icon.svg` is referenced by the active HTML favicon. PWA activation remains deferred; no manifest or service-worker registration is added.
- `knt verify` runs the Project-owned static contract test. It checks the current Tokyo weatherwidget embed and stylesheet while rejecting accidental manifest/service-worker activation.
- The Base does not replace existing PWA assets with generated helpers.

## Next work

1. Preserve the existing static weather embed as the current Project override.
2. Keep the static contract check aligned with the active embed and dormant-PWA acceptance boundary.
3. Treat browser E2E or PWA activation as explicit future work rather than maintenance inference.
4. Consider further Default adoption only where it removes a real duplicate.

## Verification

- `knt doctor`
- `knt base-check`
- `knt verify`
- Project-owned negative regression fixtures for missing embed / manifest activation / service-worker activation
