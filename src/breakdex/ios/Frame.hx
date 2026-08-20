package breakdex.ios;

import breakdex.canonical.Canonical;
import breakdex.canonical.JsonArray;
import breakdex.canonical.JsonInt;
import breakdex.canonical.JsonObject;
import breakdex.canonical.JsonString;
import breakdex.canonical.JsonValue;

/**
	The spike's drawing algebra — deliberately the smallest thing that can put
	pixels on a simulator and still be a *value*.

	Data, not calls: a frame can be serialized, diffed and byte-compared across
	targets, which is the only reason "the same frame renders on iOS" is a
	checkable claim rather than a screenshot someone looked at. Geometry is
	integer; no float enters the artifact.

	`fill` is a literal `#rrggbb`. That is a spike decision, not a Face Law —
	tokens are M3 (D6), and putting a role name here would quietly make this
	module the origin of the design system.
**/
enum DrawCmd {
	DRect(x:Int, y:Int, w:Int, h:Int, fill:String);
	DText(x:Int, y:Int, size:Int, text:String, fill:String);
}

@:structInit class Frame {
	public var w:Int; // viewport, points, ints only
	public var h:Int;
	public var cmds:Array<DrawCmd>; // painter's order

	/** Canonical bytes, through the same emitter the wire schema is gated on. **/
	public static function ser(f:Frame):String {
		return Canonical.serialize(json(f));
	}

	public static function json(f:Frame):JsonValue {
		final m = new Map<String, JsonValue>();
		m.set("w", new JsonInt(f.w));
		m.set("h", new JsonInt(f.h));
		m.set("cmds", new JsonArray([for (c in f.cmds) cmdJson(c)]));
		return new JsonObject(m);
	}

	static function cmdJson(c:DrawCmd):JsonValue {
		final m = new Map<String, JsonValue>();
		switch c {
			case DRect(x, y, w, h, fill):
				m.set("c", new JsonString("rect"));
				m.set("x", new JsonInt(x));
				m.set("y", new JsonInt(y));
				m.set("w", new JsonInt(w));
				m.set("h", new JsonInt(h));
				m.set("fill", new JsonString(fill));
			case DText(x, y, size, text, fill):
				m.set("c", new JsonString("text"));
				m.set("x", new JsonInt(x));
				m.set("y", new JsonInt(y));
				m.set("size", new JsonInt(size));
				m.set("s", new JsonString(text));
				m.set("fill", new JsonString(fill));
		}
		return new JsonObject(m);
	}
}
