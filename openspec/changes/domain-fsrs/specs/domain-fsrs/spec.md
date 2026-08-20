# Domain — FSRS

## ADDED Requirements

### Requirement: Card state is a closed algebra carrying its step
`breakdex.domain.CardState` SHALL be the enum
`Learning(step:Int) | Review | Relearning(step:Int)`, so that a step exists on
exactly the two states that have one and the Review state cannot carry a step.
No separate nullable step field may exist on the card, and no code may test a
state's numeric value to decide whether a step is present.

The wire/oracle mapping is the `fsrs` package's `State` values —
`Learning → 1`, `Review → 2`, `Relearning → 3` — exposed as a total
`CardStates.toOracle(s):Int` and a partial
`CardStates.fromOracle(v:Int, step:Int):Option<CardState>` returning `None`
for any value outside `1..3`.

#### Scenario: Review carries no step
- GIVEN a `CardState` value
- WHEN it is matched exhaustively
- THEN the `Review` branch binds no step, and the compiler rejects any match
  that omits a constructor

#### Scenario: Oracle state values round-trip
- GIVEN each of the oracle values 1, 2, 3 with step 0
- WHEN mapped through `fromOracle` then `toOracle`
- THEN the original value is returned, and `fromOracle(0, 0)` and
  `fromOracle(4, 0)` are `None`

### Requirement: Memory is present or absent as one value
`breakdex.domain.Memory` SHALL be a record of exactly `stability:Float` and
`difficulty:Float`, and `FsrsCard.memory` SHALL be `Option<Memory>` — a card
either has both values or neither. A card with a stability but no difficulty
(or the reverse) must be unrepresentable.

`FsrsCard` SHALL be a record of exactly `state:CardState`,
`memory:Option<Memory>`, `dueMs:Int64`, and `lastReviewMs:Option<Int64>`. All
timestamps are milliseconds since the Unix epoch in UTC, carried as
`haxe.Int64` (32-bit `Int` cannot hold them, per the M1 finding).

#### Scenario: A new card has no memory
- GIVEN a card constructed for an entity never reviewed
- WHEN its `memory` is inspected
- THEN it is `None`, and after one `schedule` call it is `Some(_)`

### Requirement: Scheduling is total and pure
`Scheduler.schedule` SHALL be a total function — no clock read, no randomness,
no I/O, no exception on any inhabited input — with the signature
`schedule(cfg:SchedulerConfig, card:FsrsCard, rating:Rating,
reviewAtMs:Int64):Scheduled`, where `Scheduled` is
a record of exactly `card:FsrsCard` (the post-review card, with `dueMs`
computed from the **unfuzzed** interval and `lastReviewMs` set to
`reviewAtMs`) and `fuzz:FuzzWindow`.

