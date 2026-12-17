import 'dart:typed_data';

/// Pre-rasterized 3x PNG snapshot of a Devanagari-containing run rendered on the UI
/// isolate via `dart:ui` ParagraphBuilder so OpenType conjuncts and matras shape identically
/// to Flutter inside PDF isolates (`P-SPIKE-1`, §Step 9).
class RasterizedDevanagariText {
  final Uint8List pngBytes;
  final int pixelWidth;
  final int pixelHeight;
  final num renderScale;
  final num logicalHeightPt;

  const RasterizedDevanagariText({
    required this.pngBytes,
    required this.pixelWidth,
    required this.pixelHeight,
    required this.renderScale,
    required this.logicalHeightPt,
  });
}

/// Embedded font bytes and optional UI-rasterized Devanagari image cache passed
/// into `compute()` PDF generation isolates (§Step 9).
class PdfFonts {
  final Uint8List baseFontBytes;
  final Uint8List boldFontBytes;
  final Uint8List devanagariFontBytes;
  final Uint8List devanagariBoldFontBytes;
  final Map<String, RasterizedDevanagariText> rasterizedDevanagari;

  const PdfFonts({
    required this.baseFontBytes,
    required this.boldFontBytes,
    required this.devanagariFontBytes,
    required this.devanagariBoldFontBytes,
    this.rasterizedDevanagari = const <String, RasterizedDevanagariText>{},
  });

  static final RegExp _devanagariCharRegex = RegExp(r'[\u0900-\u097F]');
  static final RegExp _devanagariSpanRegex = RegExp(
    r'[\u0900-\u097F][\u0900-\u097F\u200C\u200D]*(?:\s+[\u0900-\u097F][\u0900-\u097F\u200C\u200D]*)*',
  );

  /// Returns true if [text] contains any Unicode Devanagari character (U+0900–U+097F).
  static bool containsDevanagari(String text) =>
      _devanagariCharRegex.hasMatch(text);

  /// Cache key distinguishing regular (`r:`) vs bold (`b:`) rasterized runs.
  static String rasterKey(String span, {bool bold = false}) =>
      '${bold ? 'b' : 'r'}:$span';

  /// Splits [text] into alternating Latin/vector segments and Devanagari-only spans.
  static List<String> splitDevanagariRuns(String text) {
    if (text.isEmpty) return const <String>[];
    if (!containsDevanagari(text)) return <String>[text];

    final parts = <String>[];
    int cursor = 0;
    for (final match in _devanagariSpanRegex.allMatches(text)) {
      if (match.start > cursor) {
        parts.add(text.substring(cursor, match.start));
      }
      parts.add(match.group(0)!);
      cursor = match.end;
    }
    if (cursor < text.length) {
      parts.add(text.substring(cursor));
    }
    return parts;
  }

  PdfFonts copyWithRasterized(
    Map<String, RasterizedDevanagariText> images,
  ) {
    return PdfFonts(
      baseFontBytes: baseFontBytes,
      boldFontBytes: boldFontBytes,
      devanagariFontBytes: devanagariFontBytes,
      devanagariBoldFontBytes: devanagariBoldFontBytes,
      rasterizedDevanagari: images,
    );
  }
}
