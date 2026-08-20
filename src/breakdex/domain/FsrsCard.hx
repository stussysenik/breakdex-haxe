package breakdex.domain;

import haxe.Int64;
import haxe.ds.Option;

/**
	A card's scheduling state — the local echo of what the server derives from
	the review-event log (D3). Never encoded, never pushed.

	Timestamps are ms since the Unix epoch, UTC, as `Int64`: 32-bit `Int` holds
	neither (see `breakdex.canonical.JsonValue`). `reps` and `lapses` are
	absent on purpose — the oracle's `FsrsService` tracks them outside the
	algorithm, they feed statistics rather than scheduling, and they belong to
	the store change.
**/
class FsrsCard {
	public final state:CardState;
	public final memory:Option<Memory>;
	public final dueMs:Int64;
	public final lastReviewMs:Option<Int64>;

	public function new(state:CardState, memory:Option<Memory>, dueMs:Int64, lastReviewMs:Option<Int64>) {
		this.state = state;
		this.memory = memory;
		this.dueMs = dueMs;
		this.lastReviewMs = lastReviewMs;
	}

	/**
		A card for an entity never reviewed: in the first learning step, no
		memory yet, due at the moment it was created.

		This is the oracle's `fsrsState == 0` row, which `_dbToFsrs` converts to
		`State.learning, step: 0` with no stability or difficulty.
	**/
	public static function fresh(dueMs:Int64):FsrsCard {
		return new FsrsCard(Learning(0), None, dueMs, None);
	}
}
