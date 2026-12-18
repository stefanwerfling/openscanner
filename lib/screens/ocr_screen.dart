import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../l10n/l10n.dart';
import '../models/document.dart';
import '../services/ai_ocr_service.dart';
import '../services/document_store.dart';
import '../services/code_service.dart';
import '../services/export_service.dart';
import '../services/fact_service.dart';
import '../services/ocr_service.dart';
import '../widgets/common.dart';
import 'fact_bar.dart';
import 'settings_screen.dart';

enum _Engine { offline, ai }

/// Shows the recognized text for editing, copying and sharing.
///
/// Offline recognition (ML Kit) is the default. AI recognition only sends
/// pages to the configured server when explicitly chosen.
/// Results of both methods are stored per page.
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
  Object? _error;
  List<DocumentFact> _facts = const [];

  /// Incremented per extraction so a slow, outdated one is dropped.
  int _factRun = 0;

  @override
  void initState() {
    super.initState();
    // If AI text already exists for all pages, show it.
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
      _facts = const [];
      _factRun++;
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
        _controller.text = OcrService.joinPages(texts, context.l10n.pageHeader);
        _loading = false;
      });
      _loadFacts(texts.join('\n\n'));
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e;
        _loading = false;
      });
    }
  }

  /// Checks key and consent before images are sent.
  /// No network access if all pages already have AI text.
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
        title: context.l10n.apiKeyMissingTitle,
        message: context.l10n.apiKeyMissingMessage,
        confirmLabel: context.l10n.settings,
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
          title: Text(ctx.l10n.sendPagesTitle),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                [
                  ctx.l10n.sendPagesMessage(count, settings.host, settings.model),
                  if (isOpenAi) ctx.l10n.sendPagesCostNotice,
                ].join(' '),
              ),
              CheckboxListTile(
                contentPadding: EdgeInsets.zero,
                value: remember,
                onChanged: (v) => setState(() => remember = v ?? false),
                title: Text(ctx.l10n.dontAskAgain),
              ),
            ],
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, false), child: Text(ctx.l10n.cancel)),
            FilledButton(onPressed: () => Navigator.pop(ctx, true), child: Text(ctx.l10n.send)),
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

  Future<void> _loadFacts(String text) async {
    final run = ++_factRun;
    final store = DocumentStore.instance;
    final locale = Localizations.localeOf(context).toLanguageTag();
    // Codes first: a payment code is the most useful detail on an invoice.
    final codes = await CodeService.scan(
      [for (final page in widget.pages) store.originalFile(widget.document, page).path],
      locale: locale,
    );
    final facts = await FactService.extract(text);
    if (mounted && !_loading && run == _factRun) {
      setState(() => _facts = {...codes, ...facts}.toList());
    }
  }

  void _switch(_Engine engine) {
    if (engine == _engine) return;
    setState(() {
      _engine = engine;
      _controller.clear();
      _error = null;
      _facts = const [];
    });
    _run();
  }

  Future<void> _copy() async {
    await Clipboard.setData(ClipboardData(text: _controller.text));
    if (mounted) showSnack(context, context.l10n.textCopied);
  }

  @override
  Widget build(BuildContext context) {
    final hasText = !_loading && _error == null && _controller.text.isNotEmpty;
    final aiPending =
        _engine == _Engine.ai && !_loading && _error == null && _controller.text.isEmpty;
    final l10n = context.l10n;
    return Scaffold(
      appBar: AppBar(
        title: Text(l10n.recognizedText),
        actions: [
          IconButton(
            tooltip: l10n.recognizeAgain,
            icon: const Icon(Icons.refresh),
            onPressed: _loading ? null : () => _run(force: true),
          ),
          IconButton(
            tooltip: l10n.copy,
            icon: const Icon(Icons.copy),
            onPressed: hasText ? _copy : null,
          ),
          IconButton(
            tooltip: l10n.share,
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
                  ButtonSegment(
                    value: _Engine.offline,
                    icon: const Icon(Icons.phone_android),
                    label: Text(l10n.offline),
                  ),
                ButtonSegment(
                  value: _Engine.ai,
                  icon: const Icon(Icons.auto_awesome),
                  label: Text(l10n.aiRecognition),
                ),
              ],
              selected: {_engine},
              onSelectionChanged: _loading ? null : (s) => _switch(s.first),
            ),
          ),
          if (!_loading && _facts.isNotEmpty) FactBar(facts: _facts),
          Expanded(child: _body(aiPending)),
        ],
      ),
    );
  }

  Widget _body(bool aiPending) {
    final l10n = context.l10n;
    if (_loading) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            CircularProgressIndicator(value: _progress == 0 ? null : _progress),
            const SizedBox(height: 16),
            Text(_engine == _Engine.ai ? l10n.aiReadingText : l10n.recognizingText),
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
              Text(l10n.ocrFailed(describeError(l10n, _error!)), textAlign: TextAlign.center),
              const SizedBox(height: 16),
              OutlinedButton(onPressed: _run, child: Text(l10n.retry)),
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
              Text(l10n.aiPendingInfo, textAlign: TextAlign.center),
              const SizedBox(height: 16),
              FilledButton.icon(
                onPressed: _run,
                icon: const Icon(Icons.auto_awesome),
                label: Text(l10n.recognizeWithAi),
              ),
            ],
          ),
        ),
      );
    }
    if (_controller.text.isEmpty) return Center(child: Text(l10n.noTextFound));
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
