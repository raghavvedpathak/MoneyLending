import 'dart:io';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('Comprehensive Master Architecture Test Suite', () {
    test('1. Clock rule: Nothing outside core/clock calls DateTime.now()', () {
      final libDir = Directory('lib');
      final dartFiles = libDir
          .listSync(recursive: true)
          .whereType<File>()
          .where((f) => f.path.endsWith('.dart'));

      final violations = <String>[];

      for (final file in dartFiles) {
        final normalizedPath = file.path.replaceAll('\\', '/');
        if (normalizedPath.contains('lib/core/clock/')) {
          continue;
        }

        final lines = file.readAsLinesSync();
        for (int i = 0; i < lines.length; i++) {
          final line = lines[i];
          final trimmed = line.trim();
          if (trimmed.startsWith('//') || trimmed.startsWith('/*')) continue;

          if (line.contains('DateTime.now()')) {
            violations.add('$normalizedPath:${i + 1} -> $trimmed');
          }
        }
      }

      expect(
        violations,
        isEmpty,
        reason: 'Architecture violation: Nothing outside core/clock may call DateTime.now().\n'
            'Violations found:\n${violations.join('\n')}',
      );
    });

    test('2. Engine single file rule: Exactly one file in lib/core/engine/ (ledger_engine.dart)', () {
      final engineDir = Directory('lib/core/engine');
      expect(engineDir.existsSync(), isTrue);

      final files = engineDir.listSync().whereType<File>().toList();
      expect(files.length, equals(1));
      expect(files.first.path.replaceAll('\\', '/'), endsWith('lib/core/engine/ledger_engine.dart'));
    });

    test('3. Engine dependency isolation: Engine imports only dart:core, dart:math, and domain', () {
      final engineFile = File('lib/core/engine/ledger_engine.dart');
      final lines = engineFile.readAsLinesSync();

      for (final line in lines) {
        final trimmed = line.trim();
        if (trimmed.startsWith('import ')) {
          final isAllowed = trimmed.contains('dart:math') ||
              trimmed.contains('dart:core') ||
              trimmed.contains('domain/');
          expect(isAllowed, isTrue,
              reason: 'Engine may only import dart:math, dart:core, and lib/core/domain. Found: $trimmed');
        }
      }
    });

    test('4. Divisor rule: Literal 20000 appears ONLY in ledger_engine.dart', () {
      final libDir = Directory('lib');
      final dartFiles = libDir
          .listSync(recursive: true)
          .whereType<File>()
          .where((f) => f.path.endsWith('.dart'));

      final violations = <String>[];
      final divisorRegex = RegExp(r'\b20_?000\b');

      for (final file in dartFiles) {
        final normalizedPath = file.path.replaceAll('\\', '/');
        if (normalizedPath == 'lib/core/engine/ledger_engine.dart') {
          continue;
        }

        final lines = file.readAsLinesSync();
        for (int i = 0; i < lines.length; i++) {
          final line = lines[i];
          final trimmed = line.trim();
          if (trimmed.startsWith('//') || trimmed.startsWith('/*')) continue;

          if (divisorRegex.hasMatch(line)) {
            violations.add('$normalizedPath:${i + 1} -> $trimmed');
          }
        }
      }

      expect(
        violations,
        isEmpty,
        reason: 'Literal 20000 (interest divisor) must appear ONLY in ledger_engine.dart.\n'
            'Violations found:\n${violations.join('\n')}',
      );
    });

    test('5. Zero double rule: double keyword is banned except in marked regions of engine and backup_decode.dart', () {
      final libDir = Directory('lib');
      final dartFiles = libDir
          .listSync(recursive: true)
          .whereType<File>()
          .where((f) => f.path.endsWith('.dart'));

      final violations = <String>[];
      final doubleRegex = RegExp(r'\bdouble\b');

      for (final file in dartFiles) {
        final normalizedPath = file.path.replaceAll('\\', '/');

        // Allow-listed backup double decoder
        if (normalizedPath == 'lib/core/data/backup/backup_decode.dart') {
          continue;
        }

        final lines = file.readAsLinesSync();
        bool inDoubleAllowedRegion = false;

        for (int i = 0; i < lines.length; i++) {
          final line = lines[i];
          final trimmed = line.trim();

          if (trimmed.contains('// region double-allowed')) {
            inDoubleAllowedRegion = true;
            continue;
          }
          if (trimmed.contains('// endregion')) {
            inDoubleAllowedRegion = false;
            continue;
          }

          if (inDoubleAllowedRegion && normalizedPath == 'lib/core/engine/ledger_engine.dart') {
            continue;
          }

          // Ignore comments
          if (trimmed.startsWith('//') || trimmed.startsWith('/*') || trimmed.startsWith('*')) {
            continue;
          }

          // In Flutter widgets, double is needed for layout pixels (e.g. SizedBox(height: double.infinity), etc.),
          // but strictly forbidden in domain, engine (unmarked), database, formatters, and models.
          final isUiFile = normalizedPath.contains('/ui/') ||
              normalizedPath == 'lib/core/ui/app_ui.dart' ||
              normalizedPath == 'lib/main.dart';

          if (!isUiFile && doubleRegex.hasMatch(line)) {
            violations.add('$normalizedPath:${i + 1} -> $trimmed');
          }
        }
      }

      expect(
        violations,
        isEmpty,
        reason: 'Zero double rule violated in domain/engine/DB/formatters:\n'
            '${violations.join('\n')}',
      );
    });

    test('6. Modularity rule: Features never import other features directly', () {
      final featuresDir = Directory('lib/features');
      if (!featuresDir.existsSync()) return;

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

    test('7. Clean Architecture rule: Core never imports features or app', () {
      final coreDir = Directory('lib/core');
      final dartFiles = coreDir
          .listSync(recursive: true)
          .whereType<File>()
          .where((f) => f.path.endsWith('.dart'));

      final violations = <String>[];

      for (final file in dartFiles) {
        final normalizedPath = file.path.replaceAll('\\', '/');
        final lines = file.readAsLinesSync();
        for (int i = 0; i < lines.length; i++) {
          final line = lines[i].trim();
          if (line.startsWith('import ')) {
            if (line.contains('/features/') || line.contains('/app/')) {
              violations.add('$normalizedPath:${i + 1} -> $line');
            }
          }
        }
      }

      expect(
        violations,
        isEmpty,
        reason: 'Core may never depend on features or app layer.\n'
            'Violations found:\n${violations.join('\n')}',
      );
    });
  });
}
