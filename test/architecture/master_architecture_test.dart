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

/// Strips single-line comments, multi-line block comments, and quoted string literals
/// across all lines of a file so token checks match Dart code only (Step 1 scan rule).
List<String> _stripCommentsAndStringsPerLine(List<String> lines) {
  final result = <String>[];
  var inBlockComment = false;

  for (final line in lines) {
    final buf = StringBuffer();
    var inSingle = false;
    var inDouble = false;
    var i = 0;
    while (i < line.length) {
      final ch = line[i];
      final next = i + 1 < line.length ? line[i + 1] : '';

      if (inBlockComment) {
        if (ch == '*' && next == '/') {
          inBlockComment = false;
          i += 2;
          buf.write(' ');
        } else {
          i++;
        }
        continue;
      }

      if (!inSingle && !inDouble) {
        if (ch == '/' && next == '/') {
          break;
        }
        if (ch == '/' && next == '*') {
          inBlockComment = true;
          i += 2;
          buf.write(' ');
          continue;
        }
      }

      if (ch == r'\' && (inSingle || inDouble)) {
        i += 2;
        continue;
      }
      if (ch == "'" && !inDouble) {
        inSingle = !inSingle;
        buf.write(' ');
        i++;
        continue;
      }
      if (ch == '"' && !inSingle) {
        inDouble = !inDouble;
        buf.write(' ');
        i++;
        continue;
      }
      if (!inSingle && !inDouble) {
        buf.write(ch);
      }
      i++;
    }
    result.add(buf.toString());
  }
  return result;
}

