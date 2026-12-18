import 'dart:io';

import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../l10n/l10n.dart';

void showSnack(BuildContext context, String message) {
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(message)));
}

/// Runs [task] with a blocking progress dialog.
/// Errors are shown as a snackbar; `null` is returned in that case.
Future<T?> runBusy<T>(BuildContext context, String message, Future<T> Function() task) async {
  final navigator = Navigator.of(context, rootNavigator: true);
  final messenger = ScaffoldMessenger.of(context);
  final l10n = context.l10n;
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
    messenger.showSnackBar(SnackBar(content: Text(l10n.errorWithDetails(describeError(l10n, e)))));
    return null;
  } finally {
    navigator.pop();
  }
}

Future<String?> promptText(
  BuildContext context, {
  required String title,
  String initial = '',
  String? confirmLabel,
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
        TextButton(onPressed: () => Navigator.pop(ctx), child: Text(ctx.l10n.cancel)),
        FilledButton(
          onPressed: () => Navigator.pop(ctx, controller.text),
          child: Text(confirmLabel ?? ctx.l10n.ok),
        ),
      ],
    ),
  );
}

Future<bool> confirm(
  BuildContext context, {
  required String title,
  required String message,
  String? confirmLabel,
}) async {
  final result = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: Text(title),
      content: Text(message),
      actions: [
        TextButton(onPressed: () => Navigator.pop(ctx, false), child: Text(ctx.l10n.cancel)),
        FilledButton(
          style: FilledButton.styleFrom(
            backgroundColor: Theme.of(ctx).colorScheme.error,
            foregroundColor: Theme.of(ctx).colorScheme.onError,
          ),
          onPressed: () => Navigator.pop(ctx, true),
          child: Text(confirmLabel ?? ctx.l10n.delete),
        ),
      ],
    ),
  );
  return result ?? false;
}

/// Date and time in the format of the current locale.
String formatDate(BuildContext context, DateTime t) {
  final locale = Localizations.localeOf(context).toLanguageTag();
  return DateFormat.yMd(locale).add_jm().format(t);
}

/// Thumbnail of a page. The image is decoded to fit the display area
/// (sharp, but memory-efficient); [cacheWidth] forces a fixed decode width,
/// e.g. for zoomable views.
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
        // With "cover" the image fills the height (documents are usually
        // portrait), with "contain" the width.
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
