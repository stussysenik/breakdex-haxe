package breakdex.schema;

import haxe.ds.Option;

/**
	A review rating. Closed — unlike `LearningState`, the alphabet really is
	fixed: the backend's FSRS derive keys on the rating's *declaration index*
	(0=again … 3=easy), not its label, so a fourth value could not be scheduled
	even if one were written.
**/
enum Rating {
	Again;
	Hard;
	Good;
	Easy;
}

class Ratings {
	public static function toWire(r:Rating):Int {
		return switch r {
			case Again: 0;
			case Hard: 1;
			case Good: 2;
			case Easy: 3;
		}
	}

	public static function fromWire(i:Int):Option<Rating> {
		return switch i {
			case 0: Some(Again);
			case 1: Some(Hard);
			case 2: Some(Good);
			case 3: Some(Easy);
			case _: None;
		}
	}
}
