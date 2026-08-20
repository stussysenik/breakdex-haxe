package breakdex.canonical;

import haxe.Int64;

/**
	Vendored from `~/Desktop/valoric/kernel/canonical/` (D7), repackaged
	`kernel.canonical` -> `breakdex.canonical`.

	ONE deviation from upstream, forced by this corpus and recorded as Track-B
	delta D-V11: `JInt` is backed by `haxe.Int64`, not `Int`. Upstream's `Int`
	cannot carry a ms-since-epoch timestamp — `Std.parseInt("1753660800000")`
	yields `null` on --interp, the correct value on JS, and the silently
	truncated `1314143232` on C++. Every Breakdex wire record carries at least
	one such timestamp (`createdAt`), so the upstream form is unusable here and
	its cross-target parity gate would not have caught the C++ corruption.

	Everything else is upstream verbatim, including the refusal of floats
	(`parseNumber`): no value on Breakdex's push path is a real (verified
	against `breakdex-flutter/lib/core/sync/codecs/`), so ledger-v0's refusal
	holds for M1. Reals appear only in the pull-only `fsrsCards` projection.
**/
class JsonValue {
	public var kind(default, null):JsonValueKind;

	public function new(kind:JsonValueKind) {
		this.kind = kind;
	}

	public function toString():String {
		return Canonical.serialize(this);
	}

	public function equals(other:JsonValue):Bool {
		return Canonical.serialize(this) == Canonical.serialize(other);
	}

	public var bval(get, never):Bool;

	function get_bval():Bool
		return (cast this : JsonBool).b;

	public var ival(get, never):Int64;

	function get_ival():Int64
		return (cast this : JsonInt).n;

	public var sval(get, never):String;

	function get_sval():String
		return (cast this : JsonString).s;

	public var aval(get, never):Array<JsonValue>;

	function get_aval():Array<JsonValue>
		return (cast this : JsonArray).items;

	public var oval(get, never):Map<String, JsonValue>;

	function get_oval():Map<String, JsonValue>
		return (cast this : JsonObject).map;

	public static function nullV():JsonValue
		return new JsonNull();

	public static function boolV(b:Bool):JsonValue
		return new JsonBool(b);

	public static function intV(i:Int64):JsonValue
		return new JsonInt(i);

	public static function stringV(s:String):JsonValue
		return new JsonString(s);

	public static function arrayV(a:Array<JsonValue>):JsonValue
		return new JsonArray(a);

	public static function objectV(o:Map<String, JsonValue>):JsonValue
		return new JsonObject(o);
}
