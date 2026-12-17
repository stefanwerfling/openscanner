import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../models/document.dart';
import '../services/document_store.dart';
import '../services/export_service.dart';
import '../services/ocr_service.dart';
import '../widgets/common.dart';

/// Zeigt den erkannten Text zum Bearbeiten, Kopieren und Teilen.
///
/// Bereits erkannter Text wird aus dem Speicher geladen; „Erneut erkennen“
/// startet die Texterkennung neu.
class OcrScreen extends StatefulWidget {
  const OcrScreen({super.key, required this.document, required this.pages});

  final ScanDocument document;
  final List<ScanPage> pages;

  @override
  State<OcrScreen> createState() => _OcrScreenState();
}

class _OcrScreenState extends State<OcrScreen> {
  final _controller = TextEditingController();
  bool _loading = true;
  double _progress = 0;
  String? _error;

  @override
  void initState() {
    super.initState();
    _run();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _run({bool force = false}) async {
    setState(() {
      _loading = true;
      _progress = 0;
      _error = null;
    });
    try {
      final results = await DocumentStore.instance.ensureOcr(
        widget.document,
        widget.pages,
        force: force,
        onProgress: (done, total) {
          if (mounted) setState(() => _progress = done / total);
        },
      );
      if (!mounted) return;
      setState(() {
        _controller.text = OcrService.joinPages(results.map((r) => r.text).toList());
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = '$e';
        _loading = false;
      });
    }
  }

  Future<void> _copy() async {
    await Clipboard.setData(ClipboardData(text: _controller.text));
    if (mounted) showSnack(context, 'Text kopiert');
  }

  @override
  Widget build(BuildContext context) {
    final hasText = !_loading && _error == null && _controller.text.isNotEmpty;
    return Scaffold(
      appBar: AppBar(
        title: const Text('Erkannter Text'),
        actions: [
          IconButton(
            tooltip: 'Erneut erkennen',
            icon: const Icon(Icons.refresh),
            onPressed: _loading ? null : () => _run(force: true),
          ),
          IconButton(
            tooltip: 'Kopieren',
            icon: const Icon(Icons.copy),
            onPressed: hasText ? _copy : null,
          ),
          IconButton(
            tooltip: 'Teilen',
            icon: const Icon(Icons.share_outlined),
            onPressed: hasText
                ? () => ExportService.shareText(_controller.text, subject: widget.document.name)
                : null,
          ),
        ],
      ),
      body: _loading
          ? Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  CircularProgressIndicator(value: _progress == 0 ? null : _progress),
                  const SizedBox(height: 16),
                  const Text('Text wird erkannt …'),
                ],
              ),
            )
          : _error != null
          ? Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Text('Texterkennung fehlgeschlagen:\n$_error', textAlign: TextAlign.center),
              ),
            )
          : _controller.text.isEmpty
          ? const Center(child: Text('Kein Text gefunden.'))
          : Padding(
              padding: const EdgeInsets.all(16),
              child: TextField(
                controller: _controller,
                maxLines: null,
                expands: true,
                textAlignVertical: TextAlignVertical.top,
                decoration: const InputDecoration(border: OutlineInputBorder()),
              ),
            ),
    );
  }
}
