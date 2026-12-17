import 'package:flutter/material.dart';

import '../models/document.dart';
import '../services/document_store.dart';
import '../services/scan_service.dart';
import '../widgets/common.dart';
import 'document_screen.dart';
import 'export_sheet.dart';
import 'scan_actions.dart';

enum _Sort { newest, oldest, name }

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  final _store = DocumentStore.instance;
  final _searchController = TextEditingController();
  bool _searching = false;
  _Sort _sort = _Sort.newest;

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  List<ScanDocument> _visibleDocuments() {
    final query = _searchController.text.trim().toLowerCase();
    final docs = _store.documents
        .where(
          (d) =>
              query.isEmpty ||
              d.name.toLowerCase().contains(query) ||
              d.pages.any((pg) => pg.ocrText?.toLowerCase().contains(query) ?? false),
        )
        .toList();
    switch (_sort) {
      case _Sort.newest:
        docs.sort((a, b) => b.updatedAt.compareTo(a.updatedAt));
      case _Sort.oldest:
        docs.sort((a, b) => a.updatedAt.compareTo(b.updatedAt));
      case _Sort.name:
        docs.sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
    }
    return docs;
  }

  Future<void> _open(ScanDocument doc) =>
      Navigator.push(context, MaterialPageRoute(builder: (_) => DocumentScreen(document: doc)));

  Future<void> _create(ScanSource source) async {
    final doc = await createDocumentFrom(context, source);
    if (doc != null && mounted) await _open(doc);
  }

  Future<void> _rename(ScanDocument doc) async {
    final name = await promptText(context, title: 'Umbenennen', initial: doc.name);
    if (name != null) await _store.rename(doc, name);
  }

  Future<void> _delete(ScanDocument doc) async {
    final ok = await confirm(
      context,
      title: 'Dokument löschen?',
      message: '„${doc.name}“ wird mit allen Seiten endgültig gelöscht.',
    );
    if (ok) await _store.deleteDocument(doc);
  }

  void _showAbout() {
    showAboutDialog(
      context: context,
      applicationName: 'OpenScanner',
      applicationVersion: '1.0.0',
      applicationIcon: const Icon(Icons.document_scanner_outlined, size: 40),
      children: const [
        Text(
          'Dokumente scannen, verbessern, als PDF teilen und Text erkennen.\n\n'
          'Ohne Werbung, ohne Konto, ohne Cloud. Alle Daten bleiben auf deinem Gerät.',
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: _searching
            ? TextField(
                controller: _searchController,
                autofocus: true,
                decoration: const InputDecoration(
                  hintText: 'Name oder erkannter Text',
                  border: InputBorder.none,
                ),
                onChanged: (_) => setState(() {}),
              )
            : const Text('OpenScanner'),
        actions: [
          IconButton(
            tooltip: _searching ? 'Suche schließen' : 'Suchen',
            icon: Icon(_searching ? Icons.close : Icons.search),
            onPressed: () => setState(() {
              _searching = !_searching;
              if (!_searching) _searchController.clear();
            }),
          ),
          PopupMenuButton<Object>(
            tooltip: 'Sortieren und mehr',
            onSelected: (v) {
              if (v is _Sort) {
                setState(() => _sort = v);
              } else if (v == 'about') {
                _showAbout();
              }
            },
            itemBuilder: (_) => [
              CheckedPopupMenuItem(
                value: _Sort.newest,
                checked: _sort == _Sort.newest,
                child: const Text('Neueste zuerst'),
              ),
              CheckedPopupMenuItem(
                value: _Sort.oldest,
                checked: _sort == _Sort.oldest,
                child: const Text('Älteste zuerst'),
              ),
              CheckedPopupMenuItem(
                value: _Sort.name,
                checked: _sort == _Sort.name,
                child: const Text('Nach Name'),
              ),
              const PopupMenuDivider(),
              const PopupMenuItem(value: 'about', child: Text('Über OpenScanner')),
            ],
          ),
        ],
      ),
      body: ListenableBuilder(
        listenable: _store,
        builder: (context, _) {
          final docs = _visibleDocuments();
          if (_store.documents.isEmpty) return const _EmptyState();
          if (docs.isEmpty) {
            return const Center(child: Text('Keine passenden Dokumente gefunden.'));
          }
          return GridView.builder(
            padding: const EdgeInsets.fromLTRB(12, 12, 12, 96),
            gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
              maxCrossAxisExtent: 200,
              mainAxisSpacing: 12,
              crossAxisSpacing: 12,
              childAspectRatio: 0.62,
            ),
            itemCount: docs.length,
            itemBuilder: (context, i) => _DocumentCard(
              key: ValueKey(docs[i].id),
              document: docs[i],
              onOpen: () => _open(docs[i]),
              onRename: () => _rename(docs[i]),
              onShare: () => showExportSheet(context, docs[i]),
              onDelete: () => _delete(docs[i]),
            ),
          );
        },
      ),
      floatingActionButton: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          FloatingActionButton.small(
            heroTag: 'import',
            tooltip: 'Bilder importieren',
            onPressed: () => _create(ScanSource.gallery),
            child: const Icon(Icons.photo_library_outlined),
          ),
          const SizedBox(height: 12),
          if (ScanService.cameraSupported)
            FloatingActionButton.extended(
              heroTag: 'scan',
              onPressed: () => _create(ScanSource.camera),
              icon: const Icon(Icons.document_scanner_outlined),
              label: const Text('Scannen'),
            ),
        ],
      ),
    );
  }
}

