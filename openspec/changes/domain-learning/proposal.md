# Domain — learning state (M2, part 2)

## Why

Every surface in Breakdex that is not the review session itself reads one
value: a move's `learningState`. The library list and grid colour by it, the
category screen counts by it, the filter bar filters on it, the move-detail
header shows it. M1 taught the Haxe client to carry that value across the wire
without corrupting it. This change teaches it where the value *comes from*.

The answer is not what the name suggests, and finding that out is most of the
work this change did before it was written. **There is no rating-driven
learning-state machine in the oracle.** `moves.learningState` is a
denormalized projection of the FSRS card state, and nothing else:

```dart
// breakdex-flutter/lib/core/services/fsrs_service.dart:477-485
LearningState learningStateFromFsrsState(final int? fsrsState) => switch (fsrsState) {
  2 => LearningState.mastery,
  1 || 3 => LearningState.learning,
  _ => LearningState.newState,
};
```

Relearning (3) is folded into Learning on purpose, so the user sees a simple
three-step progression rather than the scheduler's five-state reality. There
are no promotion thresholds, no consecutive-Good counters, no stability
cutoffs anywhere on this path.

Two things in the oracle look like they contradict that and do not:

- `LearningState.applyRating` (`learning_state.dart:61-70`) *is* a
  rating→state ladder — and it is **dead code**, zero call sites, no test. It
  is not ported. Porting it would be inventing behaviour the product does not
  have.
- The achievement ladder (`achievement_service.dart`) *does* have thresholds —
  `card.fsrsState == 2 && card.stability > 7.0`, `reviews.length >= 5`,
  `goodOrEasy / reviews.length > 0.6` — and it never touches `learningState`.
  It is a separate, forward-only rank over review history, and it belongs to
  whatever change lands statistics.

So the subsystem is small and sharp: one forward projection, one write rule,
and one backward map for the manual override. That is what this change lands.

## What Changes

- `breakdex.domain.LearningProjection` gains the forward law
  `fromCard(card:Option<FsrsCard>):LearningState`.

  The oracle's parameter is `int? fsrsState` — nullable only because Drift
  hands back a nullable column — and its `_` branch absorbs `null`, `0`, and
  any out-of-range integer alike. Our algebra already drew the line the oracle
  blurs: `CardState` is `Learning|Review|Relearning`, and "never reviewed" is
  the *absence of a card*, not a fourth state (`CardState.hx` says so, and the
  M2 scheduler models it as `memory == None`). So the input is
  `Option<FsrsCard>` and the match names all three constructors with **no
  default branch**. Adding a fourth card state becomes a compile error instead
  of a silent demotion to New.

- `LearningProjection.changeFor(current:LearningState, card:Option<FsrsCard>)
  :Option<LearningState>` — the write rule, which is the oracle's real
  reconcile code rather than "always assign":

  ```dart
  // breakdex-flutter/lib/core/services/sync_service.dart:388-407
  if (desiredState == null || desiredState == move.learningState) continue;
  ```

  `None` means the column is already correct and there is nothing to write.
  That is not a nicety: the next change is an append-only op log, and a
  projection that emits a write on every review regardless of whether the
  value changed is pure garbage growth in the ledger.

- **`Custom` states are destroyed by the projection, deliberately.** M1 fought
  for `LearningState.Custom(dbValue)` so a user-defined state survives the wire
  instead of being coerced to New (D-V13). The projection's codomain is
  `{New, Learning, Mastery}`, so `changeFor(Custom("FLOW"), someReviewCard)` is
  `Some(Mastery)` — the custom value is gone. This is what the oracle does
  today (its reconcile loop and its next rating both overwrite), and D5 makes
  fidelity the requirement: repairing it here would make two clients on one
  account visibly disagree. The rule is pinned by a scenario so that nobody
  later "fixes" it into a divergence. Recorded as Track-B delta **D-V18**: a
  closed algebra's escape hatch is only as strong as the *narrowest* total
  function over it — `Custom` survives every codec in M1 and dies at the first
  projection, and the substrate cannot see that from the type alone.

- `breakdex.domain.ManualOverride.cardFor(state:LearningState, nowMs:Int64)
  :Option<FsrsCard>` — the backward map, from
  `manual_review_state_service.dart:45-91`, where the user picks a state on the
  move-detail screen and the app forges a card that projects to it.

  Three deviations, each forced by our types rather than chosen:

  1. **The clock is injected.** The Dart original reads `DateTime.now()` three
     times inside one switch expression, so the two `now`s in the LEARNING row,
     and the `now` and `now + 24h` in the MASTERY row, can straddle a
     millisecond boundary. One `nowMs` parameter used three times makes the
     straddle unrepresentable. This is D8's cure applied to a second ambient
     input; D8 as written is about randomness, and this change proposes
     widening it to ambient inputs generally rather than adding a near-duplicate.
  2. **The NEW row produces `None`, not a card.** The oracle upserts a row with
     `fsrsState: 0` — and 0 is not a `CardState` in our algebra, it is the
     absence of one. Returning `None` says exactly what the row means.
  3. **`stability: 0.0, difficulty: 0.0` becomes `memory: None`.** The oracle
     writes an all-zero memory, which is the precise thing `Option<Memory>`
     exists to prevent — `retrievability` divides by stability. A card that has
     never been scheduled has no memory, which is also what those zeros mean.

