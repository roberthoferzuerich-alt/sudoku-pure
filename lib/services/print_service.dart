import 'dart:math';
import 'dart:typed_data';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';
import '../models/multi_sudoku_models.dart';
import 'qr_codec.dart';

enum PrintPaperOption {
  a4Portrait('A4 Hochformat', PdfPageFormat.a4),
  a4Landscape('A4 Querformat', PdfPageFormat.a4),
  a5Portrait('A5 Heftformat', PdfPageFormat.a5),
  letterPortrait('US Letter', PdfPageFormat.letter);

  final String label;
  final PdfPageFormat baseFormat;
  const PrintPaperOption(this.label, this.baseFormat);

  PdfPageFormat get format =>
      this == PrintPaperOption.a4Landscape ? baseFormat.landscape : baseFormat;
}

class PrintService {
  /// Druckt ein einzelnes Rätsel oder ein komplettes Multi-Sudoku-Heft mit frei wählbarem Format,
  /// Deckblatt, QR-Codes (zum Einscannen) und optionalen Lösungsseiten.
  static Future<void> printBooklet({
    required List<MultiSudokuGame> puzzles,
    required PrintPaperOption paper,
    required int perPage,
    required String title,
    required bool includeQr,
    required bool includeCover,
    required bool includeSolutions,
    required bool onlyGivens,
    String? printNo,
  }) async {
    if (puzzles.isEmpty) return;
    final doc = pw.Document();
    final pageFormat = paper.format;
    final now = DateTime.now();
    final dateStr =
        '${now.day.toString().padLeft(2, '0')}.${now.month.toString().padLeft(2, '0')}.${now.year}';
    final noPrefix = (printNo != null && printNo.isNotEmpty) ? '$printNo · ' : '';

    // 1. Optionales Deckblatt
    if (includeCover) {
      final first = puzzles.first;
      final desc = first.mode == 'multi'
          ? 'Multi-Sudoku · ${first.overlaps} Verschachtelungen (${first.subgrids.length} Sudokus)'
          : 'Klassisches 9×9 Sudoku';

      doc.addPage(
        pw.Page(
          pageFormat: pageFormat,
          margin: const pw.EdgeInsets.all(28),
          build: (_) => pw.Container(
            width: double.infinity,
            height: double.infinity,
            decoration: pw.BoxDecoration(
              border: pw.Border.all(color: PdfColors.blue900, width: 2),
              borderRadius: pw.BorderRadius.circular(10),
            ),
            padding: const pw.EdgeInsets.all(24),
            child: pw.Column(
              mainAxisAlignment: pw.MainAxisAlignment.center,
              children: [
                if (printNo != null && printNo.isNotEmpty) ...[
                  pw.Container(
                    padding: const pw.EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 4,
                    ),
                    decoration: pw.BoxDecoration(
                      border: pw.Border.all(color: PdfColors.blue900, width: 1.2),
                      borderRadius: pw.BorderRadius.circular(12),
                    ),
                    child: pw.Text(
                      'Druck-Nr. $printNo',
                      style: pw.TextStyle(
                        fontSize: 12,
                        fontWeight: pw.FontWeight.bold,
                        color: PdfColors.blue900,
                      ),
                    ),
                  ),
                  pw.SizedBox(height: 10),
                ],
                pw.Text(
                  title.isEmpty ? 'Sudoku Pure – Rätselheft' : title,
                  textAlign: pw.TextAlign.center,
                  style: pw.TextStyle(
                    fontSize: 26,
                    fontWeight: pw.FontWeight.bold,
                    color: PdfColors.blue900,
                  ),
                ),
                pw.SizedBox(height: 12),
                pw.Text(desc, style: const pw.TextStyle(fontSize: 14)),
                pw.SizedBox(height: 6),
                pw.Text(
                  '${puzzles.length} Rätsel · ${paper.label} · Erstellt am $dateStr',
                  style: const pw.TextStyle(
                    fontSize: 11,
                    color: PdfColors.grey700,
                  ),
                ),
                pw.SizedBox(height: 28),
                pw.Container(
                  padding: const pw.EdgeInsets.all(14),
                  decoration: pw.BoxDecoration(
                    border: pw.Border.all(color: PdfColors.grey500),
                    borderRadius: pw.BorderRadius.circular(8),
                  ),
                  child: pw.Text(
                    includeQr
                        ? 'Tipp: Jedes leere Rätsel enthält einen QR-Code. Scanne ihn mit Sudoku Pure (Flutter oder Web-App), um das Rätsel digital weiterzuspielen.'
                        : 'Viel Spaß beim Lösen dieses Rätselhefts!',
                    textAlign: pw.TextAlign.center,
                    style: const pw.TextStyle(fontSize: 10),
                  ),
                ),
              ],
            ),
          ),
        ),
      );
    }