class _EmptyState extends StatelessWidget {
  const _EmptyState();

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.document_scanner_outlined, size: 72, color: theme.colorScheme.primary),
            const SizedBox(height: 16),
            Text('Noch keine Dokumente', style: theme.textTheme.titleLarge),
            const SizedBox(height: 8),
            Text(
              ScanService.cameraSupported
                  ? 'Tippe auf „Scannen“, um dein erstes Dokument zu erfassen.'
                  : 'Importiere Bilder, um ein Dokument anzulegen.',
              textAlign: TextAlign.center,
              style: theme.textTheme.bodyMedium,
            ),
          ],
        ),
      ),
    );
  }
}

class _DocumentCard extends StatelessWidget {
  const _DocumentCard({
    super.key,
    required this.document,
    required this.onOpen,
    required this.onRename,
    required this.onShare,
    required this.onDelete,
  });

  final ScanDocument document;
  final VoidCallback onOpen;
  final VoidCallback onRename;
  final VoidCallback onShare;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final store = DocumentStore.instance;
    final first = document.pages.isEmpty ? null : store.pageFile(document, document.pages.first);
    return Card(
      clipBehavior: Clip.antiAlias,
      margin: EdgeInsets.zero,
      child: InkWell(
        onTap: onOpen,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Expanded(
              child: Stack(
                fit: StackFit.expand,
                children: [
                  PageThumbnail(file: first),
                  Positioned(
                    right: 6,
                    bottom: 6,
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        color: Colors.black54,
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                        child: Text(
                          '${document.pages.length}',
                          style: const TextStyle(color: Colors.white, fontSize: 12),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(10, 6, 0, 6),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          document.name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.titleSmall,
                        ),
                        Text(formatDate(document.updatedAt), style: theme.textTheme.bodySmall),
                      ],
                    ),
                  ),
                  PopupMenuButton<VoidCallback>(
                    tooltip: 'Aktionen',
                    onSelected: (action) => action(),
                    itemBuilder: (_) => [
                      PopupMenuItem(value: onRename, child: const Text('Umbenennen')),
                      PopupMenuItem(value: onShare, child: const Text('Teilen')),
                      PopupMenuItem(value: onDelete, child: const Text('Löschen')),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
