package breakdex;

import breakdex.canonical.Canonical;
import breakdex.canonical.JsonObject;
import breakdex.canonical.JsonValue;
import breakdex.domain.CardState.CardStates;
import breakdex.domain.FsrsCard;
import breakdex.domain.Fuzz;
import breakdex.domain.SchedulerConfig;
import breakdex.domain.Scheduler;
import breakdex.schema.Rating;
import breakdex.schema.Rating.Ratings;
import haxe.Int64;
import haxe.Resource;
import haxe.ds.Option;

/**
	FSRS oracle replay (domain-fsrs change, task 4.1).

	Replays the committed review script through `Scheduler.schedule` and
	compares every step against `fixtures/fsrs_steps.json`, which is the output
	of the real `fsrs` 2.0.1 package. Like the wire conformance, the fixture is
	compiled in as a `haxe.Resource`: JS has no filesystem, and a deleted
	fixture becomes a compile error naming the file.

	The comparison is stratified, because it must be honest about what is
	provable. `state`, `step`, `dueMs` and the fuzzed due timestamps are
	compared **exactly** — every one of them is an integer the user sees and
	the server must agree on. `stability` and `difficulty` are compared to a
	relative `1e-9`, because they come out of `Math.exp` and `Math.pow`, whose
	last bit is a property of three different libm implementations (V8, the
	system library, the eval loop) and not of this codebase.

	Consequently only verdicts and integers are printed, never a real — the
	output has to be byte-identical across targets for the parity diff, and a
	real's decimal form is exactly the thing that is not.
**/
class FsrsConformance {
	static var failures = 0;

	/** Reals must agree to within this, relative to the expected magnitude. */
	static inline final TOLERANCE = 1e-9;

	static function ok(label:String):Void {
		Out.println('ok   $label');
	}

	static function fail(label:String, detail:String):Void {
		failures++;
		Out.println('FAIL $label');
		Out.println('     $detail');
	}

	static function checkInt(label:String, expected:Int64, actual:Int64):Void {
		if (expected == actual)
			ok(label);
		else
			fail(label, 'expected ${Int64.toStr(expected)}, actual ${Int64.toStr(actual)}');
	}

	static function checkReal(label:String, expected:Float, actual:Float):Void {
		final scale = expected < 0 ? -expected : expected;
		final diff = expected > actual ? expected - actual : actual - expected;
		if (diff <= TOLERANCE * (scale > 1.0 ? scale : 1.0))
			ok(label);
		else
			// Printed only on the failing path, which exits before the parity
			// diff runs — so a real's decimal form never reaches a compared file.
			fail(label, 'diverged beyond $TOLERANCE (expected ~${Std.string(expected)}, actual ~${Std.string(actual)})');
	}

	static function field(o:JsonObject, key:String):JsonValue {
		final v = o.get(key);
		if (v == null)
			throw 'fixture is missing the key "$key"';
		return v;
	}

	/** Reals ride in the fixture as decimal strings — canonical refuses floats (D7). */
	static function real(v:JsonValue):Float {
		return Std.parseFloat(v.sval);
	}

	static function config(o:JsonObject):SchedulerConfig {
		return new SchedulerConfig([for (p in field(o, "parameters").aval) real(p)], real(field(o, "desiredRetention")),
			[for (s in field(o, "learningStepsMs").aval) s.ival], [for (s in field(o, "relearningStepsMs").aval) s.ival],
			Int64.toInt(field(o, "maximumIntervalDays").ival));
	}

	/**
		`SchedulerConfig.breakdexDefaults()` must be the settings the oracle was
		driven with — exactly, including the 21 parameters. These are constants
		on both sides, so the comparison is exact rather than toleranced.
	**/
	static function configAgrees(oracle:SchedulerConfig, ours:SchedulerConfig):Void {
		checkInt("defaults maximumIntervalDays", Int64.ofInt(oracle.maximumIntervalDays), Int64.ofInt(ours.maximumIntervalDays));
		exact("defaults desiredRetention", oracle.desiredRetention, ours.desiredRetention);
		steps("defaults learningStepsMs", oracle.learningStepsMs, ours.learningStepsMs);
		steps("defaults relearningStepsMs", oracle.relearningStepsMs, ours.relearningStepsMs);
		if (oracle.parameters.length != ours.parameters.length) {
			fail("defaults parameters", 'expected ${oracle.parameters.length} parameters, actual ${ours.parameters.length}');
			return;
		}
		for (i in 0...oracle.parameters.length)
			exact('defaults parameters[$i]', oracle.parameters[i], ours.parameters[i]);
	}

	static function exact(label:String, expected:Float, actual:Float):Void {
		if (expected == actual)
			ok(label);
		else
			fail(label, 'constants must match the oracle exactly (expected ~${Std.string(expected)}, actual ~${Std.string(actual)})');
	}

	static function steps(label:String, expected:Array<Int64>, actual:Array<Int64>):Void {
		if (expected.length != actual.length) {
			fail(label, 'expected ${expected.length} steps, actual ${actual.length}');
			return;
		}
		for (i in 0...expected.length)
			checkInt('$label[$i]', expected[i], actual[i]);
	}

