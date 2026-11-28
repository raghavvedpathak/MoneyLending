import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter_test/flutter_test.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

/// P-SPIKE-1 verification:
/// 1. NotoSans-Regular / Bold embed ₹ (U+20B9) and — (U+2014) cleanly.
/// 2. pdf 3.13.1 PdfTtfFont.putText maps runes 1:1 without GSUB conjunct/matra shaping
///    (so Devanagari conjuncts/pre-base matras like 'रघु पाटील', 'सुवर्णहार' require UI shaping).
/// 3. Pre-rasterizing Devanagari (U+0900-U+097F) strings on the UI isolate via dart:ui
///    at 3x scale produces valid PNGs that embed cleanly alongside vector Latin/₹ text.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('P-SPIKE-1: Noto Sans ₹ glyph + Devanagari UI 3x raster fallback in PDF', () async {
    final regularBytes = File('assets/fonts/NotoSans-Regular.ttf').readAsBytesSync();
    final boldBytes = File('assets/fonts/NotoSans-Bold.ttf').readAsBytesSync();
    final devaBytes = File('assets/fonts/NotoSansDevanagari-Regular.ttf').readAsBytesSync();

    final baseFont = pw.Font.ttf(ByteData.sublistView(regularBytes));
    final boldFont = pw.Font.ttf(ByteData.sublistView(boldBytes));
    final devaFont = pw.Font.ttf(ByteData.sublistView(devaBytes));

    // Verify ₹ (0x20B9) & em-dash (0x2014) exist in base NotoSans cmap
    final rawDoc = PdfDocument();
    final pdfBase = PdfTtfFont(rawDoc, ByteData.sublistView(regularBytes));
    final rupeeWidth = pdfBase.stringMetrics('₹1,23,456.78').width;
    expect(rupeeWidth, greaterThan(0));
    expect(pdfBase.font.charToGlyphIndexMap.containsKey(0x20B9), isTrue);
    expect(pdfBase.font.charToGlyphIndexMap.containsKey(0x2014), isTrue);

    // Inspect raw pdf_ttf cmap vs GSUB: pdf package emits raw codepoint CIDs 1:1
    final pdfDeva = PdfTtfFont(rawDoc, ByteData.sublistView(devaBytes));
    expect(pdfDeva.font.charToGlyphIndexMap.containsKey(0x0930), isTrue); // र
    expect(pdfDeva.font.charToGlyphIndexMap.containsKey(0x094D), isTrue); // virama

    // Register fonts with dart:ui and rasterize Devanagari samples at 3x scale
    await ui.loadFontFromList(regularBytes, fontFamily: 'Noto Sans');
    await ui.loadFontFromList(devaBytes, fontFamily: 'Noto Sans Devanagari');

    Future<Uint8List> rasterizeDevanagari3x(String text) async {
      const scale = 3.0;
      const fontSize = 11.0 * scale;
      final builder = ui.ParagraphBuilder(
        ui.ParagraphStyle(
          fontFamily: 'Noto Sans Devanagari',
          fontSize: fontSize,
          textDirection: ui.TextDirection.ltr,
        ),
      )
        ..pushStyle(
          ui.TextStyle(
            color: const ui.Color(0xFF000000),
            fontFamily: 'Noto Sans Devanagari',
            fontFamilyFallback: const ['Noto Sans'],
            fontSize: fontSize,
          ),
        )
        ..addText(text);
      final paragraph = builder.build()
        ..layout(const ui.ParagraphConstraints(width: 900.0));
      final w = paragraph.maxIntrinsicWidth.ceil().clamp(1, 2000);
      final h = paragraph.height.ceil().clamp(1, 500);
      final recorder = ui.PictureRecorder();
      final canvas = ui.Canvas(recorder);
      canvas.drawParagraph(paragraph, ui.Offset.zero);
      final image = await recorder.endRecording().toImage(w, h);
      final byteData = await image.toByteData(format: ui.ImageByteFormat.png);
      image.dispose();
      return byteData!.buffer.asUint8List();
    }

    final samples = [
      'रघु पाटील',
      'सुवर्णहार',
      'दक्षिण मुंबई',
      'क्षत्रिय ज्ञान',
    ];
    final pngs = <String, Uint8List>{};
    for (final s in samples) {
      final png = await rasterizeDevanagari3x(s);
      expect(png.sublist(0, 4), equals([0x89, 0x50, 0x4E, 0x47])); // valid PNG
      pngs[s] = png;
    }

    // Build combined PDF with vector Noto Sans (Latin + ₹) and 3x PNG Devanagari images
    final pwDoc = pw.Document(
      theme: pw.ThemeData.withFont(
        base: baseFont,
        bold: boldFont,
        fontFallback: [devaFont],
      ),
    );
    pwDoc.addPage(
      pw.Page(
        build: (_) => pw.Column(
          crossAxisAlignment: pw.CrossAxisAlignment.start,
          children: [
            pw.Text('Amount: ₹1,23,456.78 — Test'),
            for (final s in samples)
              pw.Image(pw.MemoryImage(pngs[s]!), height: 14),
          ],
        ),
      ),
    );
    final pdfBytes = await pwDoc.save();
    expect(String.fromCharCodes(pdfBytes.take(4)), equals('%PDF'));
  });
}
