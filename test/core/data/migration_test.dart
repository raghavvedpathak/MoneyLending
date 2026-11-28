import 'package:drift_dev/api/migrations_native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:money_lending/core/data/database/database.dart';
import '../../generated_migrations/schema.dart';

void main() {
  late SchemaVerifier verifier;

  setUpAll(() {
    verifier = SchemaVerifier(GeneratedHelper());
  });

  test('Gate 10: Migration test passes for schemaVersion 1 with PRAGMA foreign_key_check clean', () async {
    final connection = await verifier.startAt(1);
    final db = AppDatabase.forTesting(connection);

    await verifier.migrateAndValidate(db, 1);

    // Verify PRAGMA foreign_key_check is completely clean
    final fkCheck = await db.customSelect('PRAGMA foreign_key_check;').get();
    expect(fkCheck, isEmpty, reason: 'PRAGMA foreign_key_check must be completely clean on schema v1');

    await db.close();
  });
}
