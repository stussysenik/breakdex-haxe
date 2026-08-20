# Domain — learning state

## ADDED Requirements

### Requirement: Learning state is a projection of the card, not of the rating
A move's learning state SHALL be derived solely by
`breakdex.domain.LearningProjection.fromCard(card:Option<FsrsCard>)
:LearningState`, which SHALL reproduce
`breakdex-flutter/lib/core/services/fsrs_service.dart`'s
`learningStateFromFsrsState`:

- `None` → `New` — the oracle's `null` and `0` inputs both mean "no card"
- `Some` whose state is `Review` → `Mastery`
- `Some` whose state is `Learning(_)` or `Relearning(_)` → `Learning`

Relearning SHALL fold into `Learning`, matching the oracle's deliberate
grouping so the user sees a three-step progression rather than the scheduler's
five-state reality.

The match SHALL name every `CardState` constructor and SHALL NOT use a default
branch, so that introducing a fourth card state is a compile error rather than
a silent demotion to `New`. The function SHALL be total and pure: no clock, no
randomness, no I/O.

No rating SHALL appear in this module's signatures. The oracle's
`LearningState.applyRating` ladder is dead code with no call sites and SHALL
NOT be ported.

#### Scenario: Relearning presents as Learning
- GIVEN a card in state `Relearning(0)`
- WHEN projected
- THEN the result is `Learning`, not a distinct relearning state

#### Scenario: An absent card is New
- GIVEN `None`
- WHEN projected
- THEN the result is `New`

#### Scenario: The projection is exhaustive without a default
- GIVEN the `fromCard` implementation
- WHEN a fourth `CardState` constructor is added
- THEN compilation fails on the unmatched constructor

### Requirement: The write rule emits nothing when the value is unchanged
The write rule SHALL be
`LearningProjection.changeFor(current:LearningState, card:Option<FsrsCard>)
:Option<LearningState>`, returning `Some(next)` when `next` differs from
`current` and `None` when it does not. It SHALL reproduce the oracle's
reconcile guard `if (desiredState == null || desiredState ==
move.learningState) continue;` (`sync_service.dart:388-407`) rather than
assigning unconditionally.

`None` SHALL mean "no write" — a caller appending to an event log SHALL be
able to rely on it to avoid recording a no-op mutation.

#### Scenario: An unchanged state produces no write
- GIVEN a move already in `Mastery` and a card in state `Review`
- WHEN `changeFor` is called
- THEN the result is `None`

#### Scenario: A changed state produces the new value
- GIVEN a move in `New` and a card in state `Review`
- WHEN `changeFor` is called
- THEN the result is `Some(Mastery)`

### Requirement: Custom states are overwritten by the projection
`changeFor` SHALL treat `LearningState.Custom(dbValue)` as any other current
value: when the projected state differs, the custom value SHALL be replaced
and SHALL NOT be preserved. The projection's codomain is exactly
`{New, Learning, Mastery}` and SHALL never yield `Custom`.

This reproduces the oracle, whose reconcile loop and whose next rating both
overwrite a custom value, and it is required by D5 — repairing it here would
make two clients on one account visibly disagree about the same move. The
behaviour SHALL be pinned by test so that it cannot later be "fixed" into a
divergence, and SHALL be recorded as Track-B delta D-V18.

#### Scenario: A custom state does not survive a review
- GIVEN a move whose current state is `Custom("FLOW")` and a card in state
  `Review`
- WHEN `changeFor` is called
- THEN the result is `Some(Mastery)` and the string `"FLOW"` is absent from
  the result

#### Scenario: The projection cannot produce a custom state
- GIVEN every inhabited `Option<FsrsCard>` input
- WHEN projected
- THEN the result is one of `New`, `Learning`, `Mastery`

### Requirement: The manual override forges a card from an injected clock
The manual override SHALL be
`breakdex.domain.ManualOverride.cardFor(state:LearningState, nowMs:Int64)
:Option<FsrsCard>`, reproducing the table in
`breakdex-flutter/lib/core/services/manual_review_state_service.dart:45-91`,
which runs the projection backwards so a user's chosen state survives the next
derivation:

