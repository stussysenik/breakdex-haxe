# Foundation (M0)

## Why

The repo is empty. Every later change (schema conformance, FSRS parity, face,
sync, iOS) needs a compiling Haxe skeleton, a cumulative verify gate, and the
tri-target parity discipline in place from the first line of code — retrofitting
byte parity later is how projects lose it.

## What Changes

- Haxe project scaffold: `build.hxml` targets for `--interp`, JS, and C++
  (hxcpp), with a single `src/` tree and package root `breakdex`.
- `verify.sh` at repo root: cumulative, additive-only gate runner; first gates
  are compile-on-all-targets and a smoke test whose output must be byte-equal
  across `--interp` and JS.
- A minimal `breakdex.Main` and one real seed type proving the canon laws in
  miniature: `breakdex.schema.LearningState` (closed enum NEW / LEARNING /
  MASTERY with exhaustive to/from wire-string mapping, `Option` over sentinel
  on parse) exercised by the smoke test.
- `.gitignore` for `bin/` build output.

## Non-goals

- No wire codecs, envelope, or canonical JSON (change: `schema`).
- No FSRS, no store, no rendering, no tokens, no iOS target yet.
- No vendoring of Valoric code yet — the canonical-JSON adoption decision (D7)
  is exercised in `schema`.

## Decision dependencies

- D1 (Haxe for everything) — proposed, uncontested.
- D5 (breakdex-flutter untouched) — proposed, uncontested; this change touches
  only this repo.
