package breakdex.canonical;

import haxe.Int64;

// Vendored from valoric/kernel/canonical (D7). DEVIATION (D-V11): the two
// integer sites (`serialize` JInt, `parseNumber`) go through Int64 so a
// ms-since-epoch timestamp survives every target. Float refusal is upstream
// verbatim and still correct here: nothing on Breakdex's push path is a real.
class CanonicalError {
	public var path:String;
	public var msg:String;

	public function new(path:String, msg:String) {
		this.path = path;
		this.msg = msg;
	}

	public function toString():String {
		return 'at $path: $msg';
	}
}

class Canonical {
	public static function serialize(v:JsonValue):String {
		switch v.kind {
			case JObject:
				var obj:JsonObject = cast v;
				var keys = [for (k in obj.map.keys()) k];
				keys.sort(compareUtf8);
				var parts = [];
				for (k in keys) {
					parts.push(escapeString(k) + ":" + serialize(obj.map.get(k)));
				}
				return "{" + parts.join(",") + "}";
			case JArray:
				var arr:JsonArray = cast v;
				var parts = [for (item in arr.items) serialize(item)];
				return "[" + parts.join(",") + "]";
			case JString:
				var sval:JsonString = cast v;
				return escapeString(sval.s);
			case JInt:
				var ival:JsonInt = cast v;
				return Int64.toStr(ival.n);
			case JBool:
				var bval:JsonBool = cast v;
				return bval.b ? "true" : "false";
			case JNull:
				return "null";
		}
	}

	public static function compareUtf8(a:String, b:String):Int {
		var minLen = a.length < b.length ? a.length : b.length;
		var i = 0;
		while (i < minLen) {
			var ca = StringTools.fastCodeAt(a, i);
			var cb = StringTools.fastCodeAt(b, i);
			if (ca < cb)
				return -1;
			if (ca > cb)
				return 1;
			i++;
		}
		if (a.length < b.length)
			return -1;
		if (a.length > b.length)
			return 1;
		return 0;
	}

	static function escapeString(s:String):String {
		var buf = new StringBuf();
		buf.add('"');
		var i = 0;
		while (i < s.length) {
			var c = StringTools.fastCodeAt(s, i);
			switch c {
				case '"'.code:
					buf.add('\\"');
				case '\\'.code:
					buf.add('\\\\');
				case '\n'.code:
					buf.add('\\n');
				case '\r'.code:
					buf.add('\\r');
				case '\t'.code:
					buf.add('\\t');
				case c if (c < 0x20):
					buf.add('\\u');
					buf.add(StringTools.hex(c, 4));
				default:
					buf.addChar(c);
			}
			i++;
		}
		buf.add('"');
		return buf.toString();
	}

	public static function parse(s:String):JsonValue {
		var pos = {i: 0};
		var result = parseValue(s, pos, "$");
		skipWhitespace(s, pos);
		if (pos.i < s.length) {
			throw new CanonicalError('${pos.i}', 'unexpected trailing content').toString();
		}
		return result;
	}

	static function parseValue(s:String, pos:{i:Int}, path:String):JsonValue {
		skipWhitespace(s, pos);
		if (pos.i >= s.length)
			throw new CanonicalError(path, 'unexpected end of input').toString();
		return switch StringTools.fastCodeAt(s, pos.i) {
			case '{'.code: parseObject(s, pos, path);
			case '['.code: parseArray(s, pos, path);
			case '"'.code: parseString(s, pos);
			case c if (c == '-'.code || (c >= '0'.code && c <= '9'.code)): parseNumber(s, pos, path);
			case 't'.code: parseLiteral(s, pos, "true", new JsonBool(true));
			case 'f'.code: parseLiteral(s, pos, "false", new JsonBool(false));
			case 'n'.code: parseLiteral(s, pos, "null", new JsonNull());
			default: throw new CanonicalError(path, 'unexpected character').toString();
		}
	}

	static function parseObject(s:String, pos:{i:Int}, path:String):JsonValue {
		pos.i++;
		var map = new Map<String, JsonValue>();
		skipWhitespace(s, pos);
		if (pos.i < s.length && StringTools.fastCodeAt(s, pos.i) == '}'.code) {
			pos.i++;
			return new JsonObject(map);
		}
		while (true) {
			skipWhitespace(s, pos);
			if (pos.i >= s.length || StringTools.fastCodeAt(s, pos.i) != '"'.code) {
				throw new CanonicalError(path, 'expected string key').toString();
			}
			var key:JsonString = cast parseString(s, pos);
			skipWhitespace(s, pos);
			if (pos.i >= s.length || StringTools.fastCodeAt(s, pos.i) != ':'.code) {
				throw new CanonicalError(path, 'expected ":"').toString();
			}
			pos.i++;
			var val = parseValue(s, pos, '$path.${key.s}');
			map.set(key.s, val);
			skipWhitespace(s, pos);
			if (pos.i >= s.length)
				throw new CanonicalError(path, 'unexpected end in object').toString();
			var c = StringTools.fastCodeAt(s, pos.i);
			if (c == '}'.code) {
				pos.i++;
				break;
			}
			if (c == ','.code) {
				pos.i++;
				continue;
			}
			throw new CanonicalError(path, 'expected "," or "}"').toString();
		}
		return new JsonObject(map);
	}

