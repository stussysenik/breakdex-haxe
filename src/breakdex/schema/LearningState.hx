package breakdex.schema;

/**
	Learning state as it crosses the wire.

	The oracle (`breakdex-flutter/lib/core/models/learning_state.dart`) declares
	three built-in states with `dbValue` `NEW` / `LEARNING` / `MASTERY` — note
	the M0 scaffold had `learning` / `mastery` lower-cased, which was wrong.

	`moves.learningState` is a plain `String` column and `CustomLearningState`
	writes user-defined `dbValue`s into that same column, so the wire alphabet
	is open. A three-constructor enum would be a lie: it would silently destroy
	every custom state on round-trip. `Custom` closes the algebra over an open
	wire — still exhaustively matchable, still total, and exactly round-tripping.

	Divergence from the oracle, deliberate: Dart's `LearningState.fromString`
	upper-cases its input and coerces anything unrecognized to `newState`,
	silently relabelling a user's custom state as New. We preserve the value
	instead. Recorded in DOCS/VALORIC-DELTAS.md (D-V12) as a control the
	substrate should make impossible to write.
**/
enum LearningState {
	New;
	Learning;
	Mastery;
	Custom(dbValue:String);
}

class LearningStates {
	public static function toWire(s:LearningState):String {
		return switch s {
			case New: "NEW";
			case Learning: "LEARNING";
			case Mastery: "MASTERY";
			case Custom(dbValue): dbValue;
		}
	}

	/**
		Total: every string is a learning state. Unknown values become
		`Custom`, never a silent `New`.
	**/
	public static function fromWire(s:String):LearningState {
		return switch s {
			case "NEW": New;
			case "LEARNING": Learning;
			case "MASTERY": Mastery;
			case other: Custom(other);
		}
	}
}
