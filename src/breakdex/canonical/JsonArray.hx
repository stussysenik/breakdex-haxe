package breakdex.canonical;

// Vendored from valoric/kernel/canonical (D7) — verbatim.
class JsonArray extends JsonValue {
	public var items:Array<JsonValue>;

	public function new(?items:Array<JsonValue>) {
		super(JArray);
		this.items = items != null ? items : [];
	}
}
