# Tasks

## 1. Types

- [x] 1.1 `src/breakdex/domain/CardState.hx` (enum + `CardStates` oracle
      mapping), `Memory.hx`, `FsrsCard.hx`, `FuzzWindow.hx`, `Scheduled.hx`,
      `SchedulerConfig.hx` — one module per type (Haxe does not resolve
      same-package sub-types; M1 finding).
      Verify: tri-target build gate stays green.
      Done. The M1 sub-type finding bit again on the way in, in its other
      form: `Ratings` needed `import breakdex.schema.Rating.Ratings`, not
      `import breakdex.schema.Ratings`.

## 2. Scheduler

- [x] 2.1 `src/breakdex/domain/Scheduler.hx` — `retrievability`, the private
      `initialStability` / `initialDifficulty` / `nextInterval` /
      `shortTermStability` / `nextDifficulty` / `nextStability` /
      `nextForgetStability` / `nextRecallStability` helpers, ported branch for
      branch from `fsrs` 2.0.1.
      Verify: gate 8 green; no `Math.random`, no `Date.now` in the module.
      Done, matching the oracle on all nine scripted steps at the first run.
      Three divergences, all totality repairs rather than behavior changes and
      all documented in the module header: the six `card.step!` assertions have
      no code left to live in (the step rides on `CardState`); a `None` memory
      initializes in *every* state rather than only Learning, so a Review card
      without memory schedules instead of throwing as the oracle does; and
      `nextInterval` clamps to `maximumIntervalDays` *before* rounding, because
      the oracle's round-then-clamp can overflow a 32-bit `Int` on C++ before
      the clamp ever runs.
- [x] 2.2 `src/breakdex/domain/Fuzz.hx` — `getFuzzRange` port and
      `apply(cfg, scheduled, roll)`.
      Verify: fixed-roll parity across interp/JS/C++ inside gate 8.
      Done. Signature gained `cfg` mid-implementation: the upstream's
      `round(roll * (hi - lo + 1) + lo)` reaches `hi + 1` as the roll
      approaches 1, and the only clamp upstream applies is the maximum
      interval, which lives on the config. The off-by-one is **reproduced, not
      repaired** (D5 — the server runs the same code); the spec and D8 were
      amended to say so, and the third fixture roll (`0.9999`) pins it.

## 3. Oracle fixture

- [x] 3.1 `tools/fixtures/test/generate_fsrs_test.dart` (run via
      `flutter test`, as the M1 generator is) driving
      `fsrs.Scheduler(enableFuzzing: false)` with `FsrsSettings.defaults` over
      the committed review script; emit `fixtures/fsrs_steps.json`.
      Verify: second run byte-identical (sha256 compare); covers all five
      transitions the spec names.
      Done, sha256-identical on a second run. Two things the task did not
      anticipate:
      *Reals cannot be JSON numbers here.* `breakdex.canonical` refuses floats
      (D7), so `stability`, `difficulty`, `desiredRetention`, the 21
      parameters and the rolls are emitted as lossless decimal **strings** —
      the same device the oracle uses for `videoFileSize`. Dart's
      `double.toString()` is shortest-round-trip and `Std.parseFloat` is
      correctly rounded on all three targets, so the round-trip is exact and
      D7's refusal held without exception.
      *The fuzz bounds are oracle-derived, not re-derived.* The generator runs
      each step a second time through `Scheduler.customRandom` with a stub
      `Random` returning each of `0.0`, `0.5`, `0.9999`, recording the due
      timestamp. No window bound is hand-authored anywhere.
- [x] 3.2 Wire the fixture in as `-resource` in `build.hxml`.
      Verify: deleting the fixture is a compile error naming the file.
      Done — proven: `Error: Resource file not found: fixtures/fsrs_steps.json`,
      and gate 0 catches it one step earlier with the regeneration instruction.

## 4. Gate

- [x] 4.1 `src/breakdex/FsrsConformance.hx` replays the fixture with the
      stratified comparison; **gate 8** in `verify.sh` runs it on
      interp/JS/C++ and byte-diffs the three outputs.
      Verify: `./verify.sh` green; perturb to see red; revert.
      Done — `./verify.sh` green end to end, all three targets byte-identical.
      114 assertions. Red proven three ways: perturbing the mean-reversion
      divisor goes red naming the first diverging step (`fsrs step 1
      difficulty`, 23 failures); removing the fixture is a compile error;
      gate 0 catches the missing file first.
      **A hole found while proving red, and closed.** The first perturbation —
      changing `parameters[0]` in `SchedulerConfig` — stayed *green*, because
      the replay reads the config from the fixture (correctly: that keeps it
      honest if the oracle's settings change) and so never touched
      `breakdexDefaults()`. The constants could have drifted from
      `FsrsSettings.defaults` unnoticed. `configAgrees` now compares all 25
      config values exactly against the fixture's, and the same perturbation
      is red.
      Also written, beyond the fixture replay: invariants the fixture cannot
      express — memoryless Review/Relearning cards schedule instead of
      throwing, determinism of a repeated call, zero retrievability for an
      unreviewed card, immediate graduation under empty learning steps, the
      `Review ⟺ DayWindow` pairing, and the `1..3` oracle-state alphabet.
      Gate 5 was widened from `schema/` to `schema/ + domain/` so the D3
      encoder pin now spans this change's package too.

## 5. Ledger

- [x] 5.1 Record D8 in `DOCS/DECISIONS.md` as `proposed`; record the
      substrate deltas in `DOCS/VALORIC-DELTAS.md`.
      Verify: both files updated; D8 left unpromoted for the user.
      Done. Two deltas rather than one: **D-V16** (determinism has a floor —
      `Math.exp`/`Math.pow` are three different libm implementations, so parity
      gates must stratify by observability and never print a real into a
      byte-compared stream) and **D-V17** (randomness belongs to the caller).
      D7's entry in DECISIONS.md was restated with what this change learned; it
      remains open and remains unblocking.

## 6. Follow-ups surfaced by this change (not in scope, not started)

- [ ] 6.1 The scheduler is proven only for Breakdex's one-learning-step,
      one-relearning-step configuration. The multi-step branches — `Hard` on
      step 0 with two or more steps (`(steps[0] + steps[1]) ~/ 2`), `Good`
      advancing to a middle step, and the step-overrun guard — are ported but
      have no oracle coverage. A second fixture with a two-step config would
      close it cheaply, and should, before the settings screen lets a user
      configure one.
- [ ] 6.2 Sub-second learning steps would part the port from the oracle:
      intervals here are integer ms, Dart's `Duration` is microseconds, and
      `Duration * 1.5` on an odd-millisecond step rounds differently. Harmless
      while `FsrsSettings` persists whole seconds; a settings screen that
      offers finer steps must revisit it.
- [ ] 6.3 `reps` and `lapses` are deliberately absent from `FsrsCard` — the
      oracle tracks them outside the algorithm and they feed statistics, not
      scheduling. They belong to the store change, together with the
      `learningStateFromFsrsState` projection.