	static function replay():Void {
		final text = Resource.getString("fsrsSteps");
		if (text == null) {
			fail("fsrs fixture", 'resource "fsrsSteps" is absent');
			return;
		}
		final doc:JsonObject = cast Canonical.parse(text);
		final cfg = config(cast field(doc, "config"));
		final rolls = [for (r in field(doc, "rolls").aval) real(r)];
		final steps = field(doc, "steps").aval;

		if (steps.length == 0) {
			fail("fsrs fixture", "holds no steps");
			return;
		}

		// The replay uses the fixture's own config so it stays honest if the
		// oracle's settings ever change — which leaves `breakdexDefaults()`
		// itself unproven unless it is compared here. Without this, the
		// constants could silently drift away from `FsrsSettings.defaults`.
		configAgrees(cfg, SchedulerConfig.breakdexDefaults());

		// The oracle's starting point: a card for an entity never reviewed.
		var card = FsrsCard.fresh(field(doc, "startDueMs").ival);

		var i = 0;
		for (node in steps) {
			final s:JsonObject = cast node;
			final label = 'fsrs step $i';
			i++;

			final rating = switch Ratings.fromWire(Int64.toInt(field(s, "rating").ival)) {
				case Some(r): r;
				case None:
					fail(label, "fixture carries a rating index outside 0..3");
					return;
			}

			final scheduled = Scheduler.schedule(cfg, card, rating, field(s, "reviewAtMs").ival);
			final got = scheduled.card;

			checkInt('$label state', field(s, "state").ival, Int64.ofInt(CardStates.toOracle(got.state)));

			// The oracle writes `null` for a Review card's step; `CardStates.step`
			// returns `None` for exactly that state, so the two absences must line up.
			final expectedStep = field(s, "step");
			final gotStep = CardStates.step(got.state);
			switch [expectedStep.kind, gotStep] {
				case [JNull, None]: ok('$label step absent');
				case [JNull, Some(n)]: fail('$label step', 'expected absent, actual $n');
				case [_, None]: fail('$label step', 'expected ${Int64.toStr(expectedStep.ival)}, actual absent');
				case [_, Some(n)]: checkInt('$label step', expectedStep.ival, Int64.ofInt(n));
			}

			checkInt('$label dueMs', field(s, "dueMs").ival, got.dueMs);

			switch got.memory {
				case None: fail('$label memory', "the scheduler left the card with no memory");
				case Some(m):
					checkReal('$label stability', real(field(s, "stability")), m.stability);
					checkReal('$label difficulty', real(field(s, "difficulty")), m.difficulty);
			}

			// The fuzz window is never hand-authored: each expected timestamp is
			// the oracle's own, taken with a stub Random returning this roll.
			final fuzzed = field(s, "fuzzedDueMs").aval;
			var r = 0;
			while (r < rolls.length && r < fuzzed.length) {
				checkInt('$label fuzz roll $r', fuzzed[r].ival, Fuzz.apply(cfg, scheduled, rolls[r]).dueMs);
				r++;
			}

			card = got;
		}
	}

	/**
		Properties that hold for every input, not just the scripted ones, and
		that the fixture cannot express.
	**/
	static function invariants():Void {
		final cfg = SchedulerConfig.breakdexDefaults();
		final t0 = Int64.ofInt(0);

		// Totality: a Review or Relearning card with no memory is constructible
		// here and throws in the oracle. It must schedule, not crash.
		for (state in [breakdex.domain.CardState.Review, breakdex.domain.CardState.Relearning(0)]) {
			final orphan = new FsrsCard(state, None, t0, None);
			final out = Scheduler.schedule(cfg, orphan, Good, t0);
			switch out.card.memory {
				case Some(_): ok('memoryless ${Std.string(state)} schedules');
				case None: fail('memoryless ${Std.string(state)}', "no memory after scheduling");
			}
		}

		// Determinism: the same call twice is the same answer.
		final card = FsrsCard.fresh(t0);
		final a = Scheduler.schedule(cfg, card, Good, t0);
		final b = Scheduler.schedule(cfg, card, Good, t0);
		checkInt("determinism dueMs", a.card.dueMs, b.card.dueMs);

		// An unreviewed card cannot be recalled.
		checkInt("fresh retrievability is zero", Int64.ofInt(0), Int64.ofInt(Std.int(Scheduler.retrievability(cfg, card, t0) * 1000000)));

		// Empty learning steps graduate immediately, whatever the rating.
		final noSteps = new SchedulerConfig(SchedulerConfig.defaultParameters(), 0.85, [], [], 36500);
		for (rating in [Again, Hard, Good, Easy]) {
			final out = Scheduler.schedule(noSteps, FsrsCard.fresh(t0), rating, t0);
			switch out.card.state {
				case Review: ok('empty steps graduate on ${Std.string(rating)}');
				case other: fail('empty steps on ${Std.string(rating)}', 'expected Review, actual ${Std.string(other)}');
			}
		}

		// The fuzz window exists on exactly the Review outcomes, and only when
		// the interval reached 2.5 days.
		for (rating in [Again, Hard, Good, Easy]) {
			final out = Scheduler.schedule(cfg, FsrsCard.fresh(t0), rating, t0);
			final isReview = switch out.card.state {
				case Review: true;
				case _: false;
			};
			final windowed = switch out.fuzz {
				case DayWindow(_, _): true;
				case NoFuzz: false;
			};
			if (windowed && !isReview)
				fail('fuzz pairing ${Std.string(rating)}', "a non-Review outcome carried a fuzz window");
			else
				ok('fuzz pairing ${Std.string(rating)}');
		}

		// Oracle state numbering round-trips, and nothing outside 1..3 is a state.
		for (v in [1, 2, 3]) {
			final back = switch CardStates.fromOracle(v, 0) {
				case Some(st): CardStates.toOracle(st);
				case None: -1;
			};
			checkInt('oracle state $v round-trips', Int64.ofInt(v), Int64.ofInt(back));
		}
		for (v in [0, 4]) {
			switch CardStates.fromOracle(v, 0) {
				case None: ok('oracle state $v refused');
				case Some(_): fail('oracle state $v', "was accepted, but is not a state");
			}
		}
	}

	static function main() {
		invariants();
		replay();
		Out.println(failures == 0 ? "FSRS CONFORMANCE GREEN" : 'FSRS CONFORMANCE RED ($failures failing)');
	}
}
