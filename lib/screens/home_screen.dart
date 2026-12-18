import 'package:flutter/material.dart';

import '../l10n/l10n.dart';
import '../models/document.dart';
import '../services/document_store.dart';
import '../services/scan_service.dart';
import '../widgets/common.dart';
import 'document_screen.dart';
import 'export_sheet.dart';
import 'scan_actions.dart';
import 'settings_screen.dart';

enum _Sort { newest, oldest, name }

/// Document list of the top level or of a folder ([folderId]).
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

  /// Folders are only shown on the top level.
  List<ScanFolder> _visibleFolders() {
    if (widget.folderId != null) return const [];
    final query = _query;
    return _store.folders
        .where((f) => query.isEmpty || f.name.toLowerCase().contains(query))
        .toList()
      ..sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
  }

  /// Without a search: documents of this level. With a search: all documents.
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
    final name = await promptText(context, title: context.l10n.rename, initial: doc.name);
    if (name != null) await _store.rename(doc, name);
  }

  Future<void> _delete(ScanDocument doc) async {
    final ok = await confirm(
      context,
      title: context.l10n.deleteDocumentTitle,
      message: context.l10n.deleteDocumentMessage(doc.name),
    );
    if (ok) await _store.deleteDocument(doc);
  }

  Future<String?> _promptFolderName() async {
    final l10n = context.l10n;
    final name = await promptText(context, title: l10n.newFolder, confirmLabel: l10n.create);
    if (name == null) return null;
    return name.trim().isEmpty ? l10n.newFolder : name;
  }

  Future<void> _newFolder() async {
    final name = await _promptFolderName();
    if (name != null) await _store.createFolder(name);
  }

  void _openFolder(ScanFolder folder) =>
      Navigator.push(context, MaterialPageRoute(builder: (_) => HomeScreen(folderId: folder.id)));

  Future<void> _renameFolder(ScanFolder folder) async {
    final name = await promptText(context, title: context.l10n.renameFolder, initial: folder.name);
    if (name != null) await _store.renameFolder(folder, name);
  }

  Future<void> _deleteFolder(ScanFolder folder) async {
    final ok = await confirm(
      context,
      title: context.l10n.deleteFolderTitle,
      message: context.l10n.deleteFolderMessage(folder.name),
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
            ListTile(title: Text(ctx.l10n.moveTo)),
            ListTile(
              leading: const Icon(Icons.home_outlined),
              title: Text(ctx.l10n.topLevel),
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
              title: Text(ctx.l10n.newFolderEllipsis),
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
      final name = await _promptFolderName();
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
      children: [Text(context.l10n.aboutText)],
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return Scaffold(
      appBar: AppBar(
        title: _searching
            ? TextField(
                controller: _searchController,
                autofocus: true,
                decoration: InputDecoration(hintText: l10n.searchHint, border: InputBorder.none),
                onChanged: (_) => setState(() {}),
              )
            : ListenableBuilder(
                listenable: _store,
                builder: (_, _) => Text(_store.folderById(widget.folderId)?.name ?? 'OpenScanner'),
              ),
        actions: [
          IconButton(
            tooltip: _searching ? l10n.closeSearch : l10n.search,
            icon: Icon(_searching ? Icons.close : Icons.search),
            onPressed: () => setState(() {
              _searching = !_searching;
              if (!_searching) _searchController.clear();
            }),
          ),
          PopupMenuButton<Object>(
            tooltip: l10n.sortAndMore,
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
                child: Text(l10n.sortNewest),
              ),
              CheckedPopupMenuItem(
                value: _Sort.oldest,
                checked: _sort == _Sort.oldest,
                child: Text(l10n.sortOldest),
              ),
              CheckedPopupMenuItem(
                value: _Sort.name,
                checked: _sort == _Sort.name,
                child: Text(l10n.sortByName),
              ),
              const PopupMenuDivider(),
              if (widget.folderId == null)
                PopupMenuItem(value: 'newFolder', child: Text(l10n.newFolder))
              else ...[
                PopupMenuItem(value: 'renameFolder', child: Text(l10n.renameFolder)),
                PopupMenuItem(value: 'deleteFolder', child: Text(l10n.deleteFolder)),
              ],
              PopupMenuItem(value: 'settings', child: Text(l10n.settings)),
              PopupMenuItem(value: 'about', child: Text(l10n.aboutApp)),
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
            return Center(child: Text(l10n.noMatchingDocuments));
          }
          if (folders.isEmpty && docs.isEmpty) {
            return widget.folderId == null
                ? const _EmptyState()
                : Center(child: Text(l10n.folderEmpty));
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
              tooltip: l10n.scanIdCard,
              onPressed: _createIdCard,
              child: const Icon(Icons.badge_outlined),
            ),
            const SizedBox(height: 12),
          ],
          FloatingActionButton.small(
            heroTag: 'import',
            tooltip: l10n.importImages,
            onPressed: () => _create(ScanSource.gallery),
            child: const Icon(Icons.photo_library_outlined),
          ),
          const SizedBox(height: 12),
          if (ScanService.cameraSupported)
            FloatingActionButton.extended(
              heroTag: 'scan',
              onPressed: () => _create(ScanSource.camera),
              icon: const Icon(Icons.document_scanner_outlined),
              label: Text(l10n.scan),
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
    final l10n = context.l10n;
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.document_scanner_outlined, size: 72, color: theme.colorScheme.primary),
            const SizedBox(height: 16),
            Text(l10n.noDocumentsYet, style: theme.textTheme.titleLarge),
            const SizedBox(height: 8),
            Text(
              ScanService.cameraSupported ? l10n.emptyHintCamera : l10n.emptyHintImport,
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
                        Text(
                          formatDate(context, document.updatedAt),
                          style: theme.textTheme.bodySmall,
                        ),
                      ],
                    ),
                  ),
                  PopupMenuButton<VoidCallback>(
                    tooltip: context.l10n.actions,
                    onSelected: (action) => action(),
                    itemBuilder: (_) => [
                      PopupMenuItem(value: onRename, child: Text(context.l10n.rename)),
                      PopupMenuItem(value: onMove, child: Text(context.l10n.move)),
                      PopupMenuItem(value: onShare, child: Text(context.l10n.share)),
                      PopupMenuItem(value: onDelete, child: Text(context.l10n.delete)),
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
                        Text(context.l10n.documentCount(count), style: theme.textTheme.bodySmall),
                      ],
                    ),
                  ),
                  PopupMenuButton<VoidCallback>(
                    tooltip: context.l10n.actions,
                    onSelected: (action) => action(),
                    itemBuilder: (_) => [
                      PopupMenuItem(value: onRename, child: Text(context.l10n.rename)),
                      PopupMenuItem(value: onDelete, child: Text(context.l10n.delete)),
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
