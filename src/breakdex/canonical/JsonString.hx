package breakdex.canonical;

// Vendored from valoric/kernel/canonical (D7) — verbatim.
class JsonString extends JsonValue {
	public var s:String;

	public function new(s:String) {
		super(JString);
		this.s = s;
	}
}
