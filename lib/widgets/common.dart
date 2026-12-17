import 'dart:io';

import 'package:flutter/material.dart';

void showSnack(BuildContext context, String message) {
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(message)));
}

/// Führt [task] mit einem blockierenden Fortschrittsdialog aus.
/// Fehler werden als Snackbar angezeigt; dann wird `null` zurückgegeben.
Future<T?> runBusy<T>(BuildContext context, String message, Future<T> Function() task) async {
  final navigator = Navigator.of(context, rootNavigator: true);
  final messenger = ScaffoldMessenger.of(context);
  showDialog<void>(
    context: context,
    barrierDismissible: false,
    builder: (_) => PopScope(
      canPop: false,
      child: AlertDialog(
        content: Row(
          children: [
            const SizedBox(width: 28, height: 28, child: CircularProgressIndicator()),
            const SizedBox(width: 20),
            Expanded(child: Text(message)),
          ],
        ),
      ),
    ),
  );
  try {
    return await task();
  } catch (e) {
    messenger.showSnackBar(SnackBar(content: Text('Fehler: $e')));
    return null;
  } finally {
    navigator.pop();
  }
}

Future<String?> promptText(
  BuildContext context, {
  required String title,
  String initial = '',
  String confirmLabel = 'OK',
}) {
  final controller = TextEditingController(text: initial)
    ..selection = TextSelection(baseOffset: 0, extentOffset: initial.length);
  return showDialog<String>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: Text(title),
      content: TextField(
        controller: controller,
        autofocus: true,
        textCapitalization: TextCapitalization.sentences,
        onSubmitted: (v) => Navigator.pop(ctx, v),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Abbrechen')),
        FilledButton(
          onPressed: () => Navigator.pop(ctx, controller.text),
          child: Text(confirmLabel),
        ),
      ],
    ),
  );
}

Future<bool> confirm(
  BuildContext context, {
  required String title,
  required String message,
  String confirmLabel = 'Löschen',
}) async {
  final result = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: Text(title),
      content: Text(message),
      actions: [
        TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Abbrechen')),
        FilledButton(
          style: FilledButton.styleFrom(
            backgroundColor: Theme.of(ctx).colorScheme.error,
            foregroundColor: Theme.of(ctx).colorScheme.onError,
          ),
          onPressed: () => Navigator.pop(ctx, true),
          child: Text(confirmLabel),
        ),
      ],
    ),
  );
  return result ?? false;
}

String formatDate(DateTime t) {
  String two(int v) => v.toString().padLeft(2, '0');
  return '${two(t.day)}.${two(t.month)}.${t.year} ${two(t.hour)}:${two(t.minute)}';
}

/// Vorschaubild einer Seite. Das Bild wird passend zur Anzeigefläche
/// dekodiert (scharf, aber speichersparend); [cacheWidth] erzwingt eine
/// feste Dekodierbreite, z. B. für zoombare Ansichten.
class PageThumbnail extends StatelessWidget {
  const PageThumbnail({super.key, required this.file, this.cacheWidth, this.fit = BoxFit.cover});

  final File? file;
  final int? cacheWidth;
  final BoxFit fit;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final placeholder = ColoredBox(
      color: scheme.surfaceContainerHighest,
      child: Center(child: Icon(Icons.description_outlined, color: scheme.outline, size: 40)),
    );
    if (file == null) return placeholder;
    return LayoutBuilder(
      builder: (context, constraints) {
        final dpr = MediaQuery.devicePixelRatioOf(context);
        int? px(double v) => v.isFinite && v > 0 ? (v * dpr).round() : null;
        // Bei "cover" füllt das Bild die Höhe (Dokumente sind meist hoch),
        // bei "contain" die Breite.
        final byHeight = cacheWidth == null && fit == BoxFit.cover;
        return Image.file(
          file!,
          key: ValueKey(file!.path),
          fit: fit,
          width: constraints.hasBoundedWidth ? constraints.maxWidth : null,
          height: constraints.hasBoundedHeight ? constraints.maxHeight : null,
          cacheWidth: byHeight ? null : (cacheWidth ?? px(constraints.maxWidth)),
          cacheHeight: byHeight ? px(constraints.maxHeight) : null,
          gaplessPlayback: true,
          errorBuilder: (_, _, _) => placeholder,
        );
      },
    );
  }
}