## The D3 question this change surfaces

D3 says review events are append-only and FSRS cards are server-derived: a
client never pushes card state. The manual override does not fit that cleanly.
In the oracle it upserts `fsrs_cards` locally **and logs a sync change for it**
(`create` when no card existed, `update` otherwise). So either the oracle
violates D3, or D3 governs the *review* path and manual override is a
sanctioned exception with the client as the authority.

That is a decision, not an inference, so it is raised as **D9** and left for
promotion. The implementation stays on the safe side of it either way:
`cardFor` is a pure producer of a value, and this change adds no encoder, no
canonical writer, and no sync path for `FsrsCard`. Gate 5 — which pins the set
of modules owning an `encode` — must still pass unchanged, which proves that
mechanically rather than by assertion.

**The projection half does not depend on D9.** If the user would rather defer
the manual override, `fromCard`, `changeFor` and gate 9 still land as a
complete, useful change; only tasks 2.x and their fixture rows drop out.

## Conformance

Oracle values are never hand-authored in this repo — the FSRS fuzz bounds were
derived by running the oracle through a stub rather than reasoning about them,
and the same law applies to a three-line switch. It applies *especially* to a
three-line switch: the M0 scaffold shipped this exact mapping with
`learning`/`mastery` lower-cased, and only the oracle caught it.

So `tools/fixtures/` gains a generator emitting `fixtures/learning_state.json`:

- the projection over every input the oracle accepts — `null`, `0`, `1`, `2`,
  `3`, and an out-of-range `47` — run through the real
  `learningStateFromFsrsState`;
- the same inputs through `sync_service.dart`'s string-level copy
  `_learningStateFromFsrs`, which pins that the oracle's two duplicated
  implementations agree with each other (they do today; nothing in that repo
  enforces it);
- the manual-override table for all three states at one fixed injected
  timestamp.

Gate 9 replays it on `--interp`, JS and C++ and byte-compares the three, as
gates 3 and 8 do. Every value in it is an integer or a string — no real is
printed into a byte-compared stream (D-V16 holds).

## Non-goals

- **No reconcile loop.** `changeFor` is the per-move rule; applying it across
  every move is a fold over a store that does not exist yet. That is M2 part 3.
- **No `applyRating` port** — dead code in the oracle (see Why).
- **No achievement/rank ladder, no due counts, no statistics** — projections
  over review history, and they need the store.
- **No custom-state persistence, ordering, or CRUD.** `CustomLearningState`
  lives in SharedPreferences behind
  `learning_state_label_providers.dart`; it is a settings concern, and its
  ordering is bare insertion order with no rank field. Note for whoever lands
  it: the oracle's picker sheet **cannot currently assign a custom state at all**
  (`state_picker_sheet.dart:111-127` renders custom entries but every one
  returns `LearningState.mastery`), so custom states are read-only labels and
  filters in the shipping app.
- **No labels and no colours.** `defaultLearningStateLabels`
  (`New`/`Practicing`/`Strong`) and `LearningStateColors` are display values —
  Face Law, D6, M3. This change must not become the origin of the design system,
  for the same reason the iOS spike's frame kept `fill` a hex literal.
- **No `Machine<S,E>` port.** The oracle's generic machine
  (`lib/core/state_machines/machine.dart`) drives move-detail, combo-detail,
  combo-list and move-creation UI flows and never touches learning state. It is
  a screen-flow abstraction and belongs with the screens (M3).
- **No `FsrsCardCodec`, no wire encoding of a card, no sync** — D3 stands.
- **No modification of breakdex-flutter** (D5).

## Decision dependencies

- D1, D2, D5 (Flutter is the oracle — fidelity beats repair here, which is why
  the `Custom` destruction is reproduced), D-V13 — proposed, uncontested.
- D3 — this change **surfaces a tension** in it and raises **D9** rather than
  resolving it unilaterally. Blocks tasks 2.x only.
- D8 — this change proposes **widening it from randomness to ambient inputs**,
  the clock being the second instance.
- D7's outcome is not required: no real is encoded.
- Requires changes `foundation`, `schema` and `domain-fsrs` implemented.