It SHALL reproduce the state transitions, stability updates, difficulty
updates, and interval selection of `fsrs` 2.0.1's `Scheduler.reviewCard`
branch for branch, using `breakdex.schema.Rating` (whose declaration index is
the oracle's `rating.value - 1`).

`SchedulerConfig` SHALL be a record of exactly `parameters:Array<Float>` (21
entries), `desiredRetention:Float`, `learningStepsMs:Array<Int64>`,
`relearningStepsMs:Array<Int64>`, and `maximumIntervalDays:Int`, with
`SchedulerConfig.breakdexDefaults` equal to the values
`breakdex-flutter/lib/core/models/fsrs_settings.dart` declares as
`FsrsSettings.defaults`: retention `0.85`, learning steps `[10 minutes]`,
relearning steps `[10 minutes]`, maximum interval `36500`. No `enableFuzzing`
field exists on the config — fuzzing is not the scheduler's concern.

#### Scenario: Same input, same output
- GIVEN one `(cfg, card, rating, reviewAtMs)` tuple
- WHEN `schedule` is called twice
- THEN both results are equal, on `--interp`, JS and C++

#### Scenario: Empty learning steps graduate immediately
- GIVEN a config whose `learningStepsMs` is empty and a `Learning(0)` card
- WHEN scheduled with any rating
- THEN the result card's state is `Review` and its interval is a whole number
  of days

### Requirement: Fuzz is an injected roll, applied only to day intervals
`FuzzWindow` SHALL be the enum `NoFuzz | DayWindow(minDays:Int, maxDays:Int)`,
and `Scheduler.schedule` SHALL return `DayWindow` if and only if the returned
card's state is `Review`, and `NoFuzz` otherwise — a step interval is never
fuzzable.

`Fuzz.apply(cfg:SchedulerConfig, s:Scheduled, roll:Float):FsrsCard` SHALL be
pure in `roll`, which the caller supplies from `[0, 1)`. For `NoFuzz` it
returns `s.card` unchanged. For `DayWindow(min, max)` it returns `s.card` with
`dueMs` moved to `lastReviewMs + fuzzedDays * 86400000`, where `fuzzedDays` is
the Dart original's
`min(round(roll * (max - min + 1) + min), cfg.maximumIntervalDays)` — note
that this reaches `max + 1` as `roll` approaches 1, an upstream off-by-one
that SHALL be reproduced rather than repaired, because the server derives
cards with the same code (D5). The window bounds SHALL be computed by the Dart
original's `getFuzzRange`, including its guard that intervals under 2.5 days
are never fuzzed (which yields `NoFuzz`).

The scheduler SHALL NOT reference any random source, clock, or mutable global.

#### Scenario: Fuzz window matches state
- GIVEN any scheduled result
- WHEN its card state and fuzz window are compared
- THEN `Review` pairs with `DayWindow` or with `NoFuzz` only when the
  unfuzzed interval is under 2.5 days, and every non-`Review` state pairs with
  `NoFuzz`

#### Scenario: A fixed roll is reproducible
- GIVEN a `DayWindow(min, max)` and `roll = 0.5`
- WHEN `Fuzz.apply` runs on `--interp`, JS and C++
- THEN all three produce the same `dueMs`

#### Scenario: The window bounds are oracle-derived
- GIVEN the fixture generator additionally runs the review script through
  `fsrs`'s `Scheduler.customRandom` with a stub whose `nextDouble` returns each
  of `0.0`, `0.5` and `0.9999`, recording the resulting due timestamp
- WHEN the gate replays the same three rolls through `Fuzz.apply`
- THEN each due timestamp matches exactly, which pins `min` and `max` without
  either bound being hand-authored

### Requirement: Retrievability
`Scheduler.retrievability` SHALL return `0.0` when the card has no
`lastReviewMs` or no `memory`, and otherwise
`pow(1 + factor * elapsedDays / stability, decay)`, with the signature
`retrievability(cfg:SchedulerConfig, card:FsrsCard, atMs:Int64):Float`,
where `decay = -parameters[20]`, `factor = pow(0.9, 1 / decay) - 1`, and
`elapsedDays` is `max(0, floor((atMs - lastReviewMs) / 86400000))` — a whole
number of days, matching the oracle's `Duration.inDays` truncation.

#### Scenario: An unreviewed card has zero retrievability
- GIVEN a card whose `lastReviewMs` is `None`
- WHEN retrievability is requested at any time
- THEN the result is exactly `0.0`

### Requirement: Golden conformance against the fsrs package
The repository SHALL commit a fixture, generated by a script in
`tools/fixtures/` that drives the real `fsrs` 2.0.1 package with fuzzing
disabled, containing a deterministic review script — a starting card, a
sequence of `(rating, reviewAtMs)` steps covering at minimum the New→Learning,
Learning→Review graduation, Review→Relearning lapse, Relearning→Review
recovery, and same-day (short-term stability) transitions — together with the
expected post-review card at every step.

A `verify.sh` gate SHALL replay that script through `Scheduler.schedule` on
`--interp`, JS and C++, and compare each step against the fixture:

- `state`, `step`, and `dueMs` compared **exactly**;
- `stability` and `difficulty` compared to a **relative tolerance of 1e-9**;
- a missing or unparseable fixture fails the gate loudly rather than
  skipping it.

The gate SHALL print, as not proven: bit-exact agreement of reals across
targets, fuzzed intervals (the fixture disables fuzzing), and any FSRS
parameter set other than the committed defaults.

#### Scenario: Oracle replay is green on every target
- GIVEN the committed FSRS fixture
- WHEN the gate replays it on `--interp`, JS and C++
- THEN every step matches under the stratified comparison above

#### Scenario: A regression is caught
- GIVEN the fixture and a deliberately altered scheduler constant
- WHEN the gate runs
- THEN it fails and names the first diverging step

### Requirement: No encoder for card state
This change SHALL add no encoder, no canonical-JSON writer, and no wire
representation for `FsrsCard`, `Memory`, or `CardState` — cards are
server-derived and pull-only (D3). The existing `verify.sh` gate that pins the
set of modules owning an `encode` must still pass unchanged.

#### Scenario: The encoder inventory is unchanged
- GIVEN the domain module after this change
- WHEN the encoder-inventory gate runs
- THEN the pinned set is unchanged and the gate is green
