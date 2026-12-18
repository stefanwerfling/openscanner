import 'package:flutter/material.dart';

import '../l10n/l10n.dart';
import '../services/ai_ocr_service.dart';
import '../services/app_settings.dart';
import '../widgets/common.dart';

/// Settings: scanner choice and the optional AI text recognition.
class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  final _keyController = TextEditingController();
  final _modelController = TextEditingController();
  final _urlController = TextEditingController();
  AiSettings? _settings;
  AppSettings? _app;
  bool _hasKey = false;
  bool _obscure = true;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _keyController.dispose();
    _modelController.dispose();
    _urlController.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    final settings = await AiOcrService.loadSettings();
    final app = await AppSettings.load();
    final key = await AiOcrService.apiKey();
    if (!mounted) return;
    setState(() {
      _settings = settings;
      _app = app;
      _hasKey = key != null;
      _modelController.text = settings.model;
      _urlController.text = settings.baseUrl;
    });
  }

  Future<void> _saveSettings() async {
    final s = _settings!;
    s
      ..model = _modelController.text.trim().isEmpty
          ? AiSettings.defaultModel
          : _modelController.text.trim()
      ..baseUrl = _urlController.text.trim().isEmpty
          ? AiSettings.defaultBaseUrl
          : _urlController.text.trim();
    await AiOcrService.saveSettings(s);
  }

  Future<void> _saveKey() async {
    final key = _keyController.text.trim();
    if (key.isEmpty) return;
    await AiOcrService.setApiKey(key);
    _keyController.clear();
    setState(() => _hasKey = true);
    if (mounted) showSnack(context, context.l10n.apiKeySaved);
  }

  Future<void> _deleteKey() async {
    final ok = await confirm(
      context,
      title: context.l10n.deleteApiKeyTitle,
      message: context.l10n.deleteApiKeyMessage,
    );
    if (!ok) return;
    await AiOcrService.deleteApiKey();
    setState(() => _hasKey = false);
  }

  /// Fetches the model list; this also verifies the address and the key.
  Future<List<String>?> _fetchModels() async {
    await _saveSettings();
    setState(() => _busy = true);
    try {
      return await AiOcrService.listModels(
        baseUrl: _settings!.baseUrl,
        key: await AiOcrService.apiKey(),
      );
    } catch (e) {
      if (mounted) {
        showSnack(context, context.l10n.errorWithDetails(describeError(context.l10n, e)));
      }
      return null;
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _test() async {
    final models = await _fetchModels();
    if (models == null || !mounted) return;
    final model = _settings!.model;
    showSnack(
      context,
      models.contains(model)
          ? context.l10n.connectionOkModelAvailable(model)
          : context.l10n.connectionOkModelMissing(model, models.length),
    );
  }

  Future<void> _pickModel() async {
    final models = await _fetchModels();
    if (models == null || !mounted) return;
    final picked = await showModalBottomSheet<String>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (ctx) => _ModelPicker(models: models, current: _settings!.model),
    );
    if (picked == null) return;
    _modelController.text = picked;
    await _saveSettings();
    setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final s = _settings;
    final theme = Theme.of(context);
    final l10n = context.l10n;
    return Scaffold(
      appBar: AppBar(title: Text(l10n.settings)),
      body: s == null
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              padding: const EdgeInsets.all(16),
              children: [
                _SectionTitle(l10n.scannerSection),
                Card(
                  clipBehavior: Clip.antiAlias,
                  child: SwitchListTile(
                    contentPadding: const EdgeInsets.fromLTRB(16, 6, 12, 6),
                    secondary: _IconBadge(
                      Icons.document_scanner_outlined,
                      theme.colorScheme.primaryContainer,
                      theme.colorScheme.onPrimaryContainer,
                    ),
                    title: Text(l10n.liveScanner),
                    subtitle: Text(l10n.liveScannerSubtitle),
                    value: _app!.liveScanner,
                    onChanged: (v) async {
                      _app!.liveScanner = v;
                      await _app!.save();
                      setState(() {});
                    },
                  ),
                ),
                const SizedBox(height: 16),
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Row(
                          children: [
                            _IconBadge(
                              Icons.auto_awesome,
                              theme.colorScheme.tertiaryContainer,
                              theme.colorScheme.onTertiaryContainer,
                            ),
                            const SizedBox(width: 16),
                            Expanded(
                              child: Text(l10n.aiOcrSection, style: theme.textTheme.titleMedium),
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),
                        Text(
                          l10n.aiOcrInfo,
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: theme.colorScheme.onSurfaceVariant,
                          ),
                        ),
                        const SizedBox(height: 16),
                        if (_hasKey)
                          ListTile(
                            contentPadding: EdgeInsets.zero,
                            leading: const Icon(Icons.key),
                            title: Text(l10n.apiKeyStored),
                            subtitle: Text(l10n.apiKeyStoredSubtitle),
                            trailing: TextButton(onPressed: _deleteKey, child: Text(l10n.delete)),
                          )
                        else
                          TextField(
                            controller: _keyController,
                            obscureText: _obscure,
                            autocorrect: false,
                            enableSuggestions: false,
                            decoration: InputDecoration(
                              labelText: l10n.apiKey,
                              hintText: 'sk-…',
                              suffixIcon: IconButton(
                                tooltip: _obscure ? l10n.show : l10n.hide,
                                icon: Icon(_obscure ? Icons.visibility : Icons.visibility_off),
                                onPressed: () => setState(() => _obscure = !_obscure),
                              ),
                            ),
                            onSubmitted: (_) => _saveKey(),
                          ),
                        if (!_hasKey) ...[
                          const SizedBox(height: 8),
                          Align(
                            alignment: Alignment.centerRight,
                            child: FilledButton(onPressed: _saveKey, child: Text(l10n.saveKey)),
                          ),
                        ],
                        const SizedBox(height: 16),
                        TextField(
                          controller: _modelController,
                          decoration: InputDecoration(
                            labelText: l10n.model,
                            suffixIcon: IconButton(
                              tooltip: l10n.loadModels,
                              icon: const Icon(Icons.list),
                              onPressed: _busy ? null : _pickModel,
                            ),
                          ),
                          onChanged: (_) => _saveSettings(),
                        ),
                        const SizedBox(height: 16),
                        TextField(
                          controller: _urlController,
                          keyboardType: TextInputType.url,
                          autocorrect: false,
                          decoration: InputDecoration(
                            labelText: l10n.serverAddress,
                            helperText: l10n.serverAddressHelper,
                            suffixIcon: IconButton(
                              tooltip: l10n.resetToOpenAi,
                              icon: const Icon(Icons.restart_alt),
                              onPressed: () {
                                _urlController.text = AiSettings.defaultBaseUrl;
                                _saveSettings();
                              },
                            ),
                          ),
                          onChanged: (_) => _saveSettings(),
                        ),
                        const SizedBox(height: 8),
                        SwitchListTile(
                          contentPadding: EdgeInsets.zero,
                          title: Text(l10n.askBeforeSending),
                          value: !s.consentGiven,
                          onChanged: (v) async {
                            s.consentGiven = !v;
                            await AiOcrService.saveSettings(s);
                            setState(() {});
                          },
                        ),
                        const SizedBox(height: 8),
                        OutlinedButton.icon(
                          onPressed: _busy ? null : _test,
                          icon: _busy
                              ? const SizedBox(
                                  width: 18,
                                  height: 18,
                                  child: CircularProgressIndicator(strokeWidth: 2),
                                )
                              : const Icon(Icons.wifi_tethering),
                          label: Text(l10n.testConnection),
                        ),
                      ],
                    ),
                  ),
                ),
                _SectionTitle(l10n.aboutSection),
                Card(
                  clipBehavior: Clip.antiAlias,
                  child: ListTile(
                    leading: _IconBadge(
                      Icons.info_outline,
                      theme.colorScheme.secondaryContainer,
                      theme.colorScheme.onSecondaryContainer,
                    ),
                    title: Text(l10n.aboutApp),
                    subtitle: const Text('OpenScanner 1.0.0'),
                    onTap: () => showAboutDialog(
                      context: context,
                      applicationName: 'OpenScanner',
                      applicationVersion: '1.0.0',
                      applicationIcon: const Icon(Icons.document_scanner_outlined, size: 40),
                      children: [Text(l10n.aboutText)],
                    ),
                  ),
                ),
              ],
            ),
    );
  }
}

