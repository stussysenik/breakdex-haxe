package breakdex;

import breakdex.canonical.Canonical;
import breakdex.canonical.JsonObject;
import breakdex.canonical.JsonValue;
import breakdex.schema.Envelope;
import breakdex.schema.EnvelopeCodec;
import breakdex.schema.LearningState;
import breakdex.schema.LearningState.LearningStates;
import breakdex.schema.MoveCodec;
import breakdex.schema.Outcome;
import breakdex.schema.Rating;
import breakdex.schema.Rating.Ratings;
import breakdex.schema.ReviewEventCodec;
import haxe.Resource;
import haxe.ds.Option;

/**
	The conformance oracle replay (schema change, task 3.2).

	Fixtures are compiled in as `haxe.Resource`, not read from disk. That is
	deliberate on two counts: the JS target has no `Sys`/filesystem without
	extra libraries, and a missing fixture becomes a *compile* failure naming
	the file — louder than a runtime check, and impossible to skip.

	Every line printed is deterministic, so `verify.sh` proves cross-target
	byte parity by diffing this program's output from --interp, JS and C++.
**/
class Conformance {
	static var failures = 0;

	static function check(label:String, expected:String, actual:String):Void {
		if (expected == actual) {
			Out.println('ok   $label');
		} else {
			failures++;
			Out.println('FAIL $label');
			Out.println('     expected: $expected');
			Out.println('     actual:   $actual');
		}
	}

	/**
		Decode the envelope, decode its payload with `decodePayload`, re-encode
		both, and require the canonical bytes of the rebuilt record to equal the
		canonical bytes of the record we were handed.

		This is the whole conformance claim in one function: nothing is asserted
		about our internal shapes, only that a full decode/encode cycle is the
		identity on the oracle's own output.
	**/
	static function replay(entity:String, resourceName:String, decodePayload:JsonValue->Outcome<JsonValue>):Void {
		final text = Resource.getString(resourceName);
		if (text == null) {
			failures++;
			Out.println('FAIL $entity: fixture resource "$resourceName" is absent');
			return;
		}
		final records = Canonical.parse(text).aval;
		if (records.length == 0) {
			failures++;
			Out.println('FAIL $entity: fixture file holds no records');
			return;
		}
		for (record in records) {
			final o:JsonObject = cast record;
			final idNode = o.get("id");
			final label = '$entity ' + (idNode == null ? "<no id>" : idNode.sval);
			switch EnvelopeCodec.decode(record) {
				case Err(reason):
					failures++;
					Out.println('FAIL $label: envelope decode: $reason');
				case Ok(env):
					switch decodePayload(env.payload) {
						case Err(reason):
							failures++;
							Out.println('FAIL $label: payload decode: $reason');
						case Ok(reencoded):
							final rebuilt = EnvelopeCodec.encode(new Envelope(env.id, env.userId, env.updatedAt, env.clientOpId, reencoded));
							check(label, Canonical.serialize(record), Canonical.serialize(rebuilt));
					}
			}
		}
	}

	static function movePayload(v:JsonValue):Outcome<JsonValue> {
		return switch MoveCodec.decode(v) {
			case Ok(m): Ok(MoveCodec.encode(m));
			case Err(r): Err(r);
		}
	}

	static function reviewPayload(v:JsonValue):Outcome<JsonValue> {
		return switch ReviewEventCodec.decode(v) {
			case Ok(r): Ok(ReviewEventCodec.encode(r));
			case Err(r): Err(r);
		}
	}

	/** Task 2.2: the closed wire alphabets round-trip, independent of fixtures. **/
	static function unitRoundTrips():Void {
		for (s in [New, Learning, Mastery, Custom("FLOW")]) {
			final wire = LearningStates.toWire(s);
			check('learningState $wire', Std.string(s), Std.string(LearningStates.fromWire(wire)));
		}
		for (r in [Again, Hard, Good, Easy]) {
			final wire = Ratings.toWire(r);
			final back = switch Ratings.fromWire(wire) {
				case Some(v): Std.string(v);
				case None: "None";
			};
			check('rating $wire', Std.string(r), back);
		}
		// An index outside 0..3 is not a rating and must not be coerced into one.
		check('rating 4 refused', "None", switch Ratings.fromWire(4) {
			case Some(v): Std.string(v);
			case None: "None";
		});
	}

	/**
		Task 1.2 / D-V11: the value that upstream canonical could not carry.
		`Std.parseInt("1753660800000")` is `null` on --interp and the truncated
		`1314143232` on C++; through Int64 it is exact on every target, and this
		line is byte-compared across all three by verify.sh.
	**/
	static function int64Stability():Void {
		check('int64 ms-epoch', "1753660800000", Canonical.serialize(Canonical.parse("1753660800000")));
		check('int64 past 2^53', "9007199254740993", Canonical.serialize(Canonical.parse("9007199254740993")));
		check('int64 negative', "-1753660800000", Canonical.serialize(Canonical.parse("-1753660800000")));
	}

	static function main() {
		int64Stability();
		unitRoundTrips();
		replay("move", "moves", movePayload);
		replay("reviewEvent", "reviewEvents", reviewPayload);
		Out.println(failures == 0 ? "CONFORMANCE GREEN" : 'CONFORMANCE RED ($failures failing)');
	}
}
