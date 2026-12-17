import 'package:flutter/material.dart';

import '../models/document.dart';
import '../services/document_store.dart';
import '../services/scan_service.dart';
import '../widgets/common.dart';
import 'document_screen.dart';
import 'export_sheet.dart';
import 'scan_actions.dart';
import 'settings_screen.dart';

enum _Sort { newest, oldest, name }

/// Dokumentenliste der Hauptebene oder eines Ordners ([folderId]).
class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key, this.folderId});

  final String? folderId;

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

  String get _query => _searchController.text.trim().toLowerCase();

  /// Ordner werden nur auf der Hauptebene angezeigt.
  List<ScanFolder> _visibleFolders() {
    if (widget.folderId != null) return const [];
    final query = _query;
    return _store.folders
        .where((f) => query.isEmpty || f.name.toLowerCase().contains(query))
        .toList()
      ..sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
  }

  /// Ohne Suche: Dokumente dieser Ebene. Mit Suche: alle Dokumente.
  List<ScanDocument> _visibleDocuments() {
    final query = _query;
    final source = query.isEmpty ? _store.documentsIn(widget.folderId) : _store.documents;
    final docs = source
        .where(
          (d) =>
              query.isEmpty ||
              d.name.toLowerCase().contains(query) ||
              d.pages.any(
                (pg) =>
                    (pg.ocrText?.toLowerCase().contains(query) ?? false) ||
                    (pg.aiText?.toLowerCase().contains(query) ?? false),
              ),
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
    final doc = await createDocumentFrom(context, source, folderId: widget.folderId);
    if (doc != null && mounted) await _open(doc);
  }

  Future<void> _createIdCard() async {
    final doc = await createIdCardDocument(context, folderId: widget.folderId);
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

  Future<void> _newFolder() async {
    final name = await promptText(context, title: 'Neuer Ordner', confirmLabel: 'Anlegen');
    if (name != null) await _store.createFolder(name);
  }

  void _openFolder(ScanFolder folder) =>
      Navigator.push(context, MaterialPageRoute(builder: (_) => HomeScreen(folderId: folder.id)));

  Future<void> _renameFolder(ScanFolder folder) async {
    final name = await promptText(context, title: 'Ordner umbenennen', initial: folder.name);
    if (name != null) await _store.renameFolder(folder, name);
  }

  Future<void> _deleteFolder(ScanFolder folder) async {
    final ok = await confirm(
      context,
      title: 'Ordner löschen?',
      message:
          'Der Ordner „${folder.name}“ wird gelöscht. Die enthaltenen Dokumente '
          'bleiben erhalten und wandern auf die Hauptebene.',
    );
    if (!ok) return;
    final inside = widget.folderId == folder.id;
    await _store.deleteFolder(folder);
    if (inside && mounted) Navigator.pop(context);
  }

  Future<void> _move(ScanDocument doc) async {
    const root = '__root__';
    const create = '__new__';
    final choice = await showModalBottomSheet<String>(
      context: context,
      showDragHandle: true,
      builder: (ctx) => SafeArea(
        child: ListView(
          shrinkWrap: true,
          children: [
            const ListTile(title: Text('Verschieben nach')),
            ListTile(
              leading: const Icon(Icons.home_outlined),
              title: const Text('Hauptebene'),
              selected: doc.folderId == null,
              onTap: () => Navigator.pop(ctx, root),
            ),
            for (final f in _store.folders)
              ListTile(
                leading: const Icon(Icons.folder_outlined),
                title: Text(f.name),
                selected: doc.folderId == f.id,
                onTap: () => Navigator.pop(ctx, f.id),
              ),
            ListTile(
              leading: const Icon(Icons.create_new_folder_outlined),
              title: const Text('Neuer Ordner …'),
              onTap: () => Navigator.pop(ctx, create),
            ),
          ],
        ),
      ),
    );
    if (choice == null || !mounted) return;
    if (choice == root) {
      await _store.moveDocument(doc, null);
    } else if (choice == create) {
      final name = await promptText(context, title: 'Neuer Ordner', confirmLabel: 'Anlegen');
      if (name == null) return;
      final folder = await _store.createFolder(name);
      await _store.moveDocument(doc, folder.id);
    } else {
      await _store.moveDocument(doc, choice);
    }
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
            : ListenableBuilder(
                listenable: _store,
                builder: (_, _) => Text(_store.folderById(widget.folderId)?.name ?? 'OpenScanner'),
              ),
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
              } else if (v == 'settings') {
                Navigator.push(
                  context,
                  MaterialPageRoute<void>(builder: (_) => const SettingsScreen()),
                );
              } else if (v == 'about') {
                _showAbout();
              } else if (v == 'newFolder') {
                _newFolder();
              } else if (v == 'renameFolder' || v == 'deleteFolder') {
                final folder = _store.folderById(widget.folderId);
                if (folder == null) return;
                v == 'renameFolder' ? _renameFolder(folder) : _deleteFolder(folder);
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
              if (widget.folderId == null)
                const PopupMenuItem(value: 'newFolder', child: Text('Neuer Ordner'))
              else ...[
                const PopupMenuItem(value: 'renameFolder', child: Text('Ordner umbenennen')),
                const PopupMenuItem(value: 'deleteFolder', child: Text('Ordner löschen')),
              ],
              const PopupMenuItem(value: 'settings', child: Text('Einstellungen')),
              const PopupMenuItem(value: 'about', child: Text('Über OpenScanner')),
            ],
          ),
        ],
      ),
      body: ListenableBuilder(
        listenable: _store,
        builder: (context, _) {
          final folders = _visibleFolders();
          final docs = _visibleDocuments();
          if (_query.isNotEmpty && folders.isEmpty && docs.isEmpty) {
            return const Center(child: Text('Keine passenden Dokumente gefunden.'));
          }
          if (folders.isEmpty && docs.isEmpty) {
            return widget.folderId == null
                ? const _EmptyState()
                : const Center(child: Text('Dieser Ordner ist leer.'));
          }
          return GridView.builder(
            padding: const EdgeInsets.fromLTRB(12, 12, 12, 96),
            gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
              maxCrossAxisExtent: 200,
              mainAxisSpacing: 12,
              crossAxisSpacing: 12,
              childAspectRatio: 0.62,
            ),
            itemCount: folders.length + docs.length,
            itemBuilder: (context, i) {
              if (i < folders.length) {
                final f = folders[i];
                return _FolderCard(
                  key: ValueKey(f.id),
                  folder: f,
                  count: _store.documentsIn(f.id).length,
                  onOpen: () => _openFolder(f),
                  onRename: () => _renameFolder(f),
                  onDelete: () => _deleteFolder(f),
                );
              }
              final d = docs[i - folders.length];
              return _DocumentCard(
                key: ValueKey(d.id),
                document: d,
                onOpen: () => _open(d),
                onRename: () => _rename(d),
                onMove: () => _move(d),
                onShare: () => showExportSheet(context, d),
                onDelete: () => _delete(d),
              );
            },
          );
        },
      ),
      floatingActionButton: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          if (ScanService.cameraSupported) ...[
            FloatingActionButton.small(
              heroTag: 'idcard',
              tooltip: 'Ausweis scannen',
              onPressed: _createIdCard,
              child: const Icon(Icons.badge_outlined),
            ),
            const SizedBox(height: 12),
          ],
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
    required this.onMove,
    required this.onShare,
    required this.onDelete,
  });

  final ScanDocument document;
  final VoidCallback onOpen;
  final VoidCallback onRename;
  final VoidCallback onMove;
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
                      PopupMenuItem(value: onMove, child: const Text('Verschieben')),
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

class _FolderCard extends StatelessWidget {
  const _FolderCard({
    super.key,
    required this.folder,
    required this.count,
    required this.onOpen,
    required this.onRename,
    required this.onDelete,
  });

  final ScanFolder folder;
  final int count;
  final VoidCallback onOpen;
  final VoidCallback onRename;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Card(
      clipBehavior: Clip.antiAlias,
      margin: EdgeInsets.zero,
      child: InkWell(
        onTap: onOpen,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Expanded(
              child: ColoredBox(
                color: theme.colorScheme.secondaryContainer,
                child: Icon(
                  Icons.folder_rounded,
                  size: 72,
                  color: theme.colorScheme.onSecondaryContainer,
                ),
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
                          folder.name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.titleSmall,
                        ),
                        Text(
                          count == 1 ? '1 Dokument' : '$count Dokumente',
                          style: theme.textTheme.bodySmall,
                        ),
                      ],
                    ),
                  ),
                  PopupMenuButton<VoidCallback>(
                    tooltip: 'Aktionen',
                    onSelected: (action) => action(),
                    itemBuilder: (_) => [
                      PopupMenuItem(value: onRename, child: const Text('Umbenennen')),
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
