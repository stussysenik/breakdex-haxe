package breakdex.domain;

import haxe.ds.Option;

/**
	Where a card sits in the FSRS pipeline.

	The oracle (`fsrs` 2.0.1, `State` + `Card.step`) carries these as a
	three-value enum plus a separate `int? step`, with the invariant "step is
	null exactly when state is Review" upheld by convention and by six `!`
	assertions inside `reviewCard`. Here the step rides on the constructors
	that have one, so the invariant is the type and the assertions vanish.

	Oracle numbering (1/2/3) is preserved by `CardStates.toOracle` because the
	backend's derive and the Flutter `fsrsCards.fsrsState` column both key on
	it. Note that Breakdex's own DB uses 0 for "never reviewed" — that is
	*absence of a card*, not a state, and it is modelled here as
	`FsrsCard.memory == None`, not as a fourth constructor.
**/
enum CardState {
	Learning(step:Int);
	Review;
	Relearning(step:Int);
}

class CardStates {
	public static function toOracle(s:CardState):Int {
		return switch s {
			case Learning(_): 1;
			case Review: 2;
			case Relearning(_): 3;
		}
	}

	/**
		Partial on purpose: 0 and 4 are not states. `step` is ignored for
		`Review`, which has none.
	**/
	public static function fromOracle(v:Int, step:Int):Option<CardState> {
		return switch v {
			case 1: Some(Learning(step));
			case 2: Some(Review);
			case 3: Some(Relearning(step));
			case _: None;
		}
	}

	/**
		The step the oracle would report — `null` for Review. Returned as an
		Option so the absence is a value rather than a null.
	**/
	public static function step(s:CardState):Option<Int> {
		return switch s {
			case Learning(n): Some(n);
			case Relearning(n): Some(n);
			case Review: None;
		}
	}
}
