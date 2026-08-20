# Domain — FSRS scheduler (M2, part 1)

## Why

Every review in Breakdex answers one question: *when do I see this move
again?* Today that answer comes from the `fsrs` 2.0.1 pub package driven by
`breakdex-flutter/lib/core/services/fsrs_service.dart`. The Haxe client cannot
render a review session — not the Again/Hard/Good/Easy interval previews, not
the due counts, not the retrievability read-out — without the same answer.

The server derives `fsrsCards` from the review-event log (D3), so the local
scheduler is not the system of record. It is the **immediate echo**: the app
must show the next interval the instant a rating is tapped, and that echo must
agree with what the server will later compute, or the two clients visibly
disagree with each other and with breakdex-flutter (D5). Agreement is
therefore a conformance property against a golden oracle, exactly as the wire
codecs were in M1 — the oracle is now the `fsrs` package's own output rather
than the Flutter codecs'.

## What Changes

- `src/breakdex/domain/` gains a pure port of the FSRS 2.0 scheduler:
  `CardState`, `Memory`, `FsrsCard`, `SchedulerConfig`, `Scheduler`, `Fuzz`.
- The port **closes two algebras the Dart original leaves open**, and this is
  the substantive design content of the change:
  1. Dart's card carries `State state` plus `int? step`, with the invariant
     "step is null exactly when state is Review" enforced by convention and
     `!` assertions in six places. Here `CardState` is
     `Learning(step) | Review | Relearning(step)` — the invariant is the type.
  2. Dart's card carries `double? stability` and `double? difficulty` and
     branches on `stability == null && difficulty == null`, admitting two
     half-initialized states that the algorithm has no defined behavior for.
     Here they are one `Option<Memory>`.
- **Randomness is lifted out of the scheduler.** Dart's `Scheduler` owns a
  `math.Random` and applies interval fuzz inside `reviewCard`, which makes the
  whole function nondeterministic and untestable without a seam
  (`Scheduler.customRandom` exists solely to work around this). Here
  `Scheduler.schedule` is total and pure and returns the unfuzzed card
  **plus** a `FuzzWindow`; `Fuzz.apply(scheduled, roll)` is a separate pure
  function of an injected roll. Determinism is then a property of the caller,
  not a test-only escape hatch.

  The split is exact, not approximate: in the Dart original, fuzz is applied
  iff the post-review state is Review, and the post-review state is Review iff
  the interval came from `_nextInterval` as a whole number of days. So
  `FuzzWindow` is `NoFuzz` for every step-interval branch and
  `DayWindow(min, max)` for every day-interval branch, and no third case
  exists. Proposed as **D8**.
- Golden fixtures: `tools/fixtures/` gains a Dart script that drives the real
  `fsrs` package over a committed, deterministic review script (fixed start
  card, fixed rating sequence, fixed review timestamps, fuzzing off) and emits
  the expected post-review card at every step. Committed under `fixtures/`.
- `verify.sh` gains an FSRS conformance gate on all three targets.

## Real numbers, and what the gate can honestly prove

Stability and difficulty are IEEE doubles produced by `Math.exp` and
`Math.pow`. Those come from a different libm on each target (V8 on JS, system
libm on C++, the eval loop on `--interp`), and correctly-rounded transcendental
functions are not guaranteed by any of them. Demanding bit-identical reals
across three targets would be a gate that fails for reasons unrelated to this
codebase's correctness.

So the gate is stratified by what is actually observable:

- **Exact, all three targets and against the Dart oracle:** post-review
  state, step, `dueMs`, and the fuzz window bounds. These are the values the
  user sees and the server must agree with, and every one of them is an
  integer produced by rounding.
- **Within `1e-9` relative, against the Dart oracle:** stability and
  difficulty.
- **Explicitly not proven, and printed as such:** bit-exact real agreement
  across targets.

This does not answer D7 and does not need to: nothing in this change encodes
a real to the wire. The float-representation question stays where D7's
outcome put it — the change that lands `FsrsCardCodec`, where it is
decode-only. Recorded as Track-B delta D-V14, since Valoric will meet the same
question the first time a real-valued domain crosses its ledger.

## Non-goals

- No learning-state machine and no op-log store — the other two thirds of M2,
  each its own change (one subsystem per change).
- No `FsrsCardCodec`, no wire encoding of a card, no sync. D3 stands: gate 5
  must still find no encoder for server-derived state after this change.
- No due-count aggregation, no category mastery, no retention statistics —
  those are projections over a store that does not exist yet.
- No interval preview API. It is `schedule` called four times; it belongs to
  the screen that needs it (M3), not to the scheduler.
- No parameter optimization/training. The 21 default parameters are constants.
- No modification of breakdex-flutter (D5).

## Decision dependencies

- D1 (Haxe everywhere), D3 (cards are server-derived — this scheduler is a
  local echo, never a push source), D5 (Flutter is the oracle) — all
  proposed, uncontested.
- D7's outcome is *not* required: this change encodes no reals.
- Introduces **D8** (randomness is injected, not owned) — proposed by this
  change, awaiting user promotion. Implementation does not block on it; the
  seam is the only design that makes the scheduler testable at all.
- Requires changes `foundation` and `schema` implemented.