- `New` → `None`
- `Learning` → `Some` with state `Learning(0)`, `dueMs = nowMs`,
  `lastReviewMs = Some(nowMs)`
- `Mastery` → `Some` with state `Review`, `dueMs = nowMs + 86400000`,
  `lastReviewMs = Some(nowMs)`
- `Custom(_)` → `None`, since no card projects to a custom state

`memory` SHALL be `None` for every produced card. The oracle writes
`stability: 0.0, difficulty: 0.0`, which is the all-zero memory that
`Option<Memory>` exists to make unrepresentable — `retrievability` divides by
stability — and which means "never scheduled" in any case.

The function SHALL take `nowMs` as a parameter and SHALL NOT read a clock. The
oracle evaluates `DateTime.now()` three times within a single switch
expression, allowing the timestamps within one row to straddle a millisecond;
a single injected value makes that unrepresentable.

`cardFor` SHALL be a right inverse of the projection on the states that admit
one: for `Learning` and `Mastery`, `fromCard(cardFor(s, t)) == s`.

#### Scenario: The override round-trips through the projection
- GIVEN `Learning` and `Mastery` and any `nowMs`
- WHEN each is passed through `cardFor` then `fromCard`
- THEN the original state is returned

#### Scenario: New and Custom produce no card
- GIVEN `New`, and separately `Custom("FLOW")`
- WHEN `cardFor` is called
- THEN both results are `None`, and both project back to `New`

#### Scenario: One clock read cannot straddle
- GIVEN `Mastery` and a single `nowMs`
- WHEN `cardFor` is called
- THEN `dueMs - lastReviewMs` is exactly `86400000` on `--interp`, JS and C++

### Requirement: Golden conformance against the Flutter mapping
The repository SHALL commit `fixtures/learning_state.json`, generated by a
script in `tools/fixtures/` run as a `flutter test` (the codec import graph
reaches `dart:ui`, per the M1 finding), containing:

- the result of the real `learningStateFromFsrsState` for each of the inputs
  `null`, `0`, `1`, `2`, `3`, and `47`;
- the result of `sync_service.dart`'s duplicated string-level
  `_learningStateFromFsrs` for the same inputs, so that the gate pins the two
  oracle implementations as agreeing — nothing in the oracle repo enforces
  this;
- the manual-override table for `New`, `Learning` and `Mastery` at one fixed
  injected timestamp.

The fixture SHALL be compiled in via `-resource` in `build.hxml`, never read
from disk, so that a missing fixture is a compile error naming the file.
Every value in it SHALL be an integer or a string; no real SHALL be printed
into a byte-compared stream (D-V16).

A `verify.sh` gate SHALL replay the fixture through `fromCard` and `cardFor`
on `--interp`, JS and C++, compare every value exactly, and byte-compare the
three outputs. It SHALL print, as not proven: any oracle mapping other than
the committed one, and custom-state persistence.

#### Scenario: The oracle replay is green on every target
- GIVEN the committed learning-state fixture
- WHEN the gate replays it on `--interp`, JS and C++
- THEN every value matches exactly and the three outputs are byte-identical

#### Scenario: A regression is caught
- GIVEN the fixture and a deliberately altered branch of the projection
- WHEN the gate runs
- THEN it fails and names the diverging input

#### Scenario: The generator is deterministic
- GIVEN the generator
- WHEN it is run twice
- THEN the two outputs are byte-identical by sha256

### Requirement: No encoder for card state
This change SHALL add no encoder, no canonical-JSON writer, and no wire
representation for `FsrsCard`, `Memory`, or `CardState`. The existing
`verify.sh` gate pinning the set of modules owning an `encode` SHALL still
pass unchanged, proving mechanically that the manual override introduced no
push path for server-derived state while D9 is unpromoted.

#### Scenario: The encoder inventory is unchanged
- GIVEN the domain package after this change
- WHEN the encoder-inventory gate runs
- THEN the pinned set is unchanged and the gate is green
