# Breakdex-Haxe — Source of Truth

Breakdex rebuilt in Haxe on the Valoric substrate. This document is the thesis,
architecture, and roadmap; read it before authoring any artifact.
`DOCS/DECISIONS.md` tracks decision status — only the user promotes to `agreed`.

## Thesis

Breakdex (`~/Desktop/breakdex-flutter`, v1.4.0, ~91k Dart LOC, 30 screens, 26
tables) is a shipping, production-grade app: video-first move catalog, combos,
FSRS 2.0 spaced repetition, offline-first Appwrite sync, iCloud blob backup,
deep iOS native integration (AVFoundation, Photos, Vision ML).

It is the perfect **forcing corpus for Valoric** (`~/Desktop/valoric`): if the
Valoric substrate can carry Breakdex, it can carry real apps. This repo is that
proof, built as a real product — not a demo. Flutter is the incumbent; the goal
here is *newest-iOS-parity native feel*, which means treating Valoric's design
engine as extensible down to native iOS APIs (Metal rendering, typed FFI to
AVFoundation/Photos/Vision) rather than emulating Flutter's rasterizer.

## Two tracks

**Track A — this repo (`breakdex-haxe`).** The working app. Haxe 4.3
everywhere (Valoric D1). We do not wait for Valoric's IR to be able to
*represent* Breakdex (today it cannot: no media kind, no navigation, no
scrolling lists). Instead we build Breakdex as a Haxe application directly
against Valoric's **proven seams**:

- `kernel/canonical/` — byte-stable canonical JSON (adopted, not rewritten)
- ledger discipline — append-only typed events, state = fold(ledger)
- `ds/tokens.json` Face Law — tokens are the sole value source, lint-gated
- `ui/Backend.hx` DrawCmd seam — inert draw-command scene graph over a
  swappable backend (Canvas2D today; **Metal/iOS is the new backend this
  project forces into existence**)

**Track B — Valoric repo.** Every capability Breakdex needs that the substrate
lacks is recorded in `DOCS/VALORIC-DELTAS.md` and fed back to
`valoric/openspec/changes/` as proposals plus a `breakdex` corpus document.
Breakdex-haxe is Valoric's exposure: it shows exactly how powerful the
substrate is, and exactly where it must grow.

## Shared backend & wire schema (the universal layer)

The backend is **shared with breakdex-flutter, unchanged**. Both clients speak
to the same self-hosted Appwrite project and Dart server functions
(`sync-push`, `sync-pull`, `reviews-append`, …).

The contract is the **wire schema**, not Drift columns:

- Generic envelope on every synced record:
  `{ id, userId, updatedAt, clientOpId, payload(JSON) }`
- Entity payloads defined by the Flutter JSON codecs
  (`breakdex-flutter/lib/core/sync/codecs/`): moves, combos, comboMoves,
  decks, deckMoves, moveNoteEntries, comboNoteEntries, reviewEvents.
- Sync semantics: cursor-based pull, idempotent push via `clientOpId`,
  LWW by `updatedAt`, tombstones, never hard-delete local.
- **FSRS law:** clients push append-only review events and pull server-derived
  `fsrsCards`. A client never pushes card state.
- Blob layer is a separate contract (`AssetStorageProvider`): content-addressed
  by SHA-256, manifest-driven, 2-verified-copies guard.

Conformance is mechanical: golden fixtures are generated from the Flutter
codecs and replayed in Haxe tests — the Haxe codecs must produce byte-equal
canonical JSON. The Flutter app stays alive as the reference implementation
and cross-client sync partner (two clients, one account, one truth).

## Architecture (this repo)

```
schema/     wire contract: envelope + entity codecs + canonical JSON (M1)
domain/     pure logic: FSRS 2.0 scheduler, learning states, sort/filter,
            Machine<S,E> state machines ported from Dart sealed classes
            to Haxe enums (near 1:1)                                  (M2)
store/      local-first store: append-only op log + fold → projections;
            content-addressed asset manifest                          (M2)
face/       tokens.json (Breakdex design system as Face Law: 60/30/10
            blue #1F5EFF, state/rating semantics, Okabe–Ito alternates,
            4..64 space lattice, Fluid/Morph motion doctrine);
            DrawCmd UI over the Backend seam                          (M3)
backend/    render backends: Canvas2D (web workbench, dev loop),
            Metal + UIKit host (iOS, hxcpp + objc externs)            (M3/M5)
platform/   typed capability FFI mirroring breakdex-flutter's
            CapabilityRegistry: video export (AVFoundation), Photos
            album, iCloud blobs, Vision pose                          (M5)
sync/       SyncBackend interface (push/pull/subscribe) with
            AppwriteSyncBackend adapter; AssetStorageProvider with
            iCloud adapter                                            (M4)
```

Canon laws inherited from Valoric apply throughout: closed algebra
(discriminated unions, invalid states unrepresentable), option over sentinel,
exhaustive matching, canonical byte-stable serialization, event-sourced
mutation, cross-target byte parity (`--interp` / JS / C++).

## Roadmap (burst-sized milestones, gate-verified)

- **M0 foundation** — repo scaffold, build.hxml, cumulative `verify.sh`,
  tri-target smoke parity. *(change: `foundation`)*
- **M1 schema** — envelope + move/review-event codecs, canonical JSON adopted
  from Valoric, golden-fixture conformance vs Flutter codecs.
  *(change: `schema`)*
- **M2 domain** — FSRS 2.0 in pure Haxe, golden-tested against the Dart `fsrs`
  package outputs; learning-state machine; local op-log store.
- **M3 face** — Breakdex tokens.json + lint gate; DrawCmd rendering of the
  move library (list/gallery, category grid) on Canvas2D workbench.
- **M4 sync** — AppwriteSyncBackend against the self-hosted instance; two-client
  rehearsal with breakdex-flutter (push here, see it there, and back).
- **M5 ios** — Metal DrawCmd backend + UIKit host app via hxcpp; capability FFI
  for video import/trim/playback; the phone build.
- **M6 parity** — screen-by-screen checklist against
  `breakdex-flutter/e2e-screenshots/` (78 references); haptics, motion budget,
  native share sheet.

## Verification

`verify.sh` is cumulative and additive-only — gates are never removed. Every
gate prints what it did not prove. No success claims without a green gate run.
Cross-target parity (same bytes from `--interp`, JS, C++) is a standing gate
from M0 onward. [x] in tasks means verified-and-wired.