	static function parseArray(s:String, pos:{i:Int}, path:String):JsonValue {
		pos.i++;
		var items:Array<JsonValue> = [];
		skipWhitespace(s, pos);
		if (pos.i < s.length && StringTools.fastCodeAt(s, pos.i) == ']'.code) {
			pos.i++;
			return new JsonArray(items);
		}
		var index = 0;
		while (true) {
			skipWhitespace(s, pos);
			var val = parseValue(s, pos, '$path[$index]');
			items.push(val);
			index++;
			skipWhitespace(s, pos);
			if (pos.i >= s.length)
				throw new CanonicalError(path, 'unexpected end in array').toString();
			var c = StringTools.fastCodeAt(s, pos.i);
			if (c == ']'.code) {
				pos.i++;
				break;
			}
			if (c == ','.code) {
				pos.i++;
				continue;
			}
			throw new CanonicalError(path, 'expected "," or "]"').toString();
		}
		return new JsonArray(items);
	}

	static function parseString(s:String, pos:{i:Int}):JsonValue {
		pos.i++;
		var buf = new StringBuf();
		while (pos.i < s.length) {
			var c = StringTools.fastCodeAt(s, pos.i);
			if (c == '"'.code) {
				pos.i++;
				break;
			}
			if (c == '\\'.code) {
				pos.i++;
				if (pos.i >= s.length)
					throw '${pos.i}: unexpected end in string escape';
				c = StringTools.fastCodeAt(s, pos.i);
				switch c {
					case '"'.code, '\\'.code, '/'.code:
						buf.addChar(c);
					case 'n'.code:
						buf.addChar('\n'.code);
					case 'r'.code:
						buf.addChar('\r'.code);
					case 't'.code:
						buf.addChar('\t'.code);
					case 'u'.code:
						var hex = s.substr(pos.i + 1, 4);
						pos.i += 4;
						var code = Std.parseInt("0x" + hex);
						if (code == null)
							throw '${pos.i}: invalid unicode escape';
						buf.addChar(code);
					default:
						throw '${pos.i}: invalid escape';
				}
			} else {
				buf.addChar(c);
			}
			pos.i++;
		}
		return new JsonString(buf.toString());
	}

	static function parseNumber(s:String, pos:{i:Int}, path:String):JsonValue {
		var start = pos.i;
		if (pos.i < s.length && StringTools.fastCodeAt(s, pos.i) == '-'.code)
			pos.i++;
		while (pos.i < s.length) {
			var c = StringTools.fastCodeAt(s, pos.i);
			if (c >= '0'.code && c <= '9'.code) {
				pos.i++;
				continue;
			}
			break;
		}
		if (pos.i < s.length && StringTools.fastCodeAt(s, pos.i) == '.'.code) {
			throw new CanonicalError(path, 'float unrepresentable in ledger v0').toString();
		}
		if (pos.i < s.length && (StringTools.fastCodeAt(s, pos.i) == 'e'.code || StringTools.fastCodeAt(s, pos.i) == 'E'.code)) {
			throw new CanonicalError(path, 'float unrepresentable in ledger v0').toString();
		}
		var numStr = s.substr(start, pos.i - start);
		var n:Int64;
		try {
			n = Int64.parseString(numStr);
		} catch (e:Dynamic) {
			throw new CanonicalError(path, 'invalid or out-of-range integer "$numStr"').toString();
		}
		return new JsonInt(n);
	}

	static function parseLiteral(s:String, pos:{i:Int}, expected:String, result:JsonValue):JsonValue {
		if (s.substr(pos.i, expected.length) == expected) {
			pos.i += expected.length;
			return result;
		}
		throw new CanonicalError('${pos.i}', 'expected "$expected"').toString();
	}

	static function skipWhitespace(s:String, pos:{i:Int}):Void {
		while (pos.i < s.length) {
			var c = StringTools.fastCodeAt(s, pos.i);
			if (c == ' '.code || c == '\t'.code || c == '\n'.code || c == '\r'.code) {
				pos.i++;
				continue;
			}
			break;
		}
	}
}
