package breakdex;

// The one target-conditional seam (foundation spec): JS has no Sys.
class Out {
	public static inline function println(s:String):Void {
		#if js
		js.Syntax.code("console.log({0})", s);
		#else
		Sys.println(s);
		#end
	}
}
