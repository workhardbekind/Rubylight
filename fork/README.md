# workhardbekind/Rubylight: a modified fork

This is a fork of [Rubylight](https://github.com/RamazanKara/Rubylight) by **RamazanKara**
(formerly Butterpollo), licensed GPL-3.0-only. All credit for Rubylight goes to its author and to
the projects named in [NOTICE](../NOTICE). This fork keeps those notices and the same license.

## What this fork changes

Modified on 2026-12-11:

- **Video in a Tesla browser while driving.** A Tesla's browser stops showing `<video>` elements
  once the car is in gear, though it keeps decoding them, so the web player froze on its first
  frame. The web player, console stream page and guest page now draw the stream's video track onto
  a canvas laid over the video (`MediaStreamTrackProcessor`, with a per-frame copy as the
  fallback). It turns on by itself in a car browser (touch screen on desktop Linux, or "Tesla" in
  the user agent) and can be forced per device with `?canvas=on`, `?canvas=off` or
  `?canvas=auto` on the page address.
  - New: `rust/web/src/lib/webrtc/canvas-mirror.ts`, `rust/web/CanvasMirror.test.mjs`
  - Changed: `rust/web/src/play/Play.svelte`, `rust/web/src/pages/Stream.svelte`,
    `rust/web/src/guest/Guest.svelte` (one import and `use:canvasMirror` on the video)

## Staying current with upstream

`main` is upstream `main` with this fork's commits on top. [`sync-upstream.ps1`](sync-upstream.ps1)
runs every day: it fetches upstream and its release tags, replays the fork's commits, runs the web
checks, and force-pushes `main`. If the replay conflicts or a check fails, it pushes nothing and
opens an issue titled "Upstream sync needs attention" here.

The sync runs on Dave's PC as the scheduled task "Rubylight fork upstream sync" (daily, 5 AM), not
in GitHub Actions: GitHub keeps a fork's workflows off until they are enabled, so upstream's CI and
release workflows don't run here.
