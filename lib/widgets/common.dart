import 'dart:io';

import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../l10n/l10n.dart';
import '../models/document.dart';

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

/// Asks for a text. Optional [suggestions] appear as chips below the field
/// once available; tapping one fills the field.
Future<String?> promptText(
  BuildContext context, {
  required String title,
  String initial = '',
  String? confirmLabel,
  Future<List<String>>? suggestions,
}) {
  final controller = TextEditingController(text: initial)
    ..selection = TextSelection(baseOffset: 0, extentOffset: initial.length);
  final field = TextField(
    controller: controller,
    autofocus: true,
    textCapitalization: TextCapitalization.sentences,
    onSubmitted: (v) => Navigator.pop(context, v),
  );
  return showDialog<String>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: Text(title),
      content: suggestions == null
          ? field
          : Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                field,
                _Suggestions(future: suggestions, controller: controller),
              ],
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

/// Date and time in the format of the current locale: "Today, 11:30",
/// "Yesterday, 09:10", otherwise the date ("18 Dec 2026").
String formatDate(BuildContext context, DateTime t, {DateTime? now}) {
  final l10n = context.l10n;
  final locale = Localizations.localeOf(context).toLanguageTag();
  final today = DateUtils.dateOnly(now ?? DateTime.now());
  final day = DateUtils.dateOnly(t);
  final time = DateFormat.jm(locale).format(t);
  if (day == today) return l10n.todayAt(time);
  if (day == DateUtils.addDaysToDate(today, -1)) return l10n.yesterdayAt(time);
  return DateFormat.yMMMd(locale).format(t);
}

/// Thumbnail of a page. The image is decoded to fit the display area
/// (sharp, but memory-efficient); [cacheWidth] forces a fixed decode width,
/// e.g. for zoomable views.
class PageThumbnail extends StatelessWidget {
  const PageThumbnail({
    super.key,
    required this.file,
    this.cacheWidth,
    this.fit = BoxFit.cover,
    this.alignment = Alignment.center,
  });

  final File? file;
  final int? cacheWidth;
  final BoxFit fit;
  final Alignment alignment;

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
          alignment: alignment,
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

/// An entry of [showActionSheet].
class SheetAction<T> {
  const SheetAction(
    this.value,
    this.icon,
    this.label, {
    this.subtitle,
    this.destructive = false,
    this.selected = false,
  });

  final T value;
  final IconData icon;
  final String label;
  final String? subtitle;
  final bool destructive;
  final bool selected;
}

/// Bottom sheet with an optional [title] and a list of [actions]; returns
/// the value of the chosen action or `null`.
Future<T?> showActionSheet<T>(
  BuildContext context, {
  String? title,
  String? subtitle,
  required List<SheetAction<T>> actions,
}) {
  return showModalBottomSheet<T>(
    context: context,
    isScrollControlled: true,
    builder: (ctx) {
      final theme = Theme.of(ctx);
      final scheme = theme.colorScheme;
      return SafeArea(
        child: ConstrainedBox(
          constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(ctx).height * 0.8),
          child: ListView(
            shrinkWrap: true,
            padding: const EdgeInsets.only(bottom: 8),
            children: [
              if (title != null)
                Padding(
                  padding: const EdgeInsets.fromLTRB(24, 0, 24, 12),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w600),
                      ),
                      if (subtitle != null)
                        Text(
                          subtitle,
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: scheme.onSurfaceVariant,
                          ),
                        ),
                    ],
                  ),
                ),
              for (final a in actions)
                ListTile(
                  contentPadding: const EdgeInsets.symmetric(horizontal: 24),
                  leading: CircleAvatar(
                    backgroundColor: a.destructive
                        ? scheme.errorContainer
                        : a.selected
                        ? scheme.primary
                        : scheme.secondaryContainer,
                    foregroundColor: a.destructive
                        ? scheme.onErrorContainer
                        : a.selected
                        ? scheme.onPrimary
                        : scheme.onSecondaryContainer,
                    child: Icon(a.icon, size: 20),
                  ),
                  title: Text(
                    a.label,
                    style: a.destructive ? TextStyle(color: scheme.error) : null,
                  ),
                  subtitle: a.subtitle == null ? null : Text(a.subtitle!),
                  trailing: a.selected ? Icon(Icons.check, color: scheme.primary) : null,
                  onTap: () => Navigator.pop(ctx, a.value),
                ),
            ],
          ),
        ),
      );
    },
  );
}

/// Hero tag connecting a document's thumbnail in the list with its first
/// page in the document screen.
String documentHeroTag(ScanDocument doc) => 'doc-${doc.id}';

/// The app icon as a rounded square, as on the home screen.
class AppLogo extends StatelessWidget {
  const AppLogo({super.key, this.size = 48});

  final double size;

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(size / 3),
      child: Image.asset(
        'assets/icon/app_logo.png',
        width: size,
        height: size,
        filterQuality: FilterQuality.medium,
      ),
    );
  }
}

class _Suggestions extends StatelessWidget {
  const _Suggestions({required this.future, required this.controller});

  final Future<List<String>> future;
  final TextEditingController controller;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final muted = theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.onSurfaceVariant);
    return FutureBuilder<List<String>>(
      future: future,
      builder: (context, snap) {
        if (snap.connectionState != ConnectionState.done) {
          return Padding(
            padding: const EdgeInsets.only(top: 16),
            child: Row(
              children: [
                const SizedBox.square(
                  dimension: 14,
                  child: CircularProgressIndicator(strokeWidth: 2),
                ),
                const SizedBox(width: 10),
                Expanded(child: Text(context.l10n.lookingForSuggestions, style: muted)),
              ],
            ),
          );
        }
        final names = snap.data ?? const <String>[];
        if (names.isEmpty) return const SizedBox.shrink();
        return Padding(
          padding: const EdgeInsets.only(top: 16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(context.l10n.suggestions, style: muted),
              const SizedBox(height: 6),
              Wrap(
                spacing: 8,
                runSpacing: 4,
                children: [
                  for (final name in names)
                    ActionChip(
                      avatar: const Icon(Icons.auto_awesome, size: 16),
                      label: ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 220),
                        child: Text(name, maxLines: 2, overflow: TextOverflow.ellipsis),
                      ),
                      onPressed: () => controller
                        ..text = name
                        ..selection = TextSelection.collapsed(offset: name.length),
                    ),
                ],
              ),
            ],
          ),
        );
      },
    );
  }
}
