package breakdex.schema;

import haxe.Int64;
import haxe.ds.Option;

/**
	The descriptive payload of a move — the inside of the envelope, field-for-
	field with `moveToSyncJson` in
	`breakdex-flutter/lib/core/sync/codecs/move_codec.dart`.

	Identity (`id`) and the LWW clock (`updatedAt`) are deliberately absent:
	they live on the `Envelope`, exactly as Dart's `SyncRecord` splits them out.

	`videoFileSize` stays a lossless decimal *string*. Dart's column is a
	`BigInt`, carried as a string because it is neither JSON-encodable nor
	exact past 2^53 as a JS number. We do not narrow it to Int64 here: the
	contract is the string, and re-deriving it would risk a differently
	formatted round-trip. Arithmetic on it belongs to whichever change first
	needs it, with its own representation decision.
**/
class Move {
	public final name:String;
	public final learningState:LearningState;
	public final category:String;
	public final videoPath:Option<String>;
	public final originalVideoName:Option<String>;
	public final managedAlbumAssetId:Option<String>;
	public final managedAlbumFilename:Option<String>;
	public final managedAlbumName:Option<String>;
	public final notes:Option<String>;
	public final imagePaths:Option<String>;
	public final contentHash:Option<String>;
	public final count:Int;
	public final videoFileSize:Option<String>;
	public final archivedAt:Option<Int64>;
	public final archiveReason:Option<String>;
	public final videoCreationDate:Option<Int64>;
	public final createdAt:Int64;

	public function new(name:String, learningState:LearningState, category:String, videoPath:Option<String>, originalVideoName:Option<String>,
			managedAlbumAssetId:Option<String>, managedAlbumFilename:Option<String>, managedAlbumName:Option<String>, notes:Option<String>,
			imagePaths:Option<String>, contentHash:Option<String>, count:Int, videoFileSize:Option<String>, archivedAt:Option<Int64>,
			archiveReason:Option<String>, videoCreationDate:Option<Int64>, createdAt:Int64) {
		this.name = name;
		this.learningState = learningState;
		this.category = category;
		this.videoPath = videoPath;
		this.originalVideoName = originalVideoName;
		this.managedAlbumAssetId = managedAlbumAssetId;
		this.managedAlbumFilename = managedAlbumFilename;
		this.managedAlbumName = managedAlbumName;
		this.notes = notes;
		this.imagePaths = imagePaths;
		this.contentHash = contentHash;
		this.count = count;
		this.videoFileSize = videoFileSize;
		this.archivedAt = archivedAt;
		this.archiveReason = archiveReason;
		this.videoCreationDate = videoCreationDate;
		this.createdAt = createdAt;
	}
}
