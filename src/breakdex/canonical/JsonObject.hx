package breakdex.canonical;

// Vendored from valoric/kernel/canonical (D7) — verbatim.
class JsonObject extends JsonValue {
	public var map:Map<String, JsonValue>;

	public function new(?map:Map<String, JsonValue>) {
		super(JObject);
		this.map = map != null ? map : new Map<String, JsonValue>();
	}

	public function keys():Iterator<String>
		return map.keys();

	public function get(key:String):Null<JsonValue>
		return map.get(key);
}
