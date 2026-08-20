package breakdex;

import breakdex.schema.LearningState;

/**
	Foundation smoke (M0): the tri-target parity canary. Kept deliberately
	tiny — the real conformance surface is `breakdex.Conformance`.
**/
class Main {
	static function main() {
		// `fromWire` is total now: the wire alphabet is open (custom learning
		// states are user-defined dbValues in the same column), so an
		// unrecognized value round-trips as Custom rather than collapsing to New.
		for (s in [New, Learning, Mastery, Custom("FLOW")]) {
			final wire = LearningStates.toWire(s);
			Out.println('$wire -> ' + Std.string(LearningStates.fromWire(wire)));
		}
	}
}
