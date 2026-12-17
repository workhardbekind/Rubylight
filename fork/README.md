# workhardbekind/Rubylight: a modified fork

This is a fork of [Rubylight](https://github.com/RamazanKara/Rubylight) by **RamazanKara**
(formerly Butterpollo), licensed GPL-3.0-only. All credit for Rubylight goes to its author and to
the projects named in [NOTICE](../NOTICE). This fork keeps those notices and the same license.

## What this fork changes

One change, in the web pages only. Added on 2026-12-11 and modified on 2026-12-15:

- **Video in a Tesla browser while the car is in gear.** A Tesla's browser stops showing `<video>`
  elements once the car is in gear, though it keeps decoding them, so the web player held its
  first frame or went black. The play page, the console's Stream page and the guest page draw the
  stream's video track onto a canvas laid over the video (`MediaStreamTrackProcessor`, with a copy
  of the video element per animation frame as the fallback).
  - **When it is on.** By itself for a `Tesla` or `QtCarBrowser` user agent, and for desktop Linux
    (not Android or ChromeOS) whose only pointer is a touch screen: touch points, and no mouse or
    trackpad. A Linux laptop with a touch screen is left alone. `?canvas=on`, `?canvas=off` or
    `?canvas=auto` on the page's address chooses per device and is remembered there.
  - **2026-12-15.** The mirror finds a new video track from the video element's own events
    instead of a timer, and the rule above replaced "any touch screen on desktop Linux".
  - New: `rust/web/src/lib/webrtc/canvas-mirror.ts`, `rust/web/CanvasMirror.test.mjs`
  - Changed: `rust/web/src/play/Play.svelte`, `rust/web/src/pages/Stream.svelte`,
    `rust/web/src/guest/Guest.svelte` (one import and `use:canvasMirror` on the video)

This is for passengers: the driver should not watch a screen while driving.

The change is proposed upstream as
[RamazanKara/Rubylight#298](https://github.com/RamazanKara/Rubylight/pull/298), open as of
2026-12-17. If it is merged, this fork has nothing of its own left in the web pages.

As of 2026-12-17 this source version has been run in headless Edge against the fake host in
`rust/web/scripts/fake-stream.cjs`, not yet confirmed in a car. An earlier form of the same
approach, a script added to the release build's pages, has run in a Tesla.

## Branches

- `main`: upstream `main` with this fork's commits on top (the change above, this folder).
- `feat/car-browser-canvas`: the branch behind the upstream pull request. The change and its
  docs on upstream `main`, without this folder.
- `pr-298-assets`: screenshots linked from the pull request. Not code.

## Staying current with upstream

[`sync-upstream.ps1`](sync-upstream.ps1) runs every day at 5 AM as the scheduled task "Rubylight
fork upstream sync" on Dave's PC. It fetches upstream `main`, rebases this fork's commits onto it,
checks the result, and force-pushes `main` (with lease). `main` is rebased, so its history is
rewritten whenever upstream moves. It also pushes upstream's tags here, but only
while this fork's "Rubylight Windows" workflow is turned off, as it is since 2026-12-17: that is
the one workflow a tag starts, and a release tag would start upstream's release jobs in this fork.

The checks are `npm ci`, `npm run check` and the whole web test suite (`node --test "*.test.mjs"`),
none of the Rust stages.

If the rebase conflicts or a check fails, it pushes nothing, writes the reason to
`.git/fork-sync.log` in that clone, and opens an issue titled "Upstream sync needs attention" here
(or adds a comment to the one already open).

## GitHub Actions on this fork

Actions are enabled here as of 2026-12-17, so upstream's workflows run in this fork on pushes to
`main` that touch their paths, the daily sync included. They are upstream's checks running on a
copy, not this fork's own CI:

- The "Rubylight Windows" workflow is turned off here. It holds upstream's release jobs, which a
  tag would start, and its packaging job cannot pass in a fork with no releases. Its lint, test
  and web-check jobs are off with it; the daily sync runs the web checks on Dave's PC instead.
- The other workflows (developer checks, the Nightjar client builds) run as they do upstream.
- This fork publishes no releases or builds. Get Rubylight from
  [upstream's releases](https://github.com/RamazanKara/Rubylight/releases).