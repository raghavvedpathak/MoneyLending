import 'dart:ui' as ui;

import 'package:flutter/services.dart';

import '../domain/app_settings.dart';
import '../domain/ledger_record.dart';
import '../domain/party.dart';
import '../ui/app_text.dart';
import 'pdf_fonts.dart';

/// Asset paths for the bundled Noto Sans + Noto Sans Devanagari fonts (Step 9).
abstract final class PdfFontAssets {
  static const String notoSansRegular = 'assets/fonts/NotoSans-Regular.ttf';
  static const String notoSansBold = 'assets/fonts/NotoSans-Bold.ttf';
  static const String notoSansDevanagariRegular =
      'assets/fonts/NotoSansDevanagari-Regular.ttf';
  static const String notoSansDevanagariBold =
      'assets/fonts/NotoSansDevanagari-Bold.ttf';
}

/// UI-isolate loader and Devanagari 3x rasterizer for PDF generation (Step 9, P-SPIKE-1).
///
/// Loads the bundled Noto TTF fonts from [rootBundle], registers them into `dart:ui`
/// font loader, and pre-rasterizes all unique Devanagari runs in `candidateTexts` at
/// `3.0x` scale so `compute()` PDF isolates embed crisp shaped conjuncts & matras
/// without requiring OpenType GSUB/GPOS shaping in `package:pdf`.
abstract final class PdfFontLoader {
  static const double defaultRenderScale = 3.0;
  static const double baseLogicalFontSizePt = 10.0;

  static Uint8List? _baseBytes;
  static Uint8List? _boldBytes;
  static Uint8List? _devBytes;
  static Uint8List? _devBoldBytes;
  static bool _uiFontsRegistered = false;

  static Future<({
    Uint8List base,
    Uint8List bold,
    Uint8List dev,
    Uint8List devBold,
  })> _ensureFontBytesLoaded() async {
    _baseBytes ??= (await rootBundle.load(PdfFontAssets.notoSansRegular))
        .buffer
        .asUint8List();
    _boldBytes ??= (await rootBundle.load(PdfFontAssets.notoSansBold))
        .buffer
        .asUint8List();
    _devBytes ??=
        (await rootBundle.load(PdfFontAssets.notoSansDevanagariRegular))
            .buffer
            .asUint8List();
    _devBoldBytes ??=
        (await rootBundle.load(PdfFontAssets.notoSansDevanagariBold))
            .buffer
            .asUint8List();

    if (!_uiFontsRegistered) {
      await ui.loadFontFromList(_baseBytes!, fontFamily: 'Noto Sans');
      await ui.loadFontFromList(_boldBytes!, fontFamily: 'Noto Sans');
      await ui.loadFontFromList(_devBytes!, fontFamily: 'Noto Sans Devanagari');
      await ui.loadFontFromList(
        _devBoldBytes!,
        fontFamily: 'Noto Sans Devanagari',
      );
      _uiFontsRegistered = true;
    }

    return (
      base: _baseBytes!,
      bold: _boldBytes!,
      dev: _devBytes!,
      devBold: _devBoldBytes!,
    );
  }

  /// Loads font bytes and pre-rasterizes every Devanagari span across [candidateTexts].
  static Future<PdfFonts> loadWithDevanagari({
    Iterable<String> candidateTexts = const <String>[],
  }) async {
    final loaded = await _ensureFontBytesLoaded();

    final uniqueSpans = <String>{};
    for (final text in candidateTexts) {
      if (text.isEmpty || !PdfFonts.containsDevanagari(text)) continue;
      for (final seg in PdfFonts.splitDevanagariRuns(text)) {
        if (PdfFonts.containsDevanagari(seg)) {
          uniqueSpans.add(seg);
        }
      }
    }

    final rasterized = <String, RasterizedDevanagariText>{};
    for (final span in uniqueSpans) {
      final regularImg = await _rasterizeSpan(
        span,
        bold: false,
        scale: defaultRenderScale,
        logicalFontSizePt: baseLogicalFontSizePt,
      );
      if (regularImg != null) {
        rasterized[PdfFonts.rasterKey(span, bold: false)] = regularImg;
      }

      final boldImg = await _rasterizeSpan(
        span,
        bold: true,
        scale: defaultRenderScale,
        logicalFontSizePt: baseLogicalFontSizePt,
      );
      if (boldImg != null) {
        rasterized[PdfFonts.rasterKey(span, bold: true)] = boldImg;
      }
    }

    return PdfFonts(
      baseFontBytes: loaded.base,
      boldFontBytes: loaded.bold,
      devanagariFontBytes: loaded.dev,
      devanagariBoldFontBytes: loaded.devBold,
      rasterizedDevanagari: rasterized,
    );
  }

  static Future<RasterizedDevanagariText?> _rasterizeSpan(
    String text, {
    required bool bold,
    required double scale,
    required double logicalFontSizePt,
  }) async {
    if (text.trim().isEmpty) return null;

    final paragraphStyle = ui.ParagraphStyle(
      fontFamily: 'Noto Sans Devanagari',
      fontSize: logicalFontSizePt * scale,
      fontWeight: bold ? ui.FontWeight.w700 : ui.FontWeight.w400,
    );
    final builder = ui.ParagraphBuilder(paragraphStyle)
      ..pushStyle(
        ui.TextStyle(
          color: const ui.Color(0xFF0F172A),
          fontFamily: 'Noto Sans Devanagari',
          fontSize: logicalFontSizePt * scale,
          fontWeight: bold ? ui.FontWeight.w700 : ui.FontWeight.w400,
        ),
      )
      ..addText(text);

    final paragraph = builder.build();
    paragraph.layout(const ui.ParagraphConstraints(width: 4000));

    final widthPx = paragraph.maxIntrinsicWidth.ceil().clamp(1, 4096);
    final heightPx = paragraph.height.ceil().clamp(1, 1024);

    final recorder = ui.PictureRecorder();
    final canvas = ui.Canvas(
      recorder,
      ui.Rect.fromLTWH(0, 0, widthPx.toDouble(), heightPx.toDouble()),
    );
    canvas.drawParagraph(paragraph, ui.Offset.zero);
    final picture = recorder.endRecording();
    final image = picture.toImageSync(widthPx, heightPx);
    final byteData = await image.toByteData(format: ui.ImageByteFormat.png);

    paragraph.dispose();
    picture.dispose();
    image.dispose();

    if (byteData == null) return null;

    return RasterizedDevanagariText(
      pngBytes: byteData.buffer.asUint8List(),
      pixelWidth: widthPx,
      pixelHeight: heightPx,
      renderScale: scale,
      logicalHeightPt: heightPx / scale,
    );
  }
}

/// Collects every user-supplied string that may contain Devanagari for a single-party statement.
List<String> collectStatementCandidateTexts({
  required AppSettings businessInfo,
  String? partyName,
  String? partyAddress,
  String? institutionDetails,
  required List<LedgerRecord> records,
}) {
  return <String>[
    businessInfo.name,
    if (businessInfo.phone != null) businessInfo.phone!,
    businessInfo.address,
    ?partyName,
    ?partyAddress,
    ?institutionDetails,
    for (final rec in records) ...[
      for (final item in rec.items) ...[
        item.name,
        item.itemCategory,
        if (item.description != null) item.description!,
      ],
    ],
    AppText.appName,
  ];
}

/// Collects candidate Devanagari strings for an All Borrowers PDF export.
List<String> collectAllBorrowersCandidateTexts({
  required AppSettings businessInfo,
  required List<Borrower> borrowers,
}) {
  return <String>[
    businessInfo.name,
    if (businessInfo.phone != null) businessInfo.phone!,
    businessInfo.address,
    for (final b in borrowers) ...[
      b.name,
      if (b.address != null) b.address!,
    ],
  ];
}

/// Collects candidate Devanagari strings for an All Lenders PDF export.
List<String> collectAllLendersCandidateTexts({
  required AppSettings businessInfo,
  required List<Lender> lenders,
}) {
  return <String>[
    businessInfo.name,
    if (businessInfo.phone != null) businessInfo.phone!,
    businessInfo.address,
    for (final l in lenders) ...[
      l.name,
      if (l.institutionDetails != null) l.institutionDetails!,
    ],
  ];
}

/// Collects candidate Devanagari strings for a D70 Settlement Receipt PDF.
List<String> collectSettlementReceiptCandidateTexts({
  required AppSettings businessInfo,
  required LedgerRecord record,
  Borrower? borrower,
  Lender? lender,
}) {
  final partyName = borrower?.name ?? lender?.name;
  return <String>[
    businessInfo.name,
    if (businessInfo.phone != null) businessInfo.phone!,
    businessInfo.address,
    ?partyName,
    if (borrower?.address != null) borrower!.address!,
    if (lender?.institutionDetails != null) lender!.institutionDetails!,
    for (final item in record.items) ...[
      item.name,
      item.itemCategory,
      if (item.description != null) item.description!,
    ],
  ];
}
