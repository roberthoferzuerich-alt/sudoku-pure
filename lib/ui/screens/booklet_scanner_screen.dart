import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';
import 'package:provider/provider.dart';
import 'package:qr_flutter/qr_flutter.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../providers/multi_game_provider.dart';
import '../../services/multi_sudoku_engine.dart';
import '../../services/print_service.dart';
import '../../services/qr_codec.dart';
import 'multi_game_screen.dart';

class BookletScannerScreen extends StatefulWidget {
  const BookletScannerScreen({super.key});

  @override
  State<BookletScannerScreen> createState() => _BookletScannerScreenState();
}

class _BookletScannerScreenState extends State<BookletScannerScreen> {
  final ImagePicker _picker = ImagePicker();
  final MultiSudokuEngine _engine = MultiSudokuEngine();
  final TextEditingController _codeCtrl = TextEditingController();
  final TextEditingController _photoTitleCtrl =
      TextEditingController(text: 'Heft-Sudoku Foto');

  Uint8List? _photoBytes;
  PrintPaperOption _photoPaper = PrintPaperOption.a4Portrait;
  int _overlaps = 0; // 0 = 9x9, 1..8 = Multi-Sudoku
  final Map<String, int> _givens = {};
  String? _selectedKey;
  String? _statusMessage;
  bool _statusIsError = false;

  @override
  void dispose() {
    _codeCtrl.dispose();
    _photoTitleCtrl.dispose();
    super.dispose();
  }

  Future<void> _pickPhoto(ImageSource source) async {
    try {
      final file = await _picker.pickImage(
        source: source,
        imageQuality: 92,
      );
      if (file == null) return;
      final bytes = await file.readAsBytes();
      setState(() {
        _photoBytes = bytes;
        _statusMessage =
            'Foto geladen! Du kannst es jetzt direkt drucken oder unten digitalisieren & in die Web-App exportieren.';
        _statusIsError = false;
      });
    } catch (e) {
      setState(() {
        _statusMessage = 'Foto konnte nicht geladen werden: $e';
        _statusIsError = true;
      });
    }
  }

  Future<void> _printPhoto() async {
    if (_photoBytes == null) return;
    final payload = _givens.length >= 10
        ? SudokuQrCodec.encodeGivens(_overlaps, _givens)
        : null;
    await PrintService.printBookletPhoto(
      imageBytes: _photoBytes!,
      paper: _photoPaper,
      title: _photoTitleCtrl.text.trim().isEmpty
          ? 'Heft-Sudoku Foto'
          : _photoTitleCtrl.text.trim(),
      qrPayload: payload,
    );
  }

  void _importFromCode() {
    final decoded = SudokuQrCodec.decodePayload(_codeCtrl.text);
    if (decoded == null) {
      setState(() {
        _statusMessage =
            'Ungültiger Code. Erwartet wird ein Sudoku-Pure-Code (SP1|...).';
        _statusIsError = true;
      });
      return;
    }
    setState(() {
      _overlaps = decoded.overlaps;
      _givens
        ..clear()
        ..addAll(decoded.givensMap);
      _selectedKey = null;
      _statusMessage =
          'Code geladen (${_givens.length} Vorgaben). Bereit zum Spielen oder Exportieren!';
      _statusIsError = false;
    });
  }

  void _validateGivens() {
    if (_givens.length < 10) {
      setState(() {
        _statusMessage =
            'Bitte mindestens 10 Vorgaben eintragen (aktuell ${_givens.length}).';
        _statusIsError = true;
      });
      return;
    }
    final sol = _engine.solveMultiSudoku(_overlaps, _givens);
    setState(() {
      if (sol != null) {
        _statusMessage =
            'Perfekt! Das erfasste Rätsel (${_givens.length} Vorgaben) ist gültig und lösbar.';
        _statusIsError = false;
      } else {
        _statusMessage =
            'Widerspruch oder nicht lösbar – bitte doppelte Ziffern prüfen.';
        _statusIsError = true;
      }
    });
  }

