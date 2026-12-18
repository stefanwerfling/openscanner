import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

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
  final _scroll = ScrollController();
  _Sort _sort = _Sort.newest;
  bool _showFab = false;

  @override
  void initState() {
    super.initState();
    _scroll.addListener(() {
      // Roughly when the quick action tiles leave the screen.
      final show = _scroll.offset > 230;
      if (show != _showFab) setState(() => _showFab = show);
    });
  }

  @override
  void dispose() {
    _searchController.dispose();
    _scroll.dispose();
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

  Future<void> _documentActions(ScanDocument doc) async {
    final l10n = context.l10n;
    final choice = await showActionSheet<String>(
      context,
      title: doc.name,
      actions: [
        SheetAction('share', Icons.share_outlined, l10n.share),
        SheetAction('rename', Icons.edit_outlined, l10n.rename),
        SheetAction('move', Icons.drive_file_move_outlined, l10n.move),
        SheetAction('delete', Icons.delete_outline, l10n.delete, destructive: true),
      ],
    );
    if (!mounted) return;
    switch (choice) {
      case 'share':
        await showExportSheet(context, doc);
      case 'rename':
        await _rename(doc);
      case 'move':
        await _move(doc);
      case 'delete':
        await _delete(doc);
    }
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

  Future<void> _folderActions(ScanFolder folder) async {
    final l10n = context.l10n;
    final choice = await showActionSheet<String>(
      context,
      title: folder.name,
      actions: [
        SheetAction('rename', Icons.edit_outlined, l10n.rename),
        SheetAction('delete', Icons.delete_outline, l10n.delete, destructive: true),
      ],
    );
    if (!mounted) return;
    if (choice == 'rename') await _renameFolder(folder);
    if (choice == 'delete') await _deleteFolder(folder);
  }

  Future<void> _move(ScanDocument doc) async {
    const root = '__root__';
    const create = '__new__';
    final l10n = context.l10n;
    final choice = await showActionSheet<String>(
      context,
      title: l10n.moveTo,
      actions: [
        SheetAction(root, Icons.home_outlined, l10n.topLevel, selected: doc.folderId == null),
        for (final f in _store.folders)
          SheetAction(f.id, Icons.folder_outlined, f.name, selected: doc.folderId == f.id),
        SheetAction(create, Icons.create_new_folder_outlined, l10n.newFolderEllipsis),
      ],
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

  Widget _moreMenu() {
    final l10n = context.l10n;
    return PopupMenuButton<String>(
      tooltip: l10n.more,
      onSelected: (v) {
        final folder = _store.folderById(widget.folderId);
        switch (v) {
          case 'newFolder':
            _newFolder();
          case 'renameFolder':
            if (folder != null) _renameFolder(folder);
          case 'deleteFolder':
            if (folder != null) _deleteFolder(folder);
          case 'settings':
            Navigator.push(
              context,
              MaterialPageRoute<void>(builder: (_) => const SettingsScreen()),
            );
          case 'about':
            _showAbout();
        }
      },
      itemBuilder: (_) => [
        if (widget.folderId == null)
          PopupMenuItem(value: 'newFolder', child: Text(l10n.newFolder))
        else ...[
          PopupMenuItem(value: 'renameFolder', child: Text(l10n.renameFolder)),
          PopupMenuItem(value: 'deleteFolder', child: Text(l10n.deleteFolder)),
        ],
        PopupMenuItem(value: 'settings', child: Text(l10n.settings)),
        PopupMenuItem(value: 'about', child: Text(l10n.aboutApp)),
      ],
    );
  }

  Widget _sortMenu() {
    final l10n = context.l10n;
    final labels = {
      _Sort.newest: l10n.sortNewest,
      _Sort.oldest: l10n.sortOldest,
      _Sort.name: l10n.sortByName,
    };
    return PopupMenuButton<_Sort>(
      tooltip: l10n.sort,
      onSelected: (v) => setState(() => _sort = v),
      itemBuilder: (_) => [
        for (final e in labels.entries)
          CheckedPopupMenuItem(value: e.key, checked: _sort == e.key, child: Text(e.value)),
      ],
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              labels[_sort]!,
              style: Theme.of(context).textTheme.labelLarge
                  ?.copyWith(color: Theme.of(context).colorScheme.primary),
            ),
            const SizedBox(width: 4),
            Icon(Icons.swap_vert, size: 18, color: Theme.of(context).colorScheme.primary),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: _store,
      builder: (context, _) {
        final scheme = Theme.of(context).colorScheme;
        final headerIsLight =
            ThemeData.estimateBrightnessForColor(scheme.primaryContainer) == Brightness.light;
        return AnnotatedRegion<SystemUiOverlayStyle>(
          value: headerIsLight ? SystemUiOverlayStyle.dark : SystemUiOverlayStyle.light,
          child: Scaffold(body: _body(context), floatingActionButton: _fab(context)),
        );
      },
    );
  }

  Widget _body(BuildContext context) {
    final l10n = context.l10n;
    final folders = _visibleFolders();
    final docs = _visibleDocuments();
    final searching = _query.isNotEmpty;
    final folder = _store.folderById(widget.folderId);
    final levelDocs = _store.documentsIn(widget.folderId);
    final pageTotal = levelDocs.fold<int>(0, (n, d) => n + d.pages.length);
    final recent = searching || widget.folderId != null || docs.length < 3
        ? const <ScanDocument>[]
        : ([...docs]..sort((a, b) => b.updatedAt.compareTo(a.updatedAt))).take(6).toList();
    return CustomScrollView(
      controller: _scroll,
      slivers: [
        SliverToBoxAdapter(
          child: _Header(
            title: folder?.name ?? 'OpenScanner',
            subtitle: levelDocs.isEmpty
                ? l10n.tagline
                : '${l10n.documentCount(levelDocs.length)} · ${l10n.pageCount(pageTotal)}',
            isFolder: folder != null,
            menu: _moreMenu(),
            search: SearchBar(
              controller: _searchController,
              hintText: l10n.searchHint,
              backgroundColor: WidgetStatePropertyAll(Theme.of(context).colorScheme.surface),
              leading: const Icon(Icons.search),
              trailing: [
                if (searching)
                  IconButton(
                    tooltip: l10n.closeSearch,
                    icon: const Icon(Icons.close),
                    onPressed: () => setState(_searchController.clear),
                  ),
              ],
              onChanged: (_) => setState(() {}),
            ),
          ),
        ),
        if (!searching)
          SliverToBoxAdapter(
            child: _QuickActions(
              onScan: () => _create(ScanSource.camera),
              onIdCard: _createIdCard,
              onImport: () => _create(ScanSource.gallery),
            ),
          ),
        if (folders.isEmpty && docs.isEmpty)
          SliverFillRemaining(
            hasScrollBody: false,
            child: searching
                ? _Message(icon: Icons.search_off, text: l10n.noMatchingDocuments)
                : widget.folderId == null
                ? _Message(
                    icon: Icons.auto_awesome_outlined,
                    title: l10n.noDocumentsYet,
                    text: ScanService.cameraSupported ? l10n.emptyHintCamera : l10n.emptyHintImport,
                  )
                : _Message(icon: Icons.folder_open_outlined, text: l10n.folderEmpty),
          )
        else ...[
          if (recent.isNotEmpty) ...[
            SliverToBoxAdapter(child: _SectionHeader(l10n.recentSection)),
            SliverToBoxAdapter(
              child: SizedBox(
                height: 210,
                child: CarouselView.weighted(
                  flexWeights: const [3, 2, 1],
                  itemSnapping: true,
                  padding: const EdgeInsets.symmetric(horizontal: 4),
                  onTap: (i) => _open(recent[i]),
                  children: [for (final d in recent) _RecentCard(document: d)],
                ),
              ),
            ),
          ],
          if (folders.isNotEmpty) ...[
            SliverToBoxAdapter(child: _SectionHeader(l10n.foldersSection)),
            SliverToBoxAdapter(
              child: SizedBox(
                height: 68,
                child: ListView.separated(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  scrollDirection: Axis.horizontal,
                  itemCount: folders.length,
                  separatorBuilder: (_, _) => const SizedBox(width: 10),
                  itemBuilder: (_, i) {
                    final f = folders[i];
                    return _FolderChip(
                      key: ValueKey(f.id),
                      folder: f,
                      count: _store.documentsIn(f.id).length,
                      onOpen: () => _openFolder(f),
                      onMore: () => _folderActions(f),
                    );
                  },
                ),
              ),
            ),
          ],
          if (docs.isNotEmpty) ...[
            SliverToBoxAdapter(
              child: _SectionHeader(
                '${recent.isEmpty ? l10n.documentsSection : l10n.allDocumentsSection} · ${docs.length}',
                trailing: _sortMenu(),
              ),
            ),
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 120),
              sliver: SliverGrid(
                gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
                  maxCrossAxisExtent: 200,
                  mainAxisSpacing: 18,
                  crossAxisSpacing: 14,
                  childAspectRatio: 0.6,
                ),
                delegate: SliverChildBuilderDelegate(childCount: docs.length, (_, i) {
                  final d = docs[i];
                  return _FadeIn(
                    key: ValueKey(d.id),
                    index: i,
                    child: _DocumentCard(
                      document: d,
                      onOpen: () => _open(d),
                      onMore: () => _documentActions(d),
                    ),
                  );
                }),
              ),
            ),
          ],
        ],
      ],
    );
  }

  Widget? _fab(BuildContext context) {
    final l10n = context.l10n;
    final camera = ScanService.cameraSupported;
    // The quick actions at the top cover scanning; the FAB appears once they
    // have scrolled out of view.
    return AnimatedScale(
      scale: _showFab ? 1 : 0,
      duration: const Duration(milliseconds: 200),
      curve: Curves.easeOutBack,
      child: FloatingActionButton.extended(
        heroTag: 'scan',
        onPressed: _showFab ? () => _create(camera ? ScanSource.camera : ScanSource.gallery) : null,
        icon: Icon(camera ? Icons.document_scanner_outlined : Icons.photo_library_outlined),
        label: Text(camera ? l10n.scan : l10n.importAction),
      ),
    );
  }
}

