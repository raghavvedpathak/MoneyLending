import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:money_lending/core/ui/app_text.dart';

bool _isGeneratedFile(String path) {
  return path.endsWith('.g.dart') ||
      path.endsWith('.freezed.dart') ||
      path.endsWith('.mocks.dart');
}

List<File> _handwrittenDartFiles(String rootPath) {
  final dir = Directory(rootPath);
  if (!dir.existsSync()) return const [];
  return dir
      .listSync(recursive: true)
      .whereType<File>()
      .where((f) => f.path.endsWith('.dart'))
      .where((f) => !_isGeneratedFile(f.path.replaceAll('\\', '/')))
      .toList();
}

/// Strips single-line comments, block comment lines, and quoted string literals
/// so token checks match Dart code only (Step 1 scan rule).
String _stripCommentsAndStrings(String line) {
  final noBlock = line.replaceAll(RegExp(r'/\*.*?\*/'), ' ');
  final buf = StringBuffer();
  var inSingle = false;
  var inDouble = false;
  for (var i = 0; i < noBlock.length; i++) {
    final ch = noBlock[i];
    final next = i + 1 < noBlock.length ? noBlock[i + 1] : '';
    if (!inSingle && !inDouble && ch == '/' && next == '/') {
      break;
    }
    if (ch == r'\' && (inSingle || inDouble)) {
      i++;
      continue;
    }
    if (ch == "'" && !inDouble) {
      inSingle = !inSingle;
      buf.write(' ');
      continue;
    }
    if (ch == '"' && !inSingle) {
      inDouble = !inDouble;
      buf.write(' ');
      continue;
    }
    if (!inSingle && !inDouble) {
      buf.write(ch);
    }
  }
  return buf.toString();
}

