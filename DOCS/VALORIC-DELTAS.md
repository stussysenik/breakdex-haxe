# Valoric Deltas — what Breakdex forces the substrate to grow

Track B ledger. Each delta is a capability Breakdex requires that Valoric
(`~/Desktop/valoric`) lacks today. Each should land in Valoric as its own
`openspec/changes/<name>/` proposal (one subsystem per change, per Valoric's
rules), plus a `breakdex` corpus document in `kernel/corpus/` so
representability is measured, not asserted. Statuses here mirror what this
repo has proven a need for; promotion happens in Valoric's DECISIONS.md.

## D-V1 · Media/asset kind
Valoric's IR has no media kind (the `gallery.json` corpus doc was refused).
Breakdex is video-first: every core flow renders video, thumbnails, photos.
Needs: an asset value kind referencing content-addressed blobs (SHA-256 —
Valoric already content-addresses ops/versions; extend the same discipline to
media), a manifest record (size, mime, duration, dims, tombstone), and a
`DImage`-class draw command in the Backend algebra.

## D-V2 · Navigation / screens
The IR has no routes or screens; the workbench's pages are chrome. Breakdex
has a 5-tab shell, nested stacks, and modal routes. Needs: a navigation node
kind (closed set: tab shell / stack push / modal) so screen topology is IR
data, foldable and diffable like everything else.

## D-V3 · Scrolling + virtualized collections
`NEach` (repeater) is mid-flight (data change 14/29) and layout is single-pass
integer H/V stacks. Breakdex's library is hundreds of video cards. Needs:
scroll containers in `Project.hx` layout, viewport culling in the DrawCmd
scene, and `NEach` finished with keyed identity (Valoric already refuses
positional paths — good, keep that).

## D-V4 · Text wrapping + real typography
`DText` draws single runs; no wrap/shaping. Breakdex renders notes, jots,
multi-line titles. Needs: measured, wrapped text in the layout pass, with the
type scale staying token-law.

## D-V5 · Gesture algebra
Drag is a known live defect (pointer-up commits nothing); Breakdex needs tap,
long-press, drag-reorder (combo steps), swipe, and shake (Party mode). Needs:
a closed gesture→Op algebra at the seam — gestures produce typed events, never
imperative callbacks.

## D-V6 · Motion clock
`Play` increments every TInt per frame — a stand-in. Breakdex's motion doctrine
(two families: Fluid 70–240ms curves, Morph springs; budget-gated bounce) is
exactly the shape Valoric wants: motion as tokens + a kernel clock, not
engine complexity. Needs: deterministic kernel time source and motion
properties in the token registry.

## D-V7 · Typed FFI / capability registry
Valoric names typed-FFI as its extension boundary but hasn't built it.
Breakdex-flutter's `CapabilityRegistry` (capability-keyed method channels:
video export, Photos album, iCloud, Vision pose) is a shipped design to adopt:
capabilities as registry entries with closed request/response types — infinity
in registries, kernel stays small.

## D-V8 · Metal/iOS backend
The Backend seam has only Canvas2D; roadmap names WebGL → WebGPU → Metal.
Breakdex-haxe M5 builds the Metal + UIKit host via hxcpp, which is the first
non-web projection of the DrawCmd algebra — the strongest possible proof the
seam is real. Upstream whatever the seam forces (frame pacing, texture/asset
upload, HiDPI integer geometry).

## D-V9 · Sync hardening
Valoric sync is loopback HTTP/1.1, no TLS, no auth, version-hash recipe
unspecced (its own flagged ship blocker). Breakdex's sync contract (cursor
pull, clientOpId idempotency, LWW + tombstones, append-only event log with
server-derived projections) is a production-proven instance of Valoric's own
ledger philosophy — adopt its semantics for the hosted sync tier.

## D-V10 · Breakdex corpus document
Add `kernel/corpus/breakdex.json`: the move-library screen (category grid →
scrolling card list → detail with video + notes + FSRS state). Score
representability honestly; today it should score near zero — that is the
point. The corpus number becomes the substrate's progress meter against a
real app.

---

The deltas below were forced by implementing the `schema` change (M1) and are
different in kind from D-V1…D-V10: those are *capabilities Valoric lacks*,
these are **existing Valoric code that is wrong or under-gated against a real
app's data**. They are the cheapest and most urgent to land, because each one
is a defect the substrate currently ships.

## D-V11 · Canonical JSON cannot represent a timestamp
`kernel/canonical/JsonInt.hx` backs `JInt` with Haxe `Int` — 32-bit on the
interp and C++ targets. A ms-since-epoch value does not fit, and it fails a
*different way on each target*:

| target     | `Std.parseInt("1753660800000")` |
| ---------- | ------------------------------- |
| `--interp` | `null` (parse failure)          |
| JS         | `1753660800000` (correct)       |
| C++        | `1314143232` (**silent truncation**) |

