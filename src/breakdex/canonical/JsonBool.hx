package breakdex.canonical;

// Vendored from valoric/kernel/canonical (D7) — verbatim.
class JsonBool extends JsonValue {
	public var b:Bool;

	public function new(b:Bool) {
		super(JBool);
		this.b = b;
	}
}
