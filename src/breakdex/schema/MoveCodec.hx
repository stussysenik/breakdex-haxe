package breakdex.schema;

import breakdex.canonical.JsonObject;
import breakdex.canonical.JsonValue;
import breakdex.schema.LearningState.LearningStates;
import haxe.Int64;
import haxe.ds.Option;

/**
	Move payload codec. Exact inverse pair against
	`breakdex-flutter/lib/core/sync/codecs/move_codec.dart`.

	`encode` writes all seventeen keys unconditionally, `null` for `None` —
	the Dart map literal does the same. Omitting absent keys would still parse
	on the far side but would not be byte-equal, and byte-equality *is* the
	conformance claim (D2).
**/
class MoveCodec {
	static inline function s(o:Option<String>):JsonValue
		return switch o {
			case Some(v): JsonValue.stringV(v);
			case None: JsonValue.nullV();
		};

	static inline function n(o:Option<Int64>):JsonValue
		return switch o {
			case Some(v): JsonValue.intV(v);
			case None: JsonValue.nullV();
		};

	public static function encode(m:Move):JsonValue {
		final map = new Map<String, JsonValue>();
		map.set("name", JsonValue.stringV(m.name));
		map.set("learningState", JsonValue.stringV(LearningStates.toWire(m.learningState)));
		map.set("category", JsonValue.stringV(m.category));
		map.set("videoPath", s(m.videoPath));
		map.set("originalVideoName", s(m.originalVideoName));
		map.set("managedAlbumAssetId", s(m.managedAlbumAssetId));
		map.set("managedAlbumFilename", s(m.managedAlbumFilename));
		map.set("managedAlbumName", s(m.managedAlbumName));
		map.set("notes", s(m.notes));
		map.set("imagePaths", s(m.imagePaths));
		map.set("contentHash", s(m.contentHash));
		map.set("count", JsonValue.intV(Int64.ofInt(m.count)));
		map.set("videoFileSize", s(m.videoFileSize));
		map.set("archivedAt", n(m.archivedAt));
		map.set("archiveReason", s(m.archiveReason));
		map.set("videoCreationDate", n(m.videoCreationDate));
		map.set("createdAt", JsonValue.intV(m.createdAt));
		return JsonValue.objectV(map);
	}

	public static function decode(v:JsonValue):Outcome<Move> {
		try {
			final o:JsonObject = Decode.object(v, "move");
			return Ok(new Move(Decode.str(o, "name"), LearningStates.fromWire(Decode.str(o, "learningState")), Decode.str(o, "category"),
				Decode.optStr(o, "videoPath"), Decode.optStr(o, "originalVideoName"), Decode.optStr(o, "managedAlbumAssetId"),
				Decode.optStr(o, "managedAlbumFilename"), Decode.optStr(o, "managedAlbumName"), Decode.optStr(o, "notes"),
				Decode.optStr(o, "imagePaths"), Decode.optStr(o, "contentHash"),
				// Dart: `(json['count'] as num?)?.toInt() ?? 4` — the beat count
				// of a move, defaulted rather than required.
				Decode.intOr(o, "count", 4), Decode.optStr(o, "videoFileSize"), Decode.optI64(o, "archivedAt"), Decode.optStr(o, "archiveReason"),
				Decode.optI64(o, "videoCreationDate"), Decode.i64(o, "createdAt")));
		} catch (e:DecodeFail) {
			return Err(e.reason);
		}
	}
}
