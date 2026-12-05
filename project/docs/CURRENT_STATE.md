# Current State

Base version: `0.3.8`

Last verified historical baseline: 2026-10-06 — Project-owned static embed / dormant-PWA regression gate

2026-12-05 — APP-ICON-1 metadata implementation; new CI and public acceptance tracked in the owning Issue.

## Implemented

- Repository-local KiNoTch Base v0.3.8 and Project Overlay
- `web-app` Surface declaration
- Existing manifest connected for icon registration; service-worker artifact retained dormant
- Existing static HTML, CSS, JavaScript, and weather embed retained
- Project-owned static regression verification for active embed, approved local manifest and dormant-worker boundary
- The existing static scanner checks the literal `weatherwidget-io` class token and Tokyo forecast `href` on the same complete anchor start tag (#13 / PR #20); the separate forecast-URL assertion is no longer needed. This remains a bounded static regression check, not full DOM/namespace/entity or browser validation. The weather runtime remains unchanged.
- Existing Domain files remain at their original root paths; no bulk move was performed

## Default state

- `web-app`: `OVERRIDE` — existing static Web implementation is authoritative
- `pwa`: `OVERRIDE` — manifest is connected for icons; service worker remains inactive

## Known constraints

- PWA cache policy, browser behavior, and weather data handling remain Project-owned.
- The current HTML links the manifest but does not register the service worker; physical-device installability is not currently claimed.
- Approved SVG v1 is unchanged; the shared APP-ICON-1 generation adds the 180/192/512 PNGs and home-screen/manifest links.
- `knt verify` runs the Project-owned static contract test. It checks the current Tokyo weatherwidget embed and stylesheet while rejecting missing, wrong or duplicate manifest references and service-worker activation.
- The Base does not replace existing PWA assets with generated helpers.

## Next work

1. Preserve the existing static weather embed as the current Project override.
2. Keep the static contract check aligned with the active embed, static icon metadata and dormant-worker boundary.
3. Treat browser E2E or offline/service-worker activation as independent future work.
4. Consider further Default adoption only where it removes a real duplicate.

## Verification

- `knt doctor`
- `knt base-check`
- `knt verify`
- Project-owned negative regression fixtures for missing embed / missing, wrong or duplicate manifest / missing touch icon / service-worker activation
