import 'dart:io';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('Architecture rule: Nothing outside core/clock calls DateTime.now()', () {
    final libDir = Directory('lib');
    expect(libDir.existsSync(), isTrue, reason: 'lib directory must exist');

    final dartFiles = libDir
        .listSync(recursive: true)
        .whereType<File>()
        .where((file) => file.path.endsWith('.dart'))
        .toList();

    final violations = <String>[];

    for (final file in dartFiles) {
      // Normalize path for Windows / POSIX
      final normalizedPath = file.path.replaceAll('\\', '/');

      // Allowed files: only inside lib/core/clock/
      if (normalizedPath.contains('lib/core/clock/')) {
        continue;
      }

      final lines = file.readAsLinesSync();
      for (int i = 0; i < lines.length; i++) {
        final line = lines[i];

        // Skip comments
        final trimmed = line.trim();
        if (trimmed.startsWith('//') || trimmed.startsWith('/*') || trimmed.startsWith('*')) {
          continue;
        }

        if (line.contains('DateTime.now()')) {
          violations.add('${file.path}:${i + 1} -> $line');
        }
      }
    }

    expect(
      violations,
      isEmpty,
      reason: 'Architecture violation: Nothing outside core/clock may call DateTime.now(). '
          'Use Clock.now() or watch todayProvider instead.\n'
          'Violations found:\n${violations.join('\n')}',
    );
  });
}
