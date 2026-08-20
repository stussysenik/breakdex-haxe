package breakdex.schema;

import breakdex.canonical.JsonObject;
import breakdex.canonical.JsonValue;
import haxe.Int64;
import haxe.ds.Option;

/**
	Field readers over a decoded JSON object.

	`opt*` distinguishes "absent" from "present and null" nowhere on purpose:
	the Dart codecs emit every key explicitly with `null` for absent, and a
	pulled record may legitimately omit a key added by a later app version.
	Both collapse to `None` — the same value the encoder writes back as
	`null`, so the round-trip is stable either way.
**/
class Decode {
	public static function object(v:JsonValue, what:String):JsonObject {
		return switch v.kind {
			case JObject: cast v;
			case _: throw new DecodeFail('$what: expected object, got ${v.kind}');
		}
	}

	static function present(o:JsonObject, key:String):Null<JsonValue> {
		final v = o.get(key);
		if (v == null)
			return null;
		return switch v.kind {
			case JNull: null;
			case _: v;
		}
	}

	public static function str(o:JsonObject, key:String):String {
		final v = present(o, key);
		if (v == null)
			throw new DecodeFail('$key: required, was absent or null');
		return switch v.kind {
			case JString: v.sval;
			case k: throw new DecodeFail('$key: expected string, got $k');
		}
	}

	public static function optStr(o:JsonObject, key:String):Option<String> {
		final v = present(o, key);
		if (v == null)
			return None;
		return switch v.kind {
			case JString: Some(v.sval);
			case k: throw new DecodeFail('$key: expected string or null, got $k');
		}
	}

	public static function i64(o:JsonObject, key:String):Int64 {
		final v = present(o, key);
		if (v == null)
			throw new DecodeFail('$key: required, was absent or null');
		return switch v.kind {
			case JInt: v.ival;
			case k: throw new DecodeFail('$key: expected integer, got $k');
		}
	}

	public static function optI64(o:JsonObject, key:String):Option<Int64> {
		final v = present(o, key);
		if (v == null)
			return None;
		return switch v.kind {
			case JInt: Some(v.ival);
			case k: throw new DecodeFail('$key: expected integer or null, got $k');
		}
	}

	/** Small counts only — narrows to Int and refuses anything that would not survive. **/
	public static function intOr(o:JsonObject, key:String, dflt:Int):Int {
		final v = present(o, key);
		if (v == null)
			return dflt;
		return switch v.kind {
			case JInt:
				final n = v.ival;
				// Same test Int64.toInt uses, run first so the failure is a
				// typed DecodeFail naming the key rather than a bare throw.
				if (n.high != n.low >> 31)
					throw new DecodeFail('$key: integer out of 32-bit range');
				Int64.toInt(n);
			case k: throw new DecodeFail('$key: expected integer, got $k');
		}
	}
}
