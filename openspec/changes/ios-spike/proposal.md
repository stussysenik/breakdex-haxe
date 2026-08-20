# iOS spike (M5-lite)

## Why

The roadmap schedules the phone build last (M5), behind domain, face and sync.
That ordering puts the project's single largest unknown — that Haxe reaches an
iOS simulator at all — after three milestones of work that assume it does. The
assumption is not free: hxcpp 4.3.2 (the current release) **cannot build an
arm64 iOS-simulator slice out of the box**. `toolchain/iphonesim-toolchain.xml`
emits `-arch i386` / `-arch x86_64` and has no `HXCPP_ARM64` branch, while the
device toolchain (`iphoneos-toolchain.xml`) and even
`watchsimulator-toolchain.xml` do. Every simulator on an Apple Silicon host is
arm64, so the one target this project needs is the one hxcpp omits.

This change proves the pipe end to end — Haxe → hxcpp → fat static library with
an arm64 simulator slice → UIKit host → a running app drawing a frame — and
pins the recipe behind a gate, so M2/M3/M4 build on a verified foundation
rather than a hope. It is deliberately a spike: it renders one hardcoded frame
and delivers no product surface.

## What Changes

- `src/breakdex/ios/Spike.hx` — an entry point carrying the toolchain fix as
  `@:buildXml`, appending `-arch arm64` to the iPhoneSim compiler. Verified:
  hxcpp's `createCompiler(el, mCompiler)` *extends* the existing compiler, so a
  later `<compiler id="iPhoneSim">` accumulates flags rather than replacing the
  sysroot and version-min the toolchain already set.
- `-D NO_PRECOMPILED_HEADERS` in the iOS build line. Two `-arch` flags produce a
  universal object for `-c` (verified), but clang refuses precompiled-header
  output with multiple architectures; this is hxcpp's own documented `unless=`
  escape hatch, not a patch.
- A minimal frame algebra sufficient for the spike (`DRect` / `DText` over
  integer geometry), serialized through the already-proven
  `breakdex.canonical` emitter. The frame is hardcoded; nothing derives it.
- `host/ios/` — a small UIKit application target: a static `main` that calls
  `hxRunLibrary()` per hxcpp's static-link embedding contract, one `UIView`
  whose `drawRect:` walks the decoded frame, and an `os_log` of the frame's
  canonical bytes.
- `verify.sh` gains **gate 6**: the iOS build runs and the resulting archive
  contains an arm64 slice (`lipo -info`). No simulator required, so the
  cumulative gate stays runnable everywhere.
- `verify_ios.sh` (new, explicit, not part of `verify.sh`): boots a simulator
  via flowdeck, installs and launches the host, and byte-compares the frame it
  logs against the `--interp` output. Requires a simulator, so it is opt-in —
  gate 6 prints that it does not prove the slice *runs*.

## Non-goals

- **No Metal backend.** D4's Metal + UIKit backend is M5 proper; the spike's
  `drawRect:` is CoreGraphics and is a throwaway proof surface, not a backend.
  The Metal rendering path remains unproven after this change, and the spike
  says so.
- **No Face Law.** Tokens are M3 (D6); the spike's colours are literals inside
  the host, deliberately not a `tokens.json`, so this change cannot
  accidentally become the design system's origin.
- No device build (`iphoneos`), no code signing, no capability FFI, no
  navigation, scrolling, or product screen.
- No change to `build.hxml`'s existing three targets and no change to gates 0-5.

## Decision dependencies

- D1 (Haxe everywhere; Objective-C admitted only at the iOS platform boundary —
  this change is exactly that boundary), D4 (rendering goes through a DrawCmd
  seam; the spike honours the *shape* while explicitly deferring the Metal
  backend) — both proposed, uncontested.
- Requires changes `foundation` and `schema` implemented; consumes
  `breakdex.canonical` for the frame bytes.
- Surfaces an hxcpp substrate gap that Valoric will hit identically on any iOS
  target; recorded in DOCS/VALORIC-DELTAS.md rather than solved upstream here.
