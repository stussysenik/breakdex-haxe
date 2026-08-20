package breakdex.canonical;

import haxe.Int64;

// Vendored from valoric/kernel/canonical (D7). DEVIATION (D-V11): `n` is
// Int64, not Int — see JsonValue.hx for the cross-target evidence.
class JsonInt extends JsonValue {
	public var n:Int64;

	public function new(n:Int64) {
		super(JInt);
		this.n = n;
	}
}