/// Colored header with logo/back button, title, statistics, menu and the
/// search bar.
class _Header extends StatelessWidget {
  const _Header({
    required this.title,
    required this.subtitle,
    required this.isFolder,
    required this.menu,
    required this.search,
  });

  final String title;
  final String subtitle;
  final bool isFolder;
  final Widget menu;
  final Widget search;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final top = MediaQuery.paddingOf(context).top;
    return Container(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [scheme.primaryContainer, scheme.tertiaryContainer],
        ),
        borderRadius: const BorderRadius.vertical(bottom: Radius.circular(32)),
      ),
      padding: EdgeInsets.fromLTRB(isFolder ? 4 : 20, top + 12, 4, 20),
      child: IconTheme(
        data: IconThemeData(color: scheme.onPrimaryContainer),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                if (isFolder)
                  const BackButton()
                else
                  Container(
                    width: 48,
                    height: 48,
                    decoration: BoxDecoration(
                      color: scheme.primary,
                      borderRadius: BorderRadius.circular(16),
                    ),
                    child: Icon(Icons.document_scanner_rounded, color: scheme.onPrimary),
                  ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.headlineSmall?.copyWith(
                          fontWeight: FontWeight.w800,
                          color: scheme.onPrimaryContainer,
                        ),
                      ),
                      Text(
                        subtitle,
                        style: theme.textTheme.bodyMedium?.copyWith(
                          color: scheme.onPrimaryContainer.withValues(alpha: 0.75),
                        ),
                      ),
                    ],
                  ),
                ),
                menu,
              ],
            ),
            const SizedBox(height: 18),
            Padding(
              padding: EdgeInsets.only(left: isFolder ? 16 : 0, right: 16),
              child: search,
            ),
          ],
        ),
      ),
    );
  }
}