  void _playInFlutter() {
    final game = _engine.buildGameFromGivens(_overlaps, _givens);
    if (game == null) {
      setState(() {
        _statusMessage =
            'Rätsel ist noch nicht lösbar – bitte Ziffern im Raster prüfen.';
        _statusIsError = true;
      });
      return;
    }
    context.read<MultiGameProvider>().loadGame(game);
    Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => const MultiGameScreen()),
    );
  }

  void _exportToWebApp() {
    final payload = SudokuQrCodec.encodeGivens(_overlaps, _givens);
    final provider = context.read<MultiGameProvider>();
    final urlCtrl = TextEditingController(text: provider.webAppUrl);

    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('In Web-App exportieren'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text(
                'Öffne das Rätsel direkt in Sudoku Pure Web oder scanne den QR-Code mit der Web-App:',
                style: TextStyle(fontSize: 13),
              ),
              const SizedBox(height: 12),
              Container(
                padding: const EdgeInsets.all(8),
                color: Colors.white,
                child: QrImageView(data: payload, size: 185),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: urlCtrl,
                decoration: const InputDecoration(
                  labelText: 'Ziel-URL der Web-App',
                  border: OutlineInputBorder(),
                  isDense: true,
                ),
              ),
            ],
          ),
        ),
        actions: [
          TextButton.icon(
            onPressed: () {
              Clipboard.setData(ClipboardData(text: payload));
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(content: Text('Export-Code kopiert!')),
              );
            },
            icon: const Icon(Icons.copy, size: 18),
            label: const Text('Code kopieren'),
          ),
          ElevatedButton.icon(
            onPressed: () async {
              await provider.setWebAppUrl(urlCtrl.text);
              final uri = SudokuQrCodec.buildWebAppImportUri(
                urlCtrl.text,
                payload,
              );
              await launchUrl(uri, mode: LaunchMode.externalApplication);
            },
            icon: const Icon(Icons.open_in_browser, size: 18),
            label: const Text('Web-App starten'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final cfg = MultiSudokuEngine.getLayoutConfig(_overlaps);

    return Scaffold(
      appBar: AppBar(title: const Text('Heft-Scanner, Fotodruck & Export')),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // 1. Foto aus Heft aufnehmen / wählen & direkt drucken
            Card(
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14),
              ),
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const Text(
                      '1. Foto aus einem Heft aufnehmen & drucken',
                      style: TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 15,
                      ),
                    ),
                    const SizedBox(height: 10),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        ElevatedButton.icon(
                          onPressed: () => _pickPhoto(ImageSource.camera),
                          icon: const Icon(Icons.camera_alt),
                          label: const Text('Kamera'),
                        ),
                        OutlinedButton.icon(
                          onPressed: () => _pickPhoto(ImageSource.gallery),
                          icon: const Icon(Icons.photo_library),
                          label: const Text('Galerie'),
                        ),
                      ],
                    ),
                    if (_photoBytes != null) ...[
                      const SizedBox(height: 12),
                      ClipRRect(
                        borderRadius: BorderRadius.circular(10),
                        child: Image.memory(
                          _photoBytes!,
                          height: 210,
                          fit: BoxFit.contain,
                        ),
                      ),
                      const SizedBox(height: 10),
                      Row(
                        children: [
                          Expanded(
                            child: TextField(
                              controller: _photoTitleCtrl,
                              decoration: const InputDecoration(
                                labelText: 'Drucktitel',
                                border: OutlineInputBorder(),
                                isDense: true,
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: DropdownButtonFormField<PrintPaperOption>(
                              initialValue: _photoPaper,
                              decoration: const InputDecoration(
                                labelText: 'Format',
                                border: OutlineInputBorder(),
                                isDense: true,
                              ),
                              items: PrintPaperOption.values
                                  .map(
                                    (p) => DropdownMenuItem(
                                      value: p,
                                      child: Text(
                                        p.label,
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                    ),
                                  )
                                  .toList(),
                              onChanged: (v) => setState(
                                () =>
                                    _photoPaper = v ?? PrintPaperOption.a4Portrait,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      ElevatedButton.icon(
                        onPressed: _printPhoto,
                        icon: const Icon(Icons.print, color: Colors.white),
                        label: const Text(
                          'Foto aus Heft drucken / PDF',
                          style: TextStyle(color: Colors.white),
                        ),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: Colors.blue.shade700,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),

            const SizedBox(height: 14),

            // 2. QR-/Export-Code einlesen
            Card(
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14),
              ),
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const Text(
                      '2. Heft-Code (SP1|...) laden oder Raster digitalisieren',
                      style: TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 15,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        Expanded(
                          child: TextField(
                            controller: _codeCtrl,
                            decoration: const InputDecoration(
                              hintText: 'SP1|4|M|... Code einfügen',
                              border: OutlineInputBorder(),
                              isDense: true,
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        ElevatedButton(
                          onPressed: _importFromCode,
                          child: const Text('Laden'),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    Text(
                      _overlaps == 0
                          ? 'Raster-Typ: Klassisches 9×9 Sudoku'
                          : _overlaps == 9
                              ? 'Raster-Typ: Heft-Variante 3×6 (2 Sudokus, 15×12)'
                              : 'Raster-Typ: $_overlaps Verschachtelung${_overlaps > 1 ? 'en' : ''} (${cfg.title})',
                      style: const TextStyle(fontWeight: FontWeight.w600),
                    ),
                    Slider(
                      value: _overlaps.toDouble(),
                      min: 0,
                      max: 9,
                      divisions: 9,
                      label: _overlaps == 0
                          ? '9×9'
                          : (_overlaps == 9 ? '3×6 Heft' : '$_overlaps'),
                      onChanged: (v) {
                        final next = v.round();
                        final nextCfg = MultiSudokuEngine.getLayoutConfig(next);
                        setState(() {
                          _overlaps = next;
                          _givens.removeWhere(
                            (k, _) => !nextCfg.cellSubgrids.containsKey(k),
                          );
                          _selectedKey = null;
                        });
                      },
                    ),

                    // Interaktives Editor-Raster
                    Container(
                      padding: const EdgeInsets.all(6),
                      decoration: BoxDecoration(
                        color: Colors.grey.shade100,
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: SingleChildScrollView(
                        scrollDirection: Axis.horizontal,
                        child: _buildEditorGrid(cfg),
                      ),
                    ),
                    const SizedBox(height: 8),
                    // Ziffernleiste zum Eintragen
                    Row(
                      children: [
                        ...List.generate(9, (i) {
                          final n = i + 1;
                          return Expanded(
                            child: GestureDetector(
                              onTap: () {
                                if (_selectedKey == null) return;
                                setState(() => _givens[_selectedKey!] = n);
                              },
                              child: Container(
                                margin: const EdgeInsets.symmetric(horizontal: 1.5),
                                padding: const EdgeInsets.symmetric(vertical: 8),
                                decoration: BoxDecoration(
                                  color: Colors.blue.shade50,
                                  borderRadius: BorderRadius.circular(6),
                                ),
                                child: Center(
                                  child: Text(
                                    '$n',
                                    style: TextStyle(
                                      fontWeight: FontWeight.bold,
                                      color: Colors.blue.shade800,
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          );
                        }),
                        IconButton(
                          tooltip: 'Feld leeren',
                          icon: const Icon(Icons.backspace_outlined, size: 20),
                          onPressed: () {
                            if (_selectedKey == null) return;
                            setState(() => _givens.remove(_selectedKey));
                          },
                        ),
                      ],
                    ),
                    if (_statusMessage != null) ...[
                      const SizedBox(height: 10),
                      Container(
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(
                          color: _statusIsError
                              ? Colors.red.shade50
                              : Colors.green.shade50,
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Text(
                          _statusMessage!,
                          style: TextStyle(
                            color: _statusIsError
                                ? Colors.red.shade900
                                : Colors.green.shade900,
                            fontSize: 13,
                          ),
                        ),
                      ),
                    ],
                    const SizedBox(height: 12),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        OutlinedButton.icon(
                          onPressed: _validateGivens,
                          icon: const Icon(Icons.check_circle_outline),
                          label: const Text('Prüfen'),
                        ),
                        ElevatedButton.icon(
                          onPressed: _playInFlutter,
                          icon: const Icon(Icons.play_arrow, color: Colors.white),
                          label: const Text(
                            'In App spielen',
                            style: TextStyle(color: Colors.white),
                          ),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: Colors.green.shade600,
                          ),
                        ),
                        ElevatedButton.icon(
                          onPressed: _exportToWebApp,
                          icon: const Icon(Icons.open_in_browser, color: Colors.white),
                          label: const Text(
                            'In Web-App exportieren',
                            style: TextStyle(color: Colors.white),
                          ),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: Colors.blue.shade700,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildEditorGrid(dynamic cfg) {
    final double cellSize = (310 / cfg.cols).clamp(15.0, 32.0);
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: List.generate(cfg.rows as int, (r) {
        return Row(
          mainAxisSize: MainAxisSize.min,
          children: List.generate(cfg.cols as int, (c) {
            final key = '$r,$c';
            final sgs = cfg.cellSubgrids[key] as List<int>?;
            if (sgs == null) {
              return SizedBox(width: cellSize, height: cellSize);
            }
            final isSel = _selectedKey == key;
            final val = _givens[key];
            return GestureDetector(
              onTap: () => setState(() => _selectedKey = key),
              child: Container(
                width: cellSize,
                height: cellSize,
                decoration: BoxDecoration(
                  color: isSel
                      ? Colors.blue.shade300
                      : (sgs.length > 1 ? Colors.blue.shade50 : Colors.white),
                  border: Border.all(
                    color: Colors.grey.shade600,
                    width: 0.5,
                  ),
                ),
                child: Center(
                  child: val != null
                      ? Text(
                          '$val',
                          style: TextStyle(
                            fontSize: cellSize * 0.56,
                            fontWeight: FontWeight.bold,
                          ),
                        )
                      : null,
                ),
              ),
            );
          }),
        );
      }),
    );
  }
}