/// Icon on a colored rounded square.
class _IconBadge extends StatelessWidget {
  const _IconBadge(this.icon, this.color, this.onColor);

  final IconData icon;
  final Color color;
  final Color onColor;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 40,
      height: 40,
      decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(12)),
      child: Icon(icon, color: onColor, size: 22),
    );
  }
}

class _SectionTitle extends StatelessWidget {
  const _SectionTitle(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(8, 20, 8, 8),
      child: Text(
        text,
        style: theme.textTheme.titleSmall?.copyWith(
          color: theme.colorScheme.primary,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }
}

class _ModelPicker extends StatefulWidget {
  const _ModelPicker({required this.models, required this.current});

  final List<String> models;
  final String current;

  @override
  State<_ModelPicker> createState() => _ModelPickerState();
}

class _ModelPickerState extends State<_ModelPicker> {
  String _filter = '';

  @override
  Widget build(BuildContext context) {
    final list = widget.models
        .where((m) => m.toLowerCase().contains(_filter.toLowerCase()))
        .toList();
    return SafeArea(
      child: SizedBox(
        height: MediaQuery.sizeOf(context).height * 0.7,
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: TextField(
                decoration: InputDecoration(
                  prefixIcon: const Icon(Icons.search),
                  hintText: context.l10n.searchModel,
                ),
                onChanged: (v) => setState(() => _filter = v),
              ),
            ),
            Expanded(
              child: ListView.builder(
                itemCount: list.length,
                itemBuilder: (_, i) => ListTile(
                  title: Text(list[i]),
                  selected: list[i] == widget.current,
                  onTap: () => Navigator.pop(context, list[i]),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