/// Large tiles for the main actions: scan, ID card, import.
class _QuickActions extends StatelessWidget {
  const _QuickActions({required this.onScan, required this.onIdCard, required this.onImport});

  final VoidCallback onScan;
  final VoidCallback onIdCard;
  final VoidCallback onImport;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final l10n = context.l10n;
    final camera = ScanService.cameraSupported;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 4),
      child: SizedBox(
        height: 104,
        child: Row(
          children: [
            if (camera) ...[
              Expanded(
                child: _ActionTile(
                  icon: Icons.document_scanner_outlined,
                  label: l10n.scan,
                  color: scheme.primary,
                  onColor: scheme.onPrimary,
                  onTap: onScan,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _ActionTile(
                  icon: Icons.badge_outlined,
                  label: l10n.idCardShort,
                  color: scheme.tertiaryContainer,
                  onColor: scheme.onTertiaryContainer,
                  onTap: onIdCard,
                ),
              ),
              const SizedBox(width: 10),
            ],
            Expanded(
              child: _ActionTile(
                icon: Icons.photo_library_outlined,
                label: l10n.importAction,
                color: scheme.secondaryContainer,
                onColor: scheme.onSecondaryContainer,
                onTap: onImport,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ActionTile extends StatelessWidget {
  const _ActionTile({
    required this.icon,
    required this.label,
    required this.color,
    required this.onColor,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final Color color;
  final Color onColor;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: color,
      borderRadius: BorderRadius.circular(24),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(icon, color: onColor, size: 28),
              const Spacer(),
              Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: Theme.of(context).textTheme.titleSmall
                    ?.copyWith(color: onColor, fontWeight: FontWeight.w700),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Large preview in the "recently edited" carousel.
class _RecentCard extends StatelessWidget {
  const _RecentCard({required this.document});

  final ScanDocument document;

  @override
  Widget build(BuildContext context) {
    final store = DocumentStore.instance;
    final first = document.pages.isEmpty ? null : store.pageFile(document, document.pages.first);
    final theme = Theme.of(context);
    return Stack(
      fit: StackFit.expand,
      children: [
        PageThumbnail(file: first, alignment: Alignment.topCenter),
        const DecoratedBox(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              stops: [0.45, 1],
              colors: [Colors.transparent, Color(0xCC000000)],
            ),
          ),
        ),
        Positioned(
          left: 14,
          right: 14,
          bottom: 12,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                document.name,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                softWrap: false,
                style: theme.textTheme.titleSmall?.copyWith(
                  color: Colors.white,
                  fontWeight: FontWeight.w700,
                ),
              ),
              Text(
                formatDate(context, document.updatedAt),
                maxLines: 1,
                softWrap: false,
                overflow: TextOverflow.fade,
                style: theme.textTheme.bodySmall?.copyWith(color: Colors.white70),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

/// Fades and slides [child] in, slightly delayed by its [index].
class _FadeIn extends StatelessWidget {
  const _FadeIn({super.key, required this.index, required this.child});

  final int index;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: Duration(milliseconds: 280 + 45 * index.clamp(0, 8)),
      curve: Curves.easeOutCubic,
      child: child,
      builder: (_, v, child) => Opacity(
        opacity: v,
        child: Transform.translate(offset: Offset(0, 18 * (1 - v)), child: child),
      ),
    );
  }
}

class _SectionHeader extends StatelessWidget {
  const _SectionHeader(this.title, {this.trailing});

  final String title;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: EdgeInsets.fromLTRB(20, 18, trailing == null ? 20 : 8, 10),
      child: Row(
        children: [
          Expanded(
            child: Text(
              title,
              style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700),
            ),
          ),
          ?trailing,
        ],
      ),
    );
  }
}

class _Message extends StatelessWidget {
  const _Message({required this.icon, required this.text, this.title});

  final IconData icon;
  final String? title;
  final String text;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return Center(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(32, 32, 32, 96),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 96,
              height: 96,
              decoration: BoxDecoration(color: scheme.surfaceContainerHigh, shape: BoxShape.circle),
              child: Icon(icon, size: 44, color: scheme.primary),
            ),
            const SizedBox(height: 20),
            if (title != null) ...[
              Text(title!, style: theme.textTheme.titleLarge),
              const SizedBox(height: 6),
            ],
            Text(
              text,
              textAlign: TextAlign.center,
              style: theme.textTheme.bodyMedium?.copyWith(color: scheme.onSurfaceVariant),
            ),
          ],
        ),
      ),
    );
  }
}

class _DocumentCard extends StatelessWidget {
  const _DocumentCard({required this.document, required this.onOpen, required this.onMore});

  final ScanDocument document;
  final VoidCallback onOpen;
  final VoidCallback onMore;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final store = DocumentStore.instance;
    final first = document.pages.isEmpty ? null : store.pageFile(document, document.pages.first);
    final count = document.pages.length;
    return InkWell(
      onTap: onOpen,
      onLongPress: onMore,
      borderRadius: BorderRadius.circular(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(
            child: DecoratedBox(
              position: DecorationPosition.foreground,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: scheme.outlineVariant),
              ),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(16),
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    Hero(
                      tag: documentHeroTag(document),
                      child: PageThumbnail(file: first, alignment: Alignment.topCenter),
                    ),
                    if (count > 1)
                      Positioned(
                        right: 8,
                        bottom: 8,
                        child: _Pill(icon: Icons.layers_outlined, text: '$count'),
                      ),
                  ],
                ),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.only(left: 4, top: 6),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        document.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w600),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        formatDate(context, document.updatedAt),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.bodySmall?.copyWith(color: scheme.onSurfaceVariant),
                      ),
                    ],
                  ),
                ),
                SizedBox(
                  width: 32,
                  height: 32,
                  child: IconButton(
                    padding: EdgeInsets.zero,
                    iconSize: 20,
                    tooltip: context.l10n.actions,
                    onPressed: onMore,
                    icon: const Icon(Icons.more_vert),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Small translucent label on top of a thumbnail.
class _Pill extends StatelessWidget {
  const _Pill({required this.icon, required this.text});

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        color: Colors.black.withValues(alpha: 0.6),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 13, color: Colors.white),
            const SizedBox(width: 3),
            Text(text, style: const TextStyle(color: Colors.white, fontSize: 12)),
          ],
        ),
      ),
    );
  }
}

