import 'package:drift/drift.dart';
import 'package:mdd/services/database/database.dart';

/// Both datasets are full snapshots. In particular, synonym has no unique
/// constraint, so an upsert would append every name again.
Future<void> replaceTaxonomyRelease(
  AppDatabase db, {
  required List<TaxonomyData> species,
  required List<SynonymData> names,
  required String version,
  required String releaseDate,
}) async {
  if (species.isEmpty || names.isEmpty) {
    throw const FormatException(
      'The release must include both species and scientific names.',
    );
  }
  await db.transaction(() async {
    final previous = await db.select(db.mddInfo).getSingleOrNull();
    await db.batch((batch) {
      batch.deleteAll(db.synonym);
      batch.deleteAll(db.taxonomy);
      batch.deleteAll(db.mddInfo);
      batch.insertAll(db.taxonomy, species);
      batch.insertAll(db.synonym, names);
      batch.insert(
        db.mddInfo,
        MddInfoCompanion(
          version: Value(version),
          releaseDate: Value(releaseDate),
          milVersion: Value(previous?.milVersion),
        ),
      );
    });
  });
}

Future<void> replaceImageRelease(
  AppDatabase db, {
  required List<MilDataCompanion> images,
  required List<MilHybridParentCompanion> parents,
  required String version,
}) async {
  if (images.isEmpty ||
      images.any(
        (image) => !image.milId.present || image.milId.value.trim().isEmpty,
      )) {
    throw const FormatException(
      'The image release is empty or missing image IDs.',
    );
  }
  await db.transaction(() async {
    await db.batch((batch) {
      batch.deleteAll(db.milHybridParent);
      batch.deleteAll(db.milData);
      batch.insertAll(db.milData, images);
      batch.insertAll(
        db.milHybridParent,
        parents,
        mode: InsertMode.insertOrIgnore,
      );
    });
    await db
        .update(db.mddInfo)
        .write(MddInfoCompanion(milVersion: Value(version)));
  });
}