Every synced Breakdex record carries at least one such value (`createdAt`,
`updatedAt`, `archivedAt`, `videoCreationDate`, `reviewedAt`). This is not an
edge case — it is *every record of a real app*. Note also that the Flutter app
already hit the neighbouring limit and worked around it by hand:
`videoFileSize` is carried as a lossless decimal *string* because a `BigInt`
is neither JSON-encodable nor exact past 2^53. Two independent codebases
reaching for the same workaround is the signal.

Fix: back `JInt` with `haxe.Int64` (`Int64.toStr` / `Int64.parseString`), which
this repo has proven exact and byte-identical on all three targets. It is a
two-site change and preserves every existing value. The float refusal in
`parseNumber` is *correct* and should stay (see D7's outcome: no real crosses a
client's push path).

## D-V12 · Cross-target parity gates must bind every target they claim
The C++ truncation above is the interesting part: it is silent. No throw, no
`null` — a wrong number, downstream of which everything still "works". A gate
that compares `--interp` against JS would go green while C++ quietly corrupted
every clock in the ledger, and this repo's own M0 gate had exactly that shape
(it built C++ but ran only interp and JS, and said so honestly in its
"not proven" line — which is how the hole stayed visible long enough to find).

Valoric's byte-parity discipline is right; the gates need to actually *run*
every target they name, and a gate that cannot must print the target it did not
prove. Cheap to fix, and it is the control that would have caught D-V11 the day
it was written.

## D-V13 · Closed algebra must not mean silent coercion at an open boundary
Valoric's canon says "closed algebra, invalid states unrepresentable" — right
for the kernel, but a wire boundary is not the kernel, and applying it
naively *destroys user data*.

Concretely: `moves.learningState` is a plain `String` column, and Breakdex lets
users define their own states (`CustomLearningState.dbValue`) that land in that
same column. Dart's `LearningState.fromString` matches three built-ins and
falls through to `_ => newState` — so a user's "FLOW" state silently becomes
"New" on any path that round-trips it. A three-constructor Haxe enum would
reproduce that bug with more ceremony.

The resolution is a fourth constructor, `Custom(dbValue:String)`: still a closed
algebra, still exhaustively matchable, but total over an open alphabet and
exactly round-tripping (fixture `move-custom-state` proves it). The substrate
should make this the *default shape* for any decoder over an externally-owned
alphabet — an unrecognized value is preserved and marked, never mapped onto a
neighbouring valid one. "Unrepresentable" must mean the type refuses to hold
the value, never that the decoder quietly picks a different one.

## D-V14 · Schema evolution and the observable update path
Not yet forced by code here, but forced by the shape of the problem, and the
one where a production app most obviously needs controls the substrate lacks.

Breakdex's contract already carries the pieces in an ad-hoc way: append-only
review events with server-derived projections (D3), `clientOpId` idempotency,
LWW by `updatedAt`, tombstones instead of hard deletes. That is Valoric's own
ledger philosophy, already shipped and load-bearing on real user data — so the
substrate should adopt the *semantics*, not just the vocabulary (this is D-V9
seen from the schema side rather than the transport side).

What is missing is the evolution story. A shipped app updates its data shape
while old records, old clients, and queued writes all still exist, so the
substrate needs, as first-class kernel concepts rather than app-level
convention:

- a **version on the wire record**, so a decoder knows which shape it is
  reading rather than inferring it from which keys happen to be present;
- **forward-only, replayable migrations** over the ledger, with the old shape
  kept, since a fold over an append-only log is exactly what makes a migration
  testable from any historical state;
- **decode outcomes that are values, not throws** (`Outcome`/`Err` as used in
  `breakdex.schema`), so a record from a newer client degrades to a visible
  "cannot read this yet" instead of crashing a client or being dropped;
- **projections as the read model** — what a screen shows is a fold over
  current state plus history, which is also what makes an honest "ghost"
  possible: a record known to exist whose bytes are not here yet is a
  representable state, not a spinner.

The corpus test for this (see D-V10) is not "can the IR draw the library
screen" but "can it draw the library screen *while a migration is mid-flight
and three assets are unmaterialized*" — which is the state a real app is in
most of the time.

## D-V15 · hxcpp cannot build an arm64 iOS-simulator slice
A toolchain gap, not a substrate one — but it blocks Valoric on iOS exactly as
it blocks Breakdex, and it is invisible until the moment someone tries, which
is the reason to record it now rather than at M5.

hxcpp 4.3.2 (the current release) hardcodes the simulator architectures in
`toolchain/iphonesim-toolchain.xml`:

```
<flag value="i386"   unless="HXCPP_M64"/>
<flag value="x86_64" if="HXCPP_M64"/>
```

There is no `HXCPP_ARM64` branch, although `iphoneos-toolchain.xml` (device)
and `watchsimulator-toolchain.xml` both have one. Every simulator on an Apple
Silicon host is arm64, so out of the box the produced archive is x86_64-only
and cannot link into a simulator app — a Haxe program simply does not reach a
modern iOS simulator.

The repo-local workaround, proven in `ios-spike` task 1.1, adds rather than
replaces, which is what makes it safe:

```
@:buildXml('<compiler id="iPhoneSim"><flag value="-arch"/><flag value="arm64"/></compiler>')
haxe ... -D iphonesim -D HXCPP_M64 -D static_link -D NO_PRECOMPILED_HEADERS
```

It rests on three properties worth stating, because a naive fix breaks on each:
`case "compiler"` in hxcpp's `BuildTool` calls `createCompiler(el, mCompiler)`,
so a second `<compiler>` element *extends* the first — re-declaring the id does
not discard the sysroot or version-min already set. clang accepts two `-arch`
flags for a `-c` compile and emits a universal object, so the unwanted x86_64
need not be removed (it cannot be, repo-locally). And clang refuses
precompiled-header output with multiple architectures, so PCH must be disabled
through hxcpp's own `unless="NO_PRECOMPILED_HEADERS"` switch.

The cost is a dead x86_64 slice in every archive. The real fix is upstream — one
`<flag value="arm64" if="HXCPP_ARM64"/>` line, mirroring the watch simulator
toolchain — and until it lands, any Valoric iOS target needs the same three
defines. Recorded so the substrate's iOS story starts from a known floor rather
than rediscovering this.

## D-V16 · Determinism has a floor, and it is not the ledger

Valoric's parity discipline says the same program produces the same bytes on
`--interp`, JS and C++. That holds for everything the substrate carries today,
because everything it carries today is integers and strings. Porting FSRS
(change `domain-fsrs`) is the first time a real number is load-bearing, and it
draws a line the substrate has not had to see:

**`Math.exp` and `Math.pow` are not one function.** They are V8's on JS, the
system libm's on C++, and the eval loop's on `--interp`. None of the three
promises a correctly-rounded result, and they are not required to agree in the
last bit. A gate that demands byte-identical reals across targets is therefore
testing the host's math library, not the program.

The resolution used here generalizes, and Valoric should adopt it rather than
rediscover it:

- **Stratify the gate by observability.** The values a user sees and a peer
  must agree on — the due timestamp, the card state, the step, the fuzz bounds
  — are integers produced by rounding, and those are compared *exactly*, on all
  three targets and against the oracle. The reals behind them are compared to a
  relative `1e-9`. `verify.sh` gate 8 prints the residue as unproven.
- **Never print a real into a byte-compared stream.** The parity diff is over
  the gate's stdout; a real's decimal form is precisely the thing that may
  differ. The FSRS gate prints verdicts and integers only.
- **The rounding boundary is the contract.** Divergence matters only where a
  real crosses into an integer. `1e-9` of stability moves an interval's day
  count only if the unrounded value sits within `1e-9` of a `.5` boundary —
  vanishingly rare, and not silent when it happens, because the day count is
  compared exactly.

This is the same shape as D-V11: the substrate's guarantee was stated for a
data domain it had not yet met. There the fix was a wider integer; here it is a
gate that says what it proves. Both are cheap *before* a subsystem depends on
the overstated guarantee and expensive after.

Related: D7 in `DOCS/DECISIONS.md` still stands unpromoted, and this change did
not need it — no real crosses the wire here either. When `FsrsCardCodec` lands
and reals must be *decoded*, this delta is the reason a canonical float form
should be specified by its parse, not by its print.

## D-V17 · Randomness belongs to the caller, not the algorithm

`fsrs` 2.0.1's `Scheduler` owns a `math.Random` and applies interval fuzz
inside `reviewCard`. One field makes the package's central function
nondeterministic, and the cost is visible in the package itself: it ships a
`@visibleForTesting` `Scheduler.customRandom` constructor whose only purpose is
to claw the determinism back for tests.

The port splits it (D8): `Scheduler.schedule` is total and pure and returns the
unfuzzed card plus a `FuzzWindow`; `Fuzz.apply(cfg, scheduled, roll)` is pure
in a roll the caller supplies. Nothing is lost — the composition of the two is
the original — and three things are gained: the scheduler is testable without a
back door, the fuzz window becomes an inspectable value (the golden fixture
pins its bounds by driving the oracle with stub rolls, so no bound is
hand-authored), and a caller that wants no jitter expresses that by not calling
`apply` rather than by flipping a config flag.

The generalization for the substrate: **a pure core must not own a source of
nondeterminism — clock, RNG, or environment — even a convenient one.** Where
the substrate provides such a source, it should provide it as a value the
caller passes in. Valoric's ledger discipline already assumes this for time;
the same rule needs stating for randomness before the first engine feature
wants a jitter, a sample, or a shuffle.