class _FolderChip extends StatelessWidget {
  const _FolderChip({
    super.key,
    required this.folder,
    required this.count,
    required this.onOpen,
    required this.onMore,
  });

  final ScanFolder folder;
  final int count;
  final VoidCallback onOpen;
  final VoidCallback onMore;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    // Stable accent color per folder.
    final accents = [
      (scheme.secondaryContainer, scheme.onSecondaryContainer),
      (scheme.tertiaryContainer, scheme.onTertiaryContainer),
      (scheme.primaryContainer, scheme.onPrimaryContainer),
    ];
    final (accent, onAccent) = accents[folder.id.codeUnits.fold(0, (a, b) => a + b) % 3];
    return Card(
      color: scheme.surfaceContainer,
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: InkWell(
        onTap: onOpen,
        onLongPress: onMore,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minWidth: 150, maxWidth: 220),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(10, 10, 16, 10),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 40,
                  height: 40,
                  decoration: BoxDecoration(color: accent, borderRadius: BorderRadius.circular(12)),
                  child: Icon(Icons.folder_rounded, color: onAccent),
                ),
                const SizedBox(width: 12),
                Flexible(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        folder.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w600),
                      ),
                      Text(
                        context.l10n.documentCount(count),
                        style: theme.textTheme.bodySmall?.copyWith(color: scheme.onSurfaceVariant),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
