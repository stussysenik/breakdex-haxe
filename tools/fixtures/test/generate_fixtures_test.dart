/// Golden-fixture generator (schema change, task 3.1).
///
/// This is a *generator*, not a gate. `./verify.sh` never runs it — it only
/// replays the committed output under `fixtures/`. Run it explicitly with
/// `tools/fixtures/generate.sh` when the Flutter codecs change.
///
/// It runs as a `flutter test` rather than a `dart run` script because the
/// codec import graph reaches `dart:ui` (`learning_state.dart` imports
/// `package:flutter/material.dart` for its per-state `Color`), which a plain
/// Dart VM cannot load. `breakdex-flutter` itself is never modified (D5): it
/// is consumed here as a read-only path dependency.
///
/// Every value below is a fixed constant, so a second run is byte-identical.
library;

import 'dart:convert';
import 'dart:io';

import 'package:breakdex/core/database/database.dart';
import 'package:breakdex/core/sync/codecs/move_codec.dart';
import 'package:breakdex/core/sync/codecs/review_codec.dart';
import 'package:breakdex/core/sync/sync_backend.dart';
import 'package:flutter_test/flutter_test.dart';

/// The envelope's `userId` is stamped by the backend from the authenticated
/// session — it is not part of any client-side codec, so the generator
/// supplies a constant one to complete the envelope shape (D2).
const String kFixtureUserId = 'fixture-user';

DateTime utc(final int ms) => DateTime.fromMillisecondsSinceEpoch(ms, isUtc: true);

Map<String, Object?> envelope(final SyncRecord r) => {
  'id': r.id,
  'userId': kFixtureUserId,
  'updatedAt': r.updatedAt.millisecondsSinceEpoch,
  'clientOpId': r.clientOpId,
  'payload': r.json,
};

/// Moves chosen to exercise the whole shape: an all-null minimum, a
/// fully-populated row whose `videoFileSize` exceeds 2^53 and whose `notes`
/// carry JSON escapes, and a user-defined learning state that is not one of
/// the three built-ins.
final List<Move> kMoves = <Move>[
  Move(
    id: 'move-minimal',
    name: 'Six Step',
    learningState: 'NEW',
    category: 'footwork',
    count: 4,
    createdAt: utc(1700000000000),
    updatedAt: utc(1700000001000),
  ),
  Move(
    id: 'move-full',
    name: 'Air Flare',
    learningState: 'LEARNING',
    category: 'power',
    videoPath: 'videos/air-flare.mp4',
    originalVideoName: 'IMG_4821.MOV',
    managedAlbumAssetId: 'A1B2C3D4-0000-4000-8000-000000000001/L0/001',
    managedAlbumFilename: 'air-flare.mov',
    managedAlbumName: 'Breakdex',
    archivedAt: utc(1753660800000),
    archiveReason: 'superseded by re-shoot',
    notes: 'Keep hips high.\nQuote: "drive the shoulder"\tTab\\Backslash',
    imagePaths: '["thumbs/af-1.jpg","thumbs/af-2.jpg"]',
    contentHash: 'e3b0c44298fc1c149afbf4c8996fb92427ae41e4649b934ca495991b7852b855',
    count: 8,
    // Past 2^53: exactly the value a JS number would round and the reason the
    // Dart codec carries this field as a lossless decimal string.
    videoFileSize: BigInt.parse('9007199254740993'),
    videoCreationDate: utc(1690000000000),
    createdAt: utc(1690000000000),
    updatedAt: utc(1753660800000),
  ),
  Move(
    id: 'move-custom-state',
    name: 'Windmill',
    learningState: 'FLOW',
    category: 'power',
    count: 6,
    createdAt: utc(1710000000000),
    updatedAt: utc(1710000005000),
  ),
];

/// One review per rating index that the FSRS derive keys on, across both
/// reviewable entity types.
final List<Review> kReviews = <Review>[
  Review(
    id: 'review-again-move',
    rating: 'AGAIN',
    reviewType: 'MOVE',
    reviewedAt: utc(1753660800000),
    entityIdSnapshot: 'move-full',
    entityType: 'move',
  ),
  Review(
    id: 'review-good-move',
    rating: 'GOOD',
    reviewType: 'MOVE',
    reviewedAt: utc(1753747200000),
    entityIdSnapshot: 'move-minimal',
    entityType: 'move',
  ),
  Review(
    id: 'review-easy-combo',
    rating: 'EASY',
    reviewType: 'COMBO',
    reviewedAt: utc(1753833600000),
    entityIdSnapshot: 'combo-001',
    entityType: 'combo',
  ),
];

void write(final String name, final List<Map<String, Object?>> records) {
  final file = File('../../fixtures/$name');
  file.parent.createSync(recursive: true);
  // Trailing newline so the file is a well-formed text line; the Haxe side
  // parses the JSON and ignores surrounding whitespace.
  file.writeAsStringSync('${const JsonEncoder.withIndent('  ').convert(records)}\n');
  // ignore: avoid_print
  print('wrote fixtures/$name (${records.length} records)');
}

void main() {
  test('generate move and review-event fixtures from the Flutter codecs', () {
    write(
      'moves.json',
      kMoves.map((final m) => envelope(moveToSyncRecord(m))).toList(),
    );

    final reviewRecords = <Map<String, Object?>>[];
    for (final r in kReviews) {
      final record = reviewToSyncRecord(r);
      // A review whose entity cannot be identified is genuinely unencodable;
      // every fixture above carries a snapshot, so this must not fire.
      expect(record, isNotNull, reason: 'review ${r.id} was unencodable');
      reviewRecords.add(envelope(record!));
    }
    write('review_events.json', reviewRecords);
  });
}
