# Project Specification

Status: active — first repository-local Base adoption

## Purpose

`weather-widget` is currently a static weather Web embed. The active browser UI
is the existing `weatherwidget.io` integration in `index.html`.

APP-ICON-1 (user request 2026-12-05, devflow #1303) registers the existing icon and manifest for home-screen use. The checked-in `service-worker.js` remains dormant; installability on a physical device and offline behavior are not claimed.

## Acceptance

1. Existing static Web weather behavior remains unchanged.
2. `knt doctor` validates the local Project Overlay and Base.
3. `knt base-check` detects changes to common Base files.
4. The approved static icon and local manifest are registered; the service worker remains dormant.
5. No Domain file is moved merely to satisfy the Base structure.

## Ownership boundary

- Active weather UI and weather-data embed behavior remain in the existing
  repository root.
- Manifest and service worker remain Project-owned; static icon registration does not enable the service worker or claim offline behavior.
- KiNoTch Base files and repository operations live under `.kinotch/`.
- The Project Manifest, contracts, and adoption state live under `project/`.
- PWA Default helpers are not generated merely because the manifest is connected.

## Commands

This static repository has no Project-owned setup, build, or deploy command.
`knt verify` runs a Project-owned static contract test that checks the accepted
weather embed, approved icon metadata and dormant-worker boundary without browser automation.

## Constraints

- The Base does not impose a framework, generated PWA asset, cache policy, or
  weather data contract on this Project.
- Home-screen icon registration is explicitly approved and uses the shared APP-ICON-1 contract. Service-worker registration and offline behavior remain separate future work.
- The static verification gate does not establish actual browser installability.
- Existing active static Web behavior remains authoritative until such work is
  explicitly specified and verified.