void main() {
  group('Master Architecture & Spec Boundary Suite (Rev 6.43)', () {
    test('1. Clock rule: Nothing outside core/clock calls DateTime.now()', () {
      final violations = <String>[];
      for (final file in _handwrittenDartFiles('lib')) {
        final path = file.path.replaceAll('\\', '/');
        if (path.startsWith('lib/core/clock/')) continue;

        final lines = file.readAsLinesSync();
        final stripped = _stripCommentsAndStringsPerLine(lines);
        for (var i = 0; i < stripped.length; i++) {
          if (stripped[i].contains('DateTime.now(')) {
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

    test('4. Engine import boundary & no duplicate engine function declarations', () {
      final violations = <String>[];
      const engineFunctionNames = <String>[
        'mulDivRound',
        'addMonths',
        'daysInMonth',
        'daysBetween',
        'getMonthsBetween',
        'accrualEndDate',
        'calculateItemValue',
        'calculateLendable',
        'calculateTotalItemValue',
        'liveItemValue',
        'calculateInterestForPeriod',
        'allocatePayment',
        'reallocatePayments',
        'checkPaymentInsert',
        'checkPaymentDelete',
        'legacyRuleTotalDue',
        'calculateRecordFinancials',
        'usableRate',
        'computeCollateralOverdue',
        'mergeOverdueRecords',
        'categoriesMissingRates',
        'getDashboard',
        'getBorrowerReports',
        'getLenderReports',
        'getMonthlyInterest',
        'getProfitReport',
        'getElapsedPeriod',
        'getRecordPeriod',
        'principalAsOf',
        'calculateTotalInterest',
        'checkAdvanceInsert',
        'calculateLendableHeadroom',
        'overLendableBy',
        'overLendableForNewRecord',
        'summarizeLinkedLenders',
        'linkedBorrowerLine',
        'interestAsOf',
        'getPastEndDateOverdue',
        'getMonthlyProfit',
        'getMonthlyProfitReport',
        'borrowerIdPrefix',
        'lenderIdPrefix',
        'transactionIdPrefix',
        'paymentIdPrefix',
        'advanceIdPrefix',
        'formatDisplayId',
        'nextSequence',
        'checkLedger',
        'shouldNotify',
      ];
      final declRegex = RegExp(
        r'^\s*(?:static\s+)?(?:Future<[^>]+>|List<[^>]+>|Map<[^>]+>|Set<[^>]+>|\([^)]+\)|[A-Za-z_][A-Za-z0-9_]*(?:<[^>]+>)?\??)\s+(' +
            engineFunctionNames.join('|') +
            r')\s*\(',
      );
      final periodWordingDecl = RegExp(
        r'^\s*(?:static\s+)?String\s+(?:periodText|chargedMonthsText)\s*\(',
      );
      final callKeywordPrefix = RegExp(
        r'^\s*(?:return|await|yield|throw|else|case|new|const|final|var|assert)\b',
      );

      for (final file in _handwrittenDartFiles('lib')) {
        final path = file.path.replaceAll('\\', '/');
        final lines = file.readAsLinesSync();
        final stripped = _stripCommentsAndStringsPerLine(lines);

        final forbiddenImporter =
            (path.contains('/ui/') && path.startsWith('lib/features/')) ||
                path.startsWith('lib/core/ui/') ||
                path.startsWith('lib/core/format/') ||
                path.startsWith('lib/core/navigation/') ||
                path == 'lib/app/router.dart';

        for (var i = 0; i < lines.length; i++) {
          final trimmed = lines[i].trim();
          if (forbiddenImporter &&
              trimmed.startsWith('import ') &&
              trimmed.contains('ledger_engine.dart')) {
            violations.add('$path:${i + 1} -> forbidden engine import: $trimmed');
          }
          if (path != 'lib/core/engine/ledger_engine.dart' &&
              !trimmed.startsWith('import ') &&
              !callKeywordPrefix.hasMatch(stripped[i]) &&
              declRegex.hasMatch(stripped[i])) {
            violations.add('$path:${i + 1} -> duplicate engine function: $trimmed');
          }
          if (path != 'lib/core/ui/app_text.dart' &&
              path != 'lib/core/ui/app_ui.dart' &&
              periodWordingDecl.hasMatch(stripped[i])) {
            violations.add(
              '$path:${i + 1} -> duplicate D100 period wording function: $trimmed',
            );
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
        if (path == 'lib/core/engine/ledger_engine.dart' ||
            path == 'lib/core/domain/caps.dart') {
          continue;
        }

        final lines = file.readAsLinesSync();
        final stripped = _stripCommentsAndStringsPerLine(lines);
        for (var i = 0; i < stripped.length; i++) {
          if (regex.hasMatch(stripped[i])) {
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
          final stripped = _stripCommentsAndStringsPerLine(lines);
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

            if (doubleRegex.hasMatch(stripped[i])) {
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

    test('7. Feature, core, and platform import isolation (including Windows Android-plugin exclusion)', () {
      final violations = <String>[];
      final featuresDir = Directory('lib/features');
      final featureNames = featuresDir.existsSync()
          ? featuresDir
              .listSync()
              .whereType<Directory>()
              .map((d) => d.path.replaceAll('\\', '/').split('/').last)
              .toList()
          : <String>[];

      const androidOnlyPlugins = [
        'package:android_alarm_manager_plus/',
        'package:share_plus/',
        'package:image_picker/',
      ];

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
          for (final plugin in androidOnlyPlugins) {
            if (line.contains(plugin)) {
              violations.add('$path:${i + 1} -> core imports Android-only plugin: $line');
            }
          }
          if (line.contains('package:flutter_local_notifications/')) {
            violations.add('$path:${i + 1} -> core imports notification plugin directly (D69): $line');
          }
        }
      }

      for (final file in _handwrittenDartFiles('lib/platform/windows')) {
        final path = file.path.replaceAll('\\', '/');
        final lines = file.readAsLinesSync();
        for (var i = 0; i < lines.length; i++) {
          final line = lines[i].trim();
          if (!line.startsWith('import ')) continue;
          for (final plugin in androidOnlyPlugins) {
            if (line.contains(plugin)) {
              violations.add('$path:${i + 1} -> Windows imports Android-only plugin: $line');
            }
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

    test('9. D61 app_text.dart purity & app_ui.dart no re-export', () {
      final appTextFile = File('lib/core/ui/app_text.dart');
      if (!appTextFile.existsSync()) return;

      final violations = <String>[];
      for (final line in appTextFile.readAsLinesSync()) {
        final trimmed = line.trim();
        if (!trimmed.startsWith('import ')) continue;
        final allowed = trimmed.contains('domain/') ||
            trimmed.contains('format/') ||
            trimmed.contains('dart:core');
        if (!allowed) violations.add('app_text.dart: $trimmed');
      }

      final appUiFile = File('lib/core/ui/app_ui.dart');
      if (appUiFile.existsSync()) {
        for (final line in appUiFile.readAsLinesSync()) {
          final trimmed = line.trim();
          if (trimmed.startsWith('export ') && trimmed.contains('app_text.dart')) {
            violations.add('app_ui.dart must not re-export app_text.dart (D61): $trimmed');
          }
        }
      }
      expect(violations, isEmpty, reason: violations.join('\n'));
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

    test('12. UI boundary rules (Step 1 & D57): tokens, styles, sizes, layout numbers, literals, imports', () {
      final violations = <String>[];
      final rawUnitRegex = RegExp(r'\.(paise|mg|bp)\b');
      final hexColorRegex = RegExp(r'\b0x[0-9a-fA-F]{8}\b');
      final styleTokensRegex = RegExp(r'\b(TextStyle\s*\(|FontWeight\b|fontSize\s*:|fontFamily\s*:)');
      final numericUiRegex = RegExp(
        r'\b(EdgeInsets|SizedBox|Radius|BorderRadius|Duration)\s*[.(][^;\n]*\b\d+(\.\d+)?\b',
      );
      final layoutNumbersRegex = RegExp(r'\b(320|380|600|640|840|1200|1_200)\b');
      final uiStringLiteralRegex = RegExp(
        r'''\b(Text\s*\(|(?:label|labelText|hint|hintText|errorText|tooltip|title|semanticsLabel)\s*:\s*)\s*['"][^'"]+['"]''',
      );

      for (final file in _handwrittenDartFiles('lib')) {
        final path = file.path.replaceAll('\\', '/');
        final isUiTarget = (path.startsWith('lib/features/') && path.contains('/ui/')) ||
            (path.startsWith('lib/core/ui/') &&
                path != 'lib/core/ui/app_ui.dart' &&
                path != 'lib/core/ui/app_text.dart');
        if (!isUiTarget) continue;

        final lines = file.readAsLinesSync();
        final stripped = _stripCommentsAndStringsPerLine(lines);
        for (var i = 0; i < lines.length; i++) {
          final trimmed = lines[i].trim();
          if (trimmed.startsWith('import ')) {
            if (trimmed.contains('core/data/') ||
                trimmed.contains('core/pdf/') ||
                trimmed.contains('core/engine/') ||
                trimmed.contains('core/domain/repositories.dart') ||
                trimmed.contains('platform/')) {
              violations.add('$path:${i + 1} -> UI forbidden import: $trimmed');
            }
            continue;
          }

          final code = stripped[i];
          if (code.contains('ThemeData(')) {
            violations.add('$path:${i + 1} -> ThemeData allowed only in app_ui.dart');
          }
          if (rawUnitRegex.hasMatch(code)) {
            violations.add('$path:${i + 1} -> raw unit accessor (.paise/.mg/.bp) in UI');
          }
          if (code.contains('Colors.') ||
              RegExp(r'\bColor\s*\(').hasMatch(code) ||
              hexColorRegex.hasMatch(code)) {
            violations.add('$path:${i + 1} -> hardcoded Color in UI (use app_ui.dart)');
          }
          if (styleTokensRegex.hasMatch(code)) {
            violations.add('$path:${i + 1} -> hardcoded TextStyle/FontWeight/fontSize/fontFamily in UI');
          }
          if (numericUiRegex.hasMatch(code)) {
            violations.add('$path:${i + 1} -> numeric literal in EdgeInsets/SizedBox/Radius/BorderRadius/Duration');
          }
          if (RegExp(r'\bIcons\.').hasMatch(code)) {
            violations.add('$path:${i + 1} -> Icons. in UI (use AppIcons in app_ui.dart)');
          }
          if (layoutNumbersRegex.hasMatch(code)) {
            violations.add('$path:${i + 1} -> layout breakpoint/size literal in UI (use app_ui.dart)');
          }
          if (!trimmed.startsWith('//') && uiStringLiteralRegex.hasMatch(lines[i])) {
            violations.add('$path:${i + 1} -> hardcoded user-visible string literal in UI (use AppText)');
          }
        }
      }
      expect(violations, isEmpty, reason: violations.join('\n'));
    });

    test('13. D82 soft-keyboard source scan: No TextField/TextFormField/keyboard submit props outside lib/core/ui', () {
      final violations = <String>[];
      final bannedD82Regex = RegExp(
        r'\b(TextField|TextFormField|textInputAction|onSubmitted|onFieldSubmitted|onEditingComplete)\b',
      );

      for (final file in _handwrittenDartFiles('lib')) {
        final path = file.path.replaceAll('\\', '/');
        if (path.startsWith('lib/core/ui/')) continue;

        final lines = file.readAsLinesSync();
        final stripped = _stripCommentsAndStringsPerLine(lines);
        for (var i = 0; i < stripped.length; i++) {
          final match = bannedD82Regex.firstMatch(stripped[i]);
          if (match != null) {
            violations.add('$path:${i + 1} -> forbidden D82 token "${match.group(0)}" outside lib/core/ui');
          }
        }
      }
      expect(violations, isEmpty, reason: violations.join('\n'));
    });

    test('14. Forbidden legacy strings, packages, SQL ID sorts, and APIs (Step 1, 10, 12, D71)', () {
      final violations = <String>[];
      final legacyBrand = RegExp(r'byajbook|vjbilling|com\.example', caseSensitive: false);
      final sqlIdSort = RegExp(
        r'(MAX\s*\(|ORDER\s+BY)[^;]*\b(display_id|transaction_id|payment_id|advance_id)\b',
        caseSensitive: false,
      );

      final pubspec = File('pubspec.yaml').readAsStringSync();
      if (legacyBrand.hasMatch(pubspec)) violations.add('pubspec.yaml contains legacy brand');
      if (RegExp(
        r'^\s*(intl|workmanager|sqlite3_flutter_libs|sqlcipher_flutter_libs)\s*:',
        multiLine: true,
      ).hasMatch(pubspec)) {
        violations.add('pubspec.yaml contains forbidden package (intl, workmanager, sqlite3_flutter_libs, sqlcipher_flutter_libs)');
      }

      for (final file in _handwrittenDartFiles('lib')) {
        final path = file.path.replaceAll('\\', '/');
        final lines = file.readAsLinesSync();
        final stripped = _stripCommentsAndStringsPerLine(lines);
        for (var i = 0; i < lines.length; i++) {
          if (legacyBrand.hasMatch(lines[i])) {
            violations.add('$path:${i + 1} -> legacy brand string');
          }
          if (stripped[i].contains('WillPopScope')) {
            violations.add('$path:${i + 1} -> WillPopScope forbidden (use PopScope)');
          }
          if (sqlIdSort.hasMatch(lines[i])) {
            violations.add('$path:${i + 1} -> MAX()/ORDER BY on display/transaction/payment ID text');
          }
          if (lines[i].trim().startsWith('import ') &&
              (lines[i].contains('package:intl/') ||
                  lines[i].contains('package:workmanager/') ||
                  lines[i].contains('package:sqlite3_flutter_libs/') ||
                  lines[i].contains('package:sqlcipher_flutter_libs/'))) {
            violations.add('$path:${i + 1} -> forbidden package import');
          }
        }
      }
      expect(violations, isEmpty, reason: violations.join('\n'));
    });
  });
}
