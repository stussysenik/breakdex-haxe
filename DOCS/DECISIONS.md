# Decisions

Status: `proposed` → `agreed` (user-promoted only) → `superseded`.
A change may not proceed to spec while a dependency is `contested`.

- **D1 — Haxe for everything.** `proposed` 2026-07-28. One language to every
  target (--interp / JS / C++), no FFI seam between domain and face;
  Objective-C admitted only at the iOS platform boundary. Inherits Valoric D1
  (agreed there 2026-07-26).
- **D2 — Wire schema is the shared contract.** `proposed` 2026-07-28. The
  Appwrite envelope `{id, userId, updatedAt, clientOpId, payload}` plus the
  Flutter codec payloads (`breakdex-flutter/lib/core/sync/codecs/`) are the
  interoperability contract. Haxe codecs must round-trip golden fixtures
  byte-equal in canonical form. Drift columns are NOT the contract.
- **D3 — Review events are append-only; FSRS cards are server-derived.**
  `proposed` 2026-07-28. Clients push `reviewEvents`, pull `fsrsCards`,
  never push card state. Mirrors the shipped backend law.
- **D4 — Rendering goes through the DrawCmd Backend seam.** `proposed`
  2026-07-28. UI emits inert draw commands (integer geometry, token roles);
  backends are Canvas2D (dev/web) and Metal+UIKit (iOS). No DOM authoring,
  no per-platform UI trees.
- **D5 — breakdex-flutter stays alive as reference + sync partner.**
  `proposed` 2026-07-28. It is the parity oracle (codecs, FSRS outputs,
  e2e-screenshots) and the second client on the shared backend. Nothing in
  this repo may require changing its wire behavior.
- **D6 — Tokens are the sole value source (Face Law).** `proposed` 2026-07-28.
  Breakdex's design system (colors, type, 4..64 space lattice, Fluid/Morph
  motion) lives in `face/tokens.json`; raw values in UI code are lint-gated.
- **D7 — Canonical JSON adopted from Valoric, not rewritten.** `proposed`
  2026-07-28. `valoric/kernel/canonical/` is vendored/shared as-is; fidelity
  hierarchy: wire schema > domain types > projections. Open question: floats —
  Valoric refuses them, FSRS needs stability/difficulty reals; resolution
  (fixed-point ints vs. canonical float form) is part of the `schema` change.

  **D7 outcome — `proposed` 2026-07-28, awaiting user promotion.** Two findings
  from implementing `schema`, both evidence-backed:

  1. **The float question does not arise on the push path, and should not be
     answered yet.** Reading the oracle codecs
     (`breakdex-flutter/lib/core/sync/codecs/`), no real crosses the wire in
     either direction a client writes: `moveToSyncJson` emits only strings,
     ms-epoch ints, and a `count` — `videoFileSize` is a *lossless decimal
     string* precisely because it is neither JSON-safe nor exact past 2^53;
     `reviewToSyncRecord` emits two strings and a rating index. Reals
     (`stability`, `difficulty`) appear **only** in `fsrsCards`, which is
     decode-only and server-derived (D3). So Valoric's ledger-v0 refusal of
     floats is correct and unblocking for every entity a client may push, and
     the representation decision belongs to the change that lands
     `FsrsCardCodec` — where it is a *decode* question, which is a strictly
     easier one. Recommendation: keep the refusal; defer.
  2. **The vendored canonical needed exactly one deviation, and it is not
     about floats — it is about integers.** Upstream's `JInt` is backed by
     Haxe `Int` (32-bit on interp and C++). A ms-since-epoch timestamp does
     not fit, and it fails *differently on each target*:
     `Std.parseInt("1753660800000")` is `null` on `--interp`, correct on JS,
     and the silently truncated `1314143232` on C++. Every Breakdex wire
     record carries at least one such timestamp, so the upstream form is
     unusable here. `JInt` is backed by `haxe.Int64` in
     `src/breakdex/canonical/`, which is exact and byte-identical on all
     three targets (gate 3). Everything else is upstream verbatim. Recorded
     upstream as Track-B delta D-V11.
- **D8 — Randomness is injected, never owned.** `proposed` 2026-07-28. A pure
  domain function may not hold a clock, an RNG, or any other source of
  nondeterminism. `Scheduler.schedule` is total and pure and returns a
  `FuzzWindow`; `Fuzz.apply(cfg, scheduled, roll)` consumes a roll the caller
  supplies. This diverges from the oracle's *structure* while reproducing its
  *behavior* exactly — including an upstream off-by-one where a roll
  approaching 1 lands one day past the window's high bound, which is
  reproduced rather than repaired because the server derives cards with the
  same code (D5). Rationale and generalization in DOCS/VALORIC-DELTAS.md
  (D-V17).

  **D7, restated after `domain-fsrs`.** Still open, still unblocking. The FSRS
  port made stability and difficulty load-bearing for the first time, and
  still no real crosses the wire: the scheduler is a local echo of
  server-derived state (D3) and has no encoder (gate 5, now spanning
  `schema/` and `domain/`). The golden fixture carries its reals as lossless
  decimal *strings* — the same device the oracle uses for `videoFileSize` —
  so canonical JSON's refusal of floats held without exception. D7 is still
  answered by whichever change lands `FsrsCardCodec`, where it is decode-only.
