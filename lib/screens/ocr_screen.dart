import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../models/document.dart';
import '../services/ai_ocr_service.dart';
import '../services/document_store.dart';
import '../services/export_service.dart';
import '../services/ocr_service.dart';
import '../widgets/common.dart';
import 'settings_screen.dart';

enum _Engine { offline, ai }

/// Zeigt den erkannten Text zum Bearbeiten, Kopieren und Teilen.
///
/// Standard ist die Offline-Erkennung (ML Kit). Die KI-Erkennung sendet
/// Seiten nur nach ausdrücklicher Wahl an den eingestellten Server.
/// Ergebnisse beider Verfahren werden pro Seite gespeichert.
class OcrScreen extends StatefulWidget {
  const OcrScreen({super.key, required this.document, required this.pages});

  final ScanDocument document;
  final List<ScanPage> pages;

  @override
  State<OcrScreen> createState() => _OcrScreenState();
}

class _OcrScreenState extends State<OcrScreen> {
  final _controller = TextEditingController();
  late _Engine _engine;
  bool _loading = true;
  double _progress = 0;
  String? _error;

  @override
  void initState() {
    super.initState();
    // Liegt schon KI-Text für alle Seiten vor, diesen zeigen.
    final allAi = widget.pages.every((p) => p.aiText != null);
    _engine = allAi || !OcrService.isSupported ? _Engine.ai : _Engine.offline;
    if (_engine == _Engine.ai && !allAi) {
      _loading = false;
    } else {
      _run();
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _run({bool force = false}) async {
    if (_engine == _Engine.ai && !await _aiAllowed(force)) {
      if (mounted) setState(() => _loading = false);
      return;
    }
    if (!mounted) return;
    setState(() {
      _loading = true;
      _progress = 0;
      _error = null;
    });
    void progress(int done, int total) {
      if (mounted) setState(() => _progress = done / total);
    }

    try {
      final List<String> texts;
      if (_engine == _Engine.offline) {
        final results = await DocumentStore.instance.ensureOcr(
          widget.document,
          widget.pages,
          force: force,
          onProgress: progress,
        );
        texts = results.map((r) => r.text).toList();
      } else {
        texts = await DocumentStore.instance.ensureAiText(
          widget.document,
          widget.pages,
          settings: await AiOcrService.loadSettings(),
          key: await AiOcrService.apiKey(),
          force: force,
          onProgress: progress,
        );
      }
      if (!mounted) return;
      setState(() {
        _controller.text = OcrService.joinPages(texts);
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

  /// Prüft Schlüssel und Zustimmung, bevor Bilder gesendet werden.
  /// Ohne Netzwerkzugriff, wenn bereits alle Seiten KI-Text haben.
  Future<bool> _aiAllowed(bool force) async {
    final needsSend = force || widget.pages.any((p) => p.aiText == null);
    if (!needsSend) return true;

    final settings = await AiOcrService.loadSettings();
    final key = await AiOcrService.apiKey();
    if (!mounted) return false;
    final isOpenAi = settings.host == Uri.parse(AiSettings.defaultBaseUrl).host;
    if (key == null && isOpenAi) {
      final open = await confirm(
        context,
        title: 'API-Schlüssel fehlt',
        message:
            'Für die KI-Erkennung wird ein OpenAI-API-Schlüssel benötigt. '
            'Jetzt in den Einstellungen eintragen?',
        confirmLabel: 'Einstellungen',
      );
      if (open && mounted) {
        await Navigator.push(
          context,
          MaterialPageRoute<void>(builder: (_) => const SettingsScreen()),
        );
      }
      return false;
    }
    if (settings.consentGiven) return true;

    final count = force ? widget.pages.length : widget.pages.where((p) => p.aiText == null).length;
    var remember = false;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setState) => AlertDialog(
          icon: const Icon(Icons.cloud_upload_outlined),
          title: const Text('Seiten senden?'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                '$count Seite(n) werden als Bild an ${settings.host} gesendet '
                '(Modell ${settings.model}) und dort ausgewertet. '
                '${isOpenAi ? 'Das verursacht Kosten auf deinem OpenAI-Konto.' : ''}',
              ),
              CheckboxListTile(
                contentPadding: EdgeInsets.zero,
                value: remember,
                onChanged: (v) => setState(() => remember = v ?? false),
                title: const Text('Nicht mehr fragen'),
              ),
            ],
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Abbrechen')),
            FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Senden')),
          ],
        ),
      ),
    );
    if (ok != true) return false;
    if (remember) {
      settings.consentGiven = true;
      await AiOcrService.saveSettings(settings);
    }
    return true;
  }

  void _switch(_Engine engine) {
    if (engine == _engine) return;
    setState(() {
      _engine = engine;
      _controller.clear();
      _error = null;
    });
    _run();
  }

  Future<void> _copy() async {
    await Clipboard.setData(ClipboardData(text: _controller.text));
    if (mounted) showSnack(context, 'Text kopiert');
  }

  @override
  Widget build(BuildContext context) {
    final hasText = !_loading && _error == null && _controller.text.isNotEmpty;
    final aiPending =
        _engine == _Engine.ai && !_loading && _error == null && _controller.text.isEmpty;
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
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
            child: SegmentedButton<_Engine>(
              segments: [
                if (OcrService.isSupported)
                  const ButtonSegment(
                    value: _Engine.offline,
                    icon: Icon(Icons.phone_android),
                    label: Text('Offline'),
                  ),
                const ButtonSegment(
                  value: _Engine.ai,
                  icon: Icon(Icons.auto_awesome),
                  label: Text('KI-Erkennung'),
                ),
              ],
              selected: {_engine},
              onSelectionChanged: _loading ? null : (s) => _switch(s.first),
            ),
          ),
          Expanded(child: _body(aiPending)),
        ],
      ),
    );
  }

  Widget _body(bool aiPending) {
    if (_loading) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            CircularProgressIndicator(value: _progress == 0 ? null : _progress),
            const SizedBox(height: 16),
            Text(_engine == _Engine.ai ? 'KI liest den Text …' : 'Text wird erkannt …'),
          ],
        ),
      );
    }
    if (_error != null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text('Texterkennung fehlgeschlagen:\n$_error', textAlign: TextAlign.center),
              const SizedBox(height: 16),
              OutlinedButton(onPressed: _run, child: const Text('Erneut versuchen')),
            ],
          ),
        ),
      );
    }
    if (aiPending) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text(
                'Die KI-Erkennung liest auch Handschrift, sendet die Seiten dafür aber '
                'an den eingestellten Server.',
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 16),
              FilledButton.icon(
                onPressed: _run,
                icon: const Icon(Icons.auto_awesome),
                label: const Text('Mit KI erkennen'),
              ),
            ],
          ),
        ),
      );
    }
    if (_controller.text.isEmpty) return const Center(child: Text('Kein Text gefunden.'));
    return Padding(
      padding: const EdgeInsets.all(16),
      child: TextField(
        controller: _controller,
        maxLines: null,
        expands: true,
        textAlignVertical: TextAlignVertical.top,
        decoration: const InputDecoration(border: OutlineInputBorder()),
      ),
    );
  }
}
