# Tasks

## 1. Canonical

- [ ] 1.1 Resolve the float representation (fixed-point vs deterministic
      float form) with the user; record as D7 outcome in DOCS/DECISIONS.md.
      Verify: DECISIONS.md updated, D7 no longer open.
      **Blocked on user promotion — not a coding gap.** The evidence is
      gathered and the recommended outcome is written into DOCS/DECISIONS.md
      as `proposed`: *no real crosses a client's push path* (verified against
      the oracle codecs — moves and reviewEvents carry only strings, ms-epoch
      ints and a rating index; `videoFileSize` is a lossless decimal string),
      so ledger-v0's float refusal holds and the representation decision moves
      to the change that lands `FsrsCardCodec`, where it is decode-only.
      Implementing M1 did not require answering it. D7 stays open until the
      user promotes; the spec's Canonical requirement should be amended to
      match (it currently mandates choosing a real form in *this* change).
- [x] 1.2 Vendor `valoric/kernel/canonical/` → `src/breakdex/canonical/`
      (attribution header; minimal edits per 1.1).
      Verify: cross-target byte-stability test green on interp + JS.
      Done, with **one deviation** from "minimal edits", documented in
      `src/breakdex/canonical/JsonValue.hx` and raised upstream as D-V11:
      `JInt` is backed by `haxe.Int64`, not `Int`. Upstream's `Int` cannot
      carry a ms-epoch timestamp and fails differently per target (`null` on
      interp, correct on JS, silently truncated to `1314143232` on C++), and
      every Breakdex record carries one. Verified by gate 3's `int64 *` lines,
      byte-compared across interp, JS **and C++**.

## 2. Types & codecs

- [x] 2.1 `src/breakdex/schema/Ids.hx` (branded abstracts EntityId, UserId,
      ClientOpId) + `Envelope.hx`.
      Verify: compile-fail test for id unification (expected-error harness).
      Done — split one-per-module (`EntityId.hx` / `UserId.hx` /
      `ClientOpId.hx`) because Haxe does not resolve same-package sub-types.
      Harness is `tools/brandcheck/BrandCheck.hx`, gate 4; confirmed it fails
      with exactly `EntityId should be ClientOpId`, not an unrelated error.
- [x] 2.2 Read `breakdex-flutter/lib/core/sync/codecs/` move + review-event
      codecs; write `MoveCodec.hx`, `Rating.hx`, `ReviewEventCodec.hx`.
      Verify: unit round-trips for LearningState/Rating wire mapping.
      Done. Two oracle findings folded in: the M0 scaffold's `LearningState`
      wire mapping was **wrong** (`learning`/`mastery`; the oracle is
      `LEARNING`/`MASTERY`), and `learningState` is an **open** alphabet —
      `moves.learningState` is a plain String column that `CustomLearningState`
      writes user-defined values into, so the enum gained `Custom(dbValue)`
      rather than silently coercing unknowns to `New` the way the Dart
      `fromString` does. Raised upstream as D-V13.

## 3. Fixtures & gate

- [x] 3.1 `tools/fixtures/generate.sh` + Dart script emitting move and
      review-event fixtures from the Flutter codecs; commit `fixtures/`.
      Verify: generator run produces stable output on second run (diff-clean).
      Done — verified byte-identical on a second run (sha256 compare). It runs
      as a `flutter test` rather than `dart run`: the codec import graph
      reaches `dart:ui`, which a plain Dart VM cannot load. breakdex-flutter is
      consumed as a read-only path dependency and is not modified (D5).
- [x] 3.2 Conformance gate in `verify.sh`: decode→canonical-encode
      byte-compare per fixture on interp + JS; fails loudly on missing
      fixtures; prints unproven items (C++ runtime, non-move entities).
      Verify: `./verify.sh` green; delete one fixture field locally to see
      red; revert.
      Done and **extended to C++**, which the task only asked to disclaim —
      fixtures are compiled in as `haxe.Resource`, so the same gate runs on
      all three targets and a deleted fixture is a compile error naming the
      file. Red/green proven both ways: dropping a key from `MoveCodec.encode`
      goes red (codec regression), and deleting a key from a fixture goes red
      (oracle drift). Gate 0 covers the missing-fixture path. Also added gate 5
      (D3): the set of modules owning an `encode` is pinned, so an `fsrsCards`
      encoder cannot appear without deliberately editing `verify.sh`.

## 4. Follow-ups surfaced by this change (not in scope, not started)

- [ ] 4.1 Amend the spec's Canonical requirement to match D7's outcome once
      the user promotes it (see 1.1) — the requirement as written mandates a
      real representation this change deliberately does not add.
- [ ] 4.2 Non-ASCII payload conformance. `Canonical.escapeString` walks UTF-16
      code units via `fastCodeAt`; the committed fixtures are ASCII, so
      surrogate-pair behavior across interp/JS/C++ is **unproven**. Real move
      names and notes will contain emoji.
