package breakdex.schema;

import breakdex.canonical.JsonValue;
import haxe.Int64;

/**
	The generic synced-record envelope (D2): exactly these five members, all
	final, none nullable. Identity and the LWW clock live here, never inside
	`payload` — mirroring how `breakdex-flutter`'s `SyncRecord` splits them out.

	`updatedAt` is ms-since-epoch as `Int64`: it does not fit `Int` on the C++
	or interp targets (see `breakdex.canonical.JsonValue`).
**/
class Envelope {
	public final id:EntityId;
	public final userId:UserId;
	public final updatedAt:Int64;
	public final clientOpId:ClientOpId;
	public final payload:JsonValue;

	public function new(id:EntityId, userId:UserId, updatedAt:Int64, clientOpId:ClientOpId, payload:JsonValue) {
		this.id = id;
		this.userId = userId;
		this.updatedAt = updatedAt;
		this.clientOpId = clientOpId;
		this.payload = payload;
	}
}
