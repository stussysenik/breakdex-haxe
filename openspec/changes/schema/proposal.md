# Schema (M1)

## Why

The wire schema is the interoperability contract with the shared Appwrite
backend and the breakdex-flutter client (D2). Until Haxe codecs round-trip the
Flutter codecs' JSON byte-equal in canonical form, nothing built on top can be
trusted to sync. This change lands the envelope, the two highest-value entity
codecs (moves, reviewEvents), canonical JSON, and the golden-fixture oracle.

## What Changes

- Adopt canonical byte-stable JSON per D7: vendor
  `valoric/kernel/canonical/` into `src/breakdex/canonical/` (attributed,
  unmodified where possible) and resolve the float question — FSRS reals
  (stability/difficulty) cross the wire; the canonicalizer must either gain a
  deterministic float form or the codecs fix-point them. The resolution is
  recorded in DOCS/DECISIONS.md as D7's outcome.
- `breakdex.schema.Envelope` — `{id, userId, updatedAt, clientOpId, payload}`
  with branded id abstracts.
- Entity codecs `MoveCodec` and `ReviewEventCodec` matching
  `breakdex-flutter/lib/core/sync/codecs/` field-for-field.
- Golden fixtures: a small Dart script in `tools/fixtures/` (run against the
  breakdex-flutter checkout, read-only) emits fixture JSON for representative
  moves/review events; fixtures are committed under `fixtures/`.
- `verify.sh` gains a conformance gate: decode fixture → encode canonically →
  byte-compare, on interp and JS.

## Non-goals

- No combos/decks/notes codecs yet (follow-up change extends the same
  pattern); no sync transport, no Appwrite client, no FSRS math.
- No modification of breakdex-flutter (D5) — the Dart fixture script lives in
  this repo and only reads that one.

## Decision dependencies

- D2 (wire schema is the contract), D3 (review events append-only), D7
  (canonical JSON adoption; float question resolved by this change) — all
  proposed, uncontested.
- Requires change `foundation` implemented.