    final usableW = pageFormat.availableWidth;
    final usableH = pageFormat.availableHeight - 54;

    // 2. Rätselseiten
    final totalPages = (puzzles.length / perPage).ceil();
    for (int p = 0; p < totalPages; p++) {
      final slice = puzzles.sublist(
        p * perPage,
        min((p + 1) * perPage, puzzles.length),
      );

      final bool isLandscape = paper == PrintPaperOption.a4Landscape;
      final int cols = perPage == 4 || (perPage == 2 && isLandscape) ? 2 : 1;
      final int rows = (perPage / cols).ceil();
      final double maxBoardSize =
          min(usableW / cols - (includeQr ? 72 : 16), usableH / rows - 32);

      doc.addPage(
        pw.Page(
          pageFormat: pageFormat,
          margin: const pw.EdgeInsets.all(22),
          build: (_) => pw.Column(
            children: [
              pw.Row(
                mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                children: [
                  pw.Text(
                    '$noPrefix${title.isEmpty ? 'Sudoku Pure' : title}',
                    style: pw.TextStyle(
                      fontWeight: pw.FontWeight.bold,
                      fontSize: 10,
                    ),
                  ),
                  pw.Text(
                    '${paper.label} · Seite ${p + 1}/$totalPages',
                    style: const pw.TextStyle(
                      fontSize: 9,
                      color: PdfColors.grey700,
                    ),
                  ),
                ],
              ),
              pw.Divider(color: PdfColors.blue900, thickness: 1),
              pw.Expanded(
                child: pw.GridView(
                  crossAxisCount: cols,
                  childAspectRatio: (usableW / cols) / (usableH / rows),
                  mainAxisSpacing: 8,
                  crossAxisSpacing: 8,
                  children: List.generate(slice.length, (i) {
                    final game = slice[i];
                    final numIdx = p * perPage + i + 1;
                    final qrData = includeQr
                        ? SudokuQrCodec.encodeGame(game, onlyGivens: onlyGivens)
                        : null;
                    return _buildPuzzlePdfCard(
                      game: game,
                      heading:
                          'Rätsel #$numIdx · ${game.title} (${game.difficulty})',
                      maxBoardSize: maxBoardSize.clamp(110.0, 440.0),
                      showSolution: false,
                      onlyGivens: onlyGivens,
                      qrPayload: qrData,
                    );
                  }),
                ),
              ),
            ],
          ),
        ),
      );
    }