void main() {
  group('Master Architecture & Spec Boundary Suite (Step 1, 5, 12)', () {
    test('1. Clock rule: Nothing outside core/clock calls DateTime.now()', () {
      final violations = <String>[];
      for (final file in _handwrittenDartFiles('lib')) {
        final path = file.path.replaceAll('\\', '/');
        if (path.startsWith('lib/core/clock/')) continue;

        final lines = file.readAsLinesSync();
        for (var i = 0; i < lines.length; i++) {
          final code = _stripCommentsAndStrings(lines[i]);
          if (code.contains('DateTime.now(')) {
            violations.add('$path:${i + 1} -> ${lines[i].trim()}');
          }
        }
      }
      expect(violations, isEmpty, reason: violations.join('\n'));
    });

    test('2. Engine single-file rule: Only ledger_engine.dart in lib/core/engine/', () {
      final engineDir = Directory('lib/core/engine');
      expect(engineDir.existsSync(), isTrue);
      expect(Directory('lib/core/calculations').existsSync(), isFalse);

      final dartFiles = engineDir
          .listSync(recursive: true)
          .whereType<File>()
          .where((f) => f.path.endsWith('.dart'))
          .toList();
      expect(dartFiles.length, equals(1));
      expect(
        dartFiles.first.path.replaceAll('\\', '/'),
        endsWith('lib/core/engine/ledger_engine.dart'),
      );
    });

    test('3. Engine dependency isolation: Only dart:core, dart:math, and core/domain', () {
      final engineFile = File('lib/core/engine/ledger_engine.dart');
      final violations = <String>[];
      for (final line in engineFile.readAsLinesSync()) {
        final trimmed = line.trim();
        if (!trimmed.startsWith('import ')) continue;
        final allowed = trimmed.contains('dart:core') ||
            trimmed.contains('dart:math') ||
            trimmed.contains('domain/');
        if (!allowed) violations.add(trimmed);
      }
      expect(violations, isEmpty, reason: violations.join('\n'));
    });

    test('4. Engine import boundary: UI, format, navigation, and router may not import engine', () {
      final violations = <String>[];
      for (final file in _handwrittenDartFiles('lib')) {
        final path = file.path.replaceAll('\\', '/');
        final forbiddenImporter = path.contains('/ui/') && path.startsWith('lib/features/') ||
            path.startsWith('lib/core/ui/') ||
            path.startsWith('lib/core/format/') ||
            path.startsWith('lib/core/navigation/') ||
            path == 'lib/app/router.dart';
        if (!forbiddenImporter) continue;

        final lines = file.readAsLinesSync();
        for (var i = 0; i < lines.length; i++) {
          final trimmed = lines[i].trim();
          if (trimmed.startsWith('import ') && trimmed.contains('ledger_engine.dart')) {
            violations.add('$path:${i + 1} -> $trimmed');
          }
        }
      }
      expect(violations, isEmpty, reason: violations.join('\n'));
    });

    test('5. Divisor rule: Literal 20000 appears ONLY in ledger_engine.dart', () {
      final violations = <String>[];
      final regex = RegExp(r'\b20_?000\b');
      for (final file in _handwrittenDartFiles('lib')) {
        final path = file.path.replaceAll('\\', '/');
        if (path == 'lib/core/engine/ledger_engine.dart') continue;

        final lines = file.readAsLinesSync();
        for (var i = 0; i < lines.length; i++) {
          final code = _stripCommentsAndStrings(lines[i]);
          if (regex.hasMatch(code)) {
            violations.add('$path:${i + 1} -> ${lines[i].trim()}');
          }
        }
      }
      expect(violations, isEmpty, reason: violations.join('\n'));
    });

    test('6. Double rule: Banned in domain, data, and engine outside the 2 allow-listed locations', () {
      final violations = <String>[];
      final doubleRegex = RegExp(r'\bdouble\b');
      var engineAllowedRegions = 0;

      for (final root in ['lib/core/domain', 'lib/core/data', 'lib/core/engine']) {
        for (final file in _handwrittenDartFiles(root)) {
          final path = file.path.replaceAll('\\', '/');
          if (path == 'lib/core/data/backup/backup_decode.dart') continue;

          final lines = file.readAsLinesSync();
          var inRegion = false;

          for (var i = 0; i < lines.length; i++) {
            final trimmed = lines[i].trim();
            if (trimmed.contains('// region double-allowed')) {
              if (path == 'lib/core/engine/ledger_engine.dart') {
                inRegion = true;
                engineAllowedRegions++;
              }
              continue;
            }
            if (trimmed.contains('// endregion')) {
              inRegion = false;
              continue;
            }
            if (inRegion && path == 'lib/core/engine/ledger_engine.dart') continue;

            final code = _stripCommentsAndStrings(lines[i]);
            if (doubleRegex.hasMatch(code)) {
              violations.add('$path:${i + 1} -> $trimmed');
            }
          }
        }
      }

      expect(
        engineAllowedRegions,
        lessThanOrEqualTo(2),
        reason: 'ledger_engine.dart may have at most 2 double-allowed regions',
      );
      expect(violations, isEmpty, reason: violations.join('\n'));
    });

    test('7. Feature, core, and platform import isolation', () {
      final violations = <String>[];
      final featuresDir = Directory('lib/features');
      final featureNames = featuresDir.existsSync()
          ? featuresDir
              .listSync()
              .whereType<Directory>()
              .map((d) => d.path.replaceAll('\\', '/').split('/').last)
              .toList()
          : <String>[];

      for (final feature in featureNames) {
        for (final file in _handwrittenDartFiles('lib/features/$feature')) {
          final path = file.path.replaceAll('\\', '/');
          final lines = file.readAsLinesSync();
          for (var i = 0; i < lines.length; i++) {
            final line = lines[i].trim();
            if (!line.startsWith('import ')) continue;

            for (final other in featureNames) {
              if (other != feature && line.contains('/features/$other/')) {
                violations.add('$path:${i + 1} -> cross-feature import: $line');
              }
            }
            if (line.contains('platform/android/') || line.contains('platform/windows/')) {
              violations.add('$path:${i + 1} -> direct platform import: $line');
            }
            if (line.contains('/app/')) {
              violations.add('$path:${i + 1} -> feature imports app layer: $line');
            }
          }
        }
      }

      for (final file in _handwrittenDartFiles('lib/core')) {
        final path = file.path.replaceAll('\\', '/');
        final lines = file.readAsLinesSync();
        for (var i = 0; i < lines.length; i++) {
          final line = lines[i].trim();
          if (!line.startsWith('import ')) continue;
          if (line.contains('/features/') ||
              line.contains('/app/') ||
              line.contains('platform/android/') ||
              line.contains('platform/windows/')) {
            violations.add('$path:${i + 1} -> core forbidden import: $line');
          }
        }
      }

      expect(violations, isEmpty, reason: violations.join('\n'));
    });

    test('8. Domain purity: No json_serializable or json_annotation in lib/core/domain', () {
      final violations = <String>[];
      for (final file in _handwrittenDartFiles('lib/core/domain')) {
        final path = file.path.replaceAll('\\', '/');
        final content = file.readAsStringSync();
        if (content.contains('json_serializable') ||
            content.contains('json_annotation') ||
            content.contains('@JsonSerializable')) {
          violations.add(path);
        }
      }
      expect(violations, isEmpty, reason: violations.join('\n'));
    });

    test('9. D61 app_text.dart purity: Pure Dart wording only (no Flutter/widgets/theme)', () {
      final appTextFile = File('lib/core/ui/app_text.dart');
      if (!appTextFile.existsSync()) return;

      final violations = <String>[];
      for (final line in appTextFile.readAsLinesSync()) {
        final trimmed = line.trim();
        if (!trimmed.startsWith('import ')) continue;
        final allowed = trimmed.contains('domain/') ||
            trimmed.contains('format/') ||
            trimmed.contains('dart:core');
        if (!allowed) violations.add(trimmed);
      }
      expect(violations, isEmpty, reason: 'app_text.dart may import only core/domain and core/format:\n${violations.join('\n')}');
    });

    test('10. No emojis in AppText.messageTable (Step 5 Gate)', () {
      final violations = <String>[];
      for (final msg in AppText.messageTable) {
        for (final rune in msg.runes) {
          final isEmoji = rune == 0xFE0F ||
              (rune >= 0x2600 && rune <= 0x26FF) ||
              (rune >= 0x1F300 && rune <= 0x1FAFF);
          if (isEmoji) {
            violations.add('Emoji U+${rune.toRadixString(16).toUpperCase()} in "$msg"');
            break;
          }
        }
      }
      expect(violations, isEmpty, reason: violations.join('\n'));
    });

    test('11. Wording centralization: No AppText.messageTable literal duplicated outside app_ui/app_text', () {
      final messages = AppText.messageTable.where((m) => m.length >= 4).toSet();
      final literalRegex = RegExp(r'''(['"])((?:\\.|(?!\1).)*)\1''');
      final violations = <String>[];

      for (final file in _handwrittenDartFiles('lib')) {
        final path = file.path.replaceAll('\\', '/');
        if (path == 'lib/core/ui/app_ui.dart' || path == 'lib/core/ui/app_text.dart') {
          continue;
        }
        final lines = file.readAsLinesSync();
        for (var i = 0; i < lines.length; i++) {
          final trimmed = lines[i].trim();
          if (trimmed.startsWith('//') || trimmed.startsWith('/*') || trimmed.startsWith('*')) {
            continue;
          }
          for (final match in literalRegex.allMatches(lines[i])) {
            final value = match.group(2);
            if (value != null && messages.contains(value)) {
              violations.add('$path:${i + 1} -> duplicated AppText literal "$value"');
            }
          }
        }
      }
      expect(violations, isEmpty, reason: violations.join('\n'));
    });

    test('12. UI boundary rules: No ThemeData, raw unit accessors, or forbidden layer imports in UI files', () {
      final violations = <String>[];
      final rawUnitRegex = RegExp(r'\.(paise|mg|bp)\b');

      for (final file in _handwrittenDartFiles('lib')) {
        final path = file.path.replaceAll('\\', '/');
        final isUiTarget = (path.startsWith('lib/features/') && path.contains('/ui/')) ||
            (path.startsWith('lib/core/ui/') &&
                path != 'lib/core/ui/app_ui.dart' &&
                path != 'lib/core/ui/app_text.dart');
        if (!isUiTarget) continue;

        final lines = file.readAsLinesSync();
        for (var i = 0; i < lines.length; i++) {
          final trimmed = lines[i].trim();
          if (trimmed.startsWith('import ')) {
            if (trimmed.contains('core/data/') ||
                trimmed.contains('core/pdf/') ||
                trimmed.contains('core/engine/') ||
                trimmed.contains('platform/')) {
              violations.add('$path:${i + 1} -> UI forbidden import: $trimmed');
            }
            continue;
          }

          final code = _stripCommentsAndStrings(lines[i]);
          if (code.contains('ThemeData(')) {
            violations.add('$path:${i + 1} -> ThemeData allowed only in app_ui.dart');
          }
          if (rawUnitRegex.hasMatch(code)) {
            violations.add('$path:${i + 1} -> raw unit accessor (.paise/.mg/.bp) in UI');
          }
          if (code.contains('Colors.') || RegExp(r'\bColor\s*\(').hasMatch(code)) {
            violations.add('$path:${i + 1} -> hardcoded Color in UI (use app_ui.dart)');
          }
          if (RegExp(r'\bIcons\.').hasMatch(code)) {
            violations.add('$path:${i + 1} -> Icons. in UI (use AppIcons in app_ui.dart)');
          }
        }
      }
      expect(violations, isEmpty, reason: violations.join('\n'));
    });

    test('13. Forbidden legacy strings, packages, and APIs (Step 1 & Step 12 Gates)', () {
      final violations = <String>[];
      final legacyBrand = RegExp(r'byajbook|vjbilling|com\.example', caseSensitive: false);

      final pubspec = File('pubspec.yaml').readAsStringSync();
      if (legacyBrand.hasMatch(pubspec)) violations.add('pubspec.yaml contains legacy brand');
      if (RegExp(r'^\s*(intl|workmanager)\s*:', multiLine: true).hasMatch(pubspec)) {
        violations.add('pubspec.yaml contains forbidden package (intl or workmanager)');
      }

      for (final file in _handwrittenDartFiles('lib')) {
        final path = file.path.replaceAll('\\', '/');
        final lines = file.readAsLinesSync();
        for (var i = 0; i < lines.length; i++) {
          final code = _stripCommentsAndStrings(lines[i]);
          if (legacyBrand.hasMatch(lines[i])) {
            violations.add('$path:${i + 1} -> legacy brand string');
          }
          if (code.contains('WillPopScope')) {
            violations.add('$path:${i + 1} -> WillPopScope forbidden (use PopScope)');
          }
          if (lines[i].trim().startsWith('import ') &&
              (lines[i].contains('package:intl/') || lines[i].contains('package:workmanager/'))) {
            violations.add('$path:${i + 1} -> forbidden package import');
          }
        }
      }
      expect(violations, isEmpty, reason: violations.join('\n'));
    });
  });
}