import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher.dart';

import '../l10n/l10n.dart';
import '../services/fact_service.dart';
import '../widgets/common.dart';

/// Horizontal row of details found in the text (amounts, dates, IBANs …).
/// Tapping one offers to copy it or to open it (call, mail, map, browser).
class FactBar extends StatelessWidget {
  const FactBar({super.key, required this.facts});

  final List<DocumentFact> facts;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 4),
          child: Text(
            context.l10n.factsTitle,
            style: theme.textTheme.labelLarge?.copyWith(color: theme.colorScheme.onSurfaceVariant),
          ),
        ),
        SizedBox(
          height: 48,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 16),
            itemCount: facts.length,
            separatorBuilder: (_, _) => const SizedBox(width: 8),
            itemBuilder: (context, i) {
              final fact = facts[i];
              return ActionChip(
                avatar: Icon(factIcon(fact.kind), size: 18),
                label: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 240),
                  child: Text(fact.text, overflow: TextOverflow.ellipsis),
                ),
                onPressed: () => _showFact(context, fact),
              );
            },
          ),
        ),
      ],
    );
  }
}

IconData factIcon(FactKind kind) => switch (kind) {
  FactKind.amount => Icons.payments_outlined,
  FactKind.date => Icons.event_outlined,
  FactKind.iban => Icons.account_balance_outlined,
  FactKind.tracking => Icons.local_shipping_outlined,
  FactKind.phone => Icons.call_outlined,
  FactKind.email => Icons.mail_outline,
  FactKind.url => Icons.link,
  FactKind.address => Icons.place_outlined,
};

String factLabel(AppLocalizations l10n, FactKind kind) => switch (kind) {
  FactKind.amount => l10n.factAmount,
  FactKind.date => l10n.factDate,
  FactKind.iban => l10n.factIban,
  FactKind.tracking => l10n.factTracking,
  FactKind.phone => l10n.factPhone,
  FactKind.email => l10n.factEmail,
  FactKind.url => l10n.factUrl,
  FactKind.address => l10n.factAddress,
};

/// Value put on the clipboard: IBANs and tracking numbers without spaces.
String factCopyValue(DocumentFact fact) => switch (fact.kind) {
  FactKind.iban || FactKind.tracking => fact.text.replaceAll(' ', ''),
  _ => fact.text,
};

/// Link that opens the fact in another app, or `null` if it can only be
/// copied.
Uri? factUri(DocumentFact fact) {
  switch (fact.kind) {
    case FactKind.phone:
      final number = fact.text.replaceAll(RegExp(r'[^\d+]'), '');
      return number.isEmpty ? null : Uri(scheme: 'tel', path: number);
    case FactKind.email:
      return Uri(scheme: 'mailto', path: fact.text);
    case FactKind.url:
      final text = fact.text;
      return Uri.tryParse(RegExp(r'^[a-z]+://', caseSensitive: false).hasMatch(text) ? text : 'https://$text');
    case FactKind.address:
      return Uri.parse('geo:0,0?q=${Uri.encodeComponent(fact.text)}');
    default:
      return null;
  }
}

String? _openLabel(AppLocalizations l10n, FactKind kind) => switch (kind) {
  FactKind.phone => l10n.factCall,
  FactKind.email => l10n.factWriteMail,
  FactKind.url => l10n.factOpenLink,
  FactKind.address => l10n.factOpenMap,
  _ => null,
};

Future<void> _copy(BuildContext context, DocumentFact fact) async {
  await Clipboard.setData(ClipboardData(text: factCopyValue(fact)));
  if (context.mounted) showSnack(context, context.l10n.factCopied(fact.text));
}

Future<void> _showFact(BuildContext context, DocumentFact fact) async {
  final l10n = context.l10n;
  final uri = factUri(fact);
  final openLabel = _openLabel(l10n, fact.kind);
  final action = await showModalBottomSheet<String>(
    context: context,
    showDragHandle: true,
    builder: (ctx) => SafeArea(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          ListTile(
            leading: Icon(factIcon(fact.kind)),
            title: Text(factLabel(l10n, fact.kind)),
            subtitle: SelectableText(fact.text, style: Theme.of(ctx).textTheme.titleMedium),
          ),
          const Divider(),
          if (uri != null && openLabel != null)
            ListTile(
              leading: const Icon(Icons.open_in_new),
              title: Text(openLabel),
              onTap: () => Navigator.pop(ctx, 'open'),
            ),
          ListTile(
            leading: const Icon(Icons.copy),
            title: Text(l10n.copy),
            onTap: () => Navigator.pop(ctx, 'copy'),
          ),
        ],
      ),
    ),
  );
  if (!context.mounted) return;
  if (action == 'copy') await _copy(context, fact);
  if (action == 'open' && uri != null) {
    var ok = false;
    try {
      ok = await launchUrl(uri, mode: LaunchMode.externalApplication);
    } catch (_) {}
    if (!ok && context.mounted) showSnack(context, l10n.factOpenFailed);
  }
}
