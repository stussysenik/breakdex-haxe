package breakdex.domain;

/**
	The two state variables FSRS models memory with.

	Stability (S) is the number of days for retrievability to decay to the
	desired retention; difficulty (D) is a 1..10 scale of inherent hardness.

	They travel as one value because the algorithm only ever has both or
	neither: the oracle's `Card` carries `double? stability` and
	`double? difficulty` and branches on `stability == null && difficulty ==
	null`, which admits two half-initialized cards it has no defined behavior
	for. `Option<Memory>` deletes those two states.
**/
class Memory {
	public final stability:Float;
	public final difficulty:Float;

	public function new(stability:Float, difficulty:Float) {
		this.stability = stability;
		this.difficulty = difficulty;
	}
}
