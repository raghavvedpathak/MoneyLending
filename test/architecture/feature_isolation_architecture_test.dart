import 'dart:io';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('Architecture rule: Features may not import each other directly', () {
    final featuresDir = Directory('lib/features');
    if (!featuresDir.existsSync()) {
      // Features directory not yet created; passes vacuously
      return;
    }

    final featureSubDirs = featuresDir
        .listSync()
        .whereType<Directory>()
        .map((d) => d.path.replaceAll('\\', '/').split('/').last)
        .toList();

    final violations = <String>[];

    for (final feature in featureSubDirs) {
      final currentFeatureDir = Directory('lib/features/$feature');
      final files = currentFeatureDir
          .listSync(recursive: true)
          .whereType<File>()
          .where((f) => f.path.endsWith('.dart'));

      for (final file in files) {
        final lines = file.readAsLinesSync();
        for (int i = 0; i < lines.length; i++) {
          final line = lines[i].trim();
          if (line.startsWith('import ') && line.contains('/features/')) {
            // Check if it imports another feature
            for (final otherFeature in featureSubDirs) {
              if (otherFeature != feature && line.contains('/features/$otherFeature/')) {
                violations.add('${file.path}:${i + 1} -> imports feature "$otherFeature"');
              }
            }
          }
        }
      }
    }

    expect(
      violations,
      isEmpty,
      reason: 'Feature isolation violation: Features may not import each other directly.\n'
          'Violations found:\n${violations.join('\n')}',
    );
  });

  test('Architecture rule: Platform implementations may not be imported directly by features', () {
    final featuresDir = Directory('lib/features');
    if (!featuresDir.existsSync()) {
      return;
    }

    final files = featuresDir
        .listSync(recursive: true)
        .whereType<File>()
        .where((f) => f.path.endsWith('.dart'));

    final violations = <String>[];

    for (final file in files) {
      final lines = file.readAsLinesSync();
      for (int i = 0; i < lines.length; i++) {
        final line = lines[i].trim();
        if (line.startsWith('import ') &&
            (line.contains('lib/platform/android') || line.contains('lib/platform/windows'))) {
          violations.add('${file.path}:${i + 1} -> direct platform import: $line');
        }
      }
    }

    expect(
      violations,
      isEmpty,
      reason: 'Platform encapsulation violation: Features must use interfaces in core, not direct platform code.\n'
          'Violations found:\n${violations.join('\n')}',
    );
  });
}