    // 3. Optionale Lösungsseiten
    if (includeSolutions) {
      final solPerPage = puzzles.first.mode == 'multi' ? 2 : 4;
      final solPages = (puzzles.length / solPerPage).ceil();
      final int cols = solPerPage == 4 ? 2 : 1;
      final int rows = (solPerPage / cols).ceil();
      final double solMaxSize = min(usableW / cols - 20, usableH / rows - 32);

      for (int sp = 0; sp < solPages; sp++) {
        final slice = puzzles.sublist(
          sp * solPerPage,
          min((sp + 1) * solPerPage, puzzles.length),
        );
        doc.addPage(
          pw.Page(
            pageFormat: pageFormat,
            margin: const pw.EdgeInsets.all(22),
            build: (_) => pw.Column(
              children: [
                pw.Row(
                  mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                  children: [
                    pw.Text(
                      'Lösungen $noPrefix$title',
                      style: pw.TextStyle(
                        fontWeight: pw.FontWeight.bold,
                        fontSize: 10,
                      ),
                    ),
                    pw.Text(
                      'Lösungsseite ${sp + 1}/$solPages',
                      style: const pw.TextStyle(
                        fontSize: 9,
                        color: PdfColors.grey700,
                      ),
                    ),
                  ],
                ),
                pw.Divider(color: PdfColors.blue900, thickness: 1),
                pw.Expanded(
                  child: pw.GridView(
                    crossAxisCount: cols,
                    childAspectRatio: (usableW / cols) / (usableH / rows),
                    mainAxisSpacing: 8,
                    crossAxisSpacing: 8,
                    children: List.generate(slice.length, (i) {
                      final game = slice[i];
                      final numIdx = sp * solPerPage + i + 1;
                      return _buildPuzzlePdfCard(
                        game: game,
                        heading: 'Lösung #$numIdx (${game.difficulty})',
                        maxBoardSize: solMaxSize.clamp(110.0, 380.0),
                        showSolution: true,
                        onlyGivens: false,
                        qrPayload: null,
                      );
                    }),
                  ),
                ),
              ],
            ),
          ),
        );
      }
    }

