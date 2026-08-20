# Schema

## ADDED Requirements

### Requirement: Canonical JSON
The module `breakdex.canonical` SHALL serialize values to byte-stable JSON —
sorted object keys, no insignificant whitespace, deterministic number form —
such that equal values always produce identical bytes on every target, and
SHALL define exactly one deterministic representation for the reals used by
FSRS fields (the chosen representation is recorded as D7's outcome in
DOCS/DECISIONS.md before this requirement is implemented).

#### Scenario: Cross-target byte stability
- GIVEN one fixture value encoded on `--interp` and on JS
- WHEN the outputs are compared
- THEN they are byte-identical

### Requirement: Envelope type
`breakdex.schema.Envelope` SHALL be a record of exactly `id`, `userId`,
`updatedAt`, `clientOpId`, and `payload`, where `id` and `clientOpId` are
distinct branded string abstracts (not interchangeable at compile time) and
`payload` is the entity codec's JSON value — no additional fields, no
nullable members.

#### Scenario: Branded ids do not unify
- GIVEN a function accepting a `ClientOpId`
- WHEN passed an `EntityId`
- THEN compilation fails

### Requirement: Move codec conformance
`MoveCodec` SHALL decode and encode the move payload produced by
`breakdex-flutter/lib/core/sync/codecs/` field-for-field, using
`LearningState.fromWire` for the learning state and `Option` for every field
the Dart codec emits as absent-or-null, such that decode-then-canonical-encode
of every committed move fixture is byte-equal to the canonicalized fixture.

#### Scenario: Golden round-trip
- GIVEN each committed move fixture
- WHEN decoded by `MoveCodec` and re-encoded canonically
- THEN the bytes equal the canonicalized fixture, on interp and JS

### Requirement: Review event codec is append-only shaped
`ReviewEventCodec` SHALL model review events as immutable records (rating as
a closed enum Again / Hard / Good / Easy mapped exhaustively to the Dart wire
strings) and the schema module SHALL expose no encoder for `fsrsCards` —
cards are pull-only per D3, so pushing card state is unrepresentable.

#### Scenario: Rating round-trip
- GIVEN each rating constructor
- WHEN mapped to wire and back
- THEN the original constructor is recovered as `Some(value)`

#### Scenario: Card push unrepresentable
- GIVEN the compiled schema module's public API
- WHEN searched for an fsrsCards encoder
- THEN none exists (asserted by the conformance gate's API listing)

### Requirement: Fixture oracle gate
`verify.sh` SHALL gain a gate that regenerates nothing at verify time —
it runs the Haxe conformance tests against the committed fixtures only —
and the fixture generator SHALL be a separate explicit command
(`tools/fixtures/generate.sh`) that reads breakdex-flutter read-only and
fails if the checkout is absent rather than fabricating fixtures.

#### Scenario: Fixtures absent
- GIVEN a checkout with `fixtures/` deleted
- WHEN `./verify.sh` runs
- THEN the conformance gate exits non-zero naming the missing fixtures