    await Printing.layoutPdf(onLayout: (_) async => doc.save());
  }

  /// Druckt ein fotografiertes oder aus der Galerie geladenes Foto aus einem Papier-Heft
  /// direkt als sauberes PDF/Druckblatt – optional mit Titel & QR-Code zum Web-Export.
  static Future<void> printBookletPhoto({
    required Uint8List imageBytes,
    required PrintPaperOption paper,
    String title = 'Gescanntes Heft-Sudoku',
    String? qrPayload,
  }) async {
    final doc = pw.Document();
    final image = pw.MemoryImage(imageBytes);
    final now = DateTime.now();
    final dateStr =
        '${now.day.toString().padLeft(2, '0')}.${now.month.toString().padLeft(2, '0')}.${now.year}';

    doc.addPage(
      pw.Page(
        pageFormat: paper.format,
        margin: const pw.EdgeInsets.all(20),
        build: (_) => pw.Column(
          crossAxisAlignment: pw.CrossAxisAlignment.stretch,
          children: [
            pw.Row(
              mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
              children: [
                pw.Text(
                  title,
                  style: pw.TextStyle(
                    fontSize: 14,
                    fontWeight: pw.FontWeight.bold,
                    color: PdfColors.blue900,
                  ),
                ),
                pw.Text(
                  '${paper.label} · $dateStr',
                  style: const pw.TextStyle(
                    fontSize: 9,
                    color: PdfColors.grey700,
                  ),
                ),
              ],
            ),
            pw.Divider(color: PdfColors.blue900),
            pw.SizedBox(height: 8),
            pw.Expanded(
              child: pw.Center(
                child: pw.Image(image, fit: pw.BoxFit.contain),
              ),
            ),
            if (qrPayload != null && qrPayload.isNotEmpty) ...[
              pw.SizedBox(height: 10),
              pw.Row(
                mainAxisAlignment: pw.MainAxisAlignment.end,
                children: [
                  pw.Column(
                    crossAxisAlignment: pw.CrossAxisAlignment.end,
                    children: [
                      pw.Text(
                        'Digitalisiert für Sudoku Pure Web',
                        style: pw.TextStyle(
                          fontSize: 8,
                          fontWeight: pw.FontWeight.bold,
                        ),
                      ),
                      pw.Text(
                        'QR-Code im Heft-Scanner einlesen',
                        style: const pw.TextStyle(
                          fontSize: 7,
                          color: PdfColors.grey700,
                        ),
                      ),
                    ],
                  ),
                  pw.SizedBox(width: 8),
                  pw.BarcodeWidget(
                    barcode: pw.Barcode.qrCode(),
                    data: qrPayload,
                    width: 56,
                    height: 56,
                  ),
                ],
              ),
            ],
          ],
        ),
      ),
    );

    await Printing.layoutPdf(onLayout: (_) async => doc.save());
  }

  static pw.Widget _buildPuzzlePdfCard({
    required MultiSudokuGame game,
    required String heading,
    required double maxBoardSize,
    required bool showSolution,
    required bool onlyGivens,
    String? qrPayload,
  }) {
    final maxDim = max(game.rows, game.cols);
    final cellSize = max(7.0, maxBoardSize / maxDim);
    final fontSize = max(5.5, cellSize * 0.58);

    final gridWidget = pw.Column(
      mainAxisSize: pw.MainAxisSize.min,
      children: List.generate(game.rows, (r) {
        return pw.Row(
          mainAxisSize: pw.MainAxisSize.min,
          children: List.generate(game.cols, (c) {
            final cell = game.cells['$r,$c'];
            if (cell == null) {
              return pw.SizedBox(width: cellSize, height: cellSize);
            }

            bool bTop = false;
            bool bBottom = false;
            bool bLeft = false;
            bool bRight = false;
            for (final sgId in cell.subgrids) {
              final sg = game.subgrids[sgId];
              final lr = r - sg.rowOffset;
              final lc = c - sg.colOffset;
              if (lr == 0 || lr % 3 == 0) bTop = true;
              if (lr == 8 || lr % 3 == 2) bBottom = true;
              if (lc == 0 || lc % 3 == 0) bLeft = true;
              if (lc == 8 || lc % 3 == 2) bRight = true;
            }

            String text = '';
            bool bold = false;
            if (showSolution) {
              text = '${cell.actualValue}';
              bold = cell.isLocked;
            } else if (onlyGivens) {
              if (cell.isLocked) {
                text = '${cell.actualValue}';
                bold = true;
              }
            } else {
              if (cell.isLocked) {
                text = '${cell.actualValue}';
                bold = true;
              } else if (cell.userValue != null) {
                text = '${cell.userValue}';
              }
            }

            return pw.Container(
              width: cellSize,
              height: cellSize,
              decoration: pw.BoxDecoration(
                color: cell.isOverlap ? PdfColors.blue50 : PdfColors.white,
                border: pw.Border(
                  top: pw.BorderSide(
                    width: bTop ? 1.4 : 0.35,
                    color: bTop ? PdfColors.black : PdfColors.grey500,
                  ),
                  bottom: pw.BorderSide(
                    width: bBottom ? 1.4 : 0.35,
                    color: bBottom ? PdfColors.black : PdfColors.grey500,
                  ),
                  left: pw.BorderSide(
                    width: bLeft ? 1.4 : 0.35,
                    color: bLeft ? PdfColors.black : PdfColors.grey500,
                  ),
                  right: pw.BorderSide(
                    width: bRight ? 1.4 : 0.35,
                    color: bRight ? PdfColors.black : PdfColors.grey500,
                  ),
                ),
              ),
              child: pw.Center(
                child: text.isNotEmpty
                    ? pw.Text(
                        text,
                        style: pw.TextStyle(
                          fontSize: fontSize,
                          fontWeight: bold
                              ? pw.FontWeight.bold
                              : pw.FontWeight.normal,
                          color: bold ? PdfColors.black : PdfColors.blue800,
                        ),
                      )
                    : pw.SizedBox(),
              ),
            );
          }),
        );
      }),
    );

    return pw.Column(
      mainAxisAlignment: pw.MainAxisAlignment.center,
      children: [
        pw.Text(
          heading,
          style: pw.TextStyle(fontSize: 8.5, fontWeight: pw.FontWeight.bold),
        ),
        pw.SizedBox(height: 4),
        pw.Row(
          mainAxisAlignment: pw.MainAxisAlignment.center,
          crossAxisAlignment: pw.CrossAxisAlignment.center,
          children: [
            gridWidget,
            if (qrPayload != null) ...[
              pw.SizedBox(width: 8),
              pw.Column(
                mainAxisSize: pw.MainAxisSize.min,
                children: [
                  pw.BarcodeWidget(
                    barcode: pw.Barcode.qrCode(),
                    data: qrPayload,
                    width: 52,
                    height: 52,
                  ),
                  pw.SizedBox(height: 2),
                  pw.Text(
                    'Scan-Code',
                    style: const pw.TextStyle(
                      fontSize: 6.5,
                      color: PdfColors.grey700,
                    ),
                  ),
                ],
              ),
            ],
          ],
        ),
      ],
    );
  }
}
