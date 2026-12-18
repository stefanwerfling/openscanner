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
  FactKind.payment => Icons.account_balance_wallet_outlined,
  FactKind.amount => Icons.payments_outlined,
  FactKind.date => Icons.event_outlined,
  FactKind.iban => Icons.account_balance_outlined,
  FactKind.tracking => Icons.local_shipping_outlined,
  FactKind.phone => Icons.call_outlined,
  FactKind.email => Icons.mail_outline,
  FactKind.url => Icons.link,
  FactKind.address => Icons.place_outlined,
  FactKind.wifi => Icons.wifi,
  FactKind.contact => Icons.contact_page_outlined,
  FactKind.code => Icons.qr_code_2,
};

String factLabel(AppLocalizations l10n, FactKind kind) => switch (kind) {
  FactKind.payment => l10n.factPayment,
  FactKind.amount => l10n.factAmount,
  FactKind.date => l10n.factDate,
  FactKind.iban => l10n.factIban,
  FactKind.tracking => l10n.factTracking,
  FactKind.phone => l10n.factPhone,
  FactKind.email => l10n.factEmail,
  FactKind.url => l10n.factUrl,
  FactKind.address => l10n.factAddress,
  FactKind.wifi => l10n.factWifi,
  FactKind.contact => l10n.factContact,
  FactKind.code => l10n.factCode,
};

String fieldLabel(AppLocalizations l10n, FactField field) => switch (field) {
  FactField.recipient => l10n.fieldRecipient,
  FactField.iban => l10n.factIban,
  FactField.bic => 'BIC',
  FactField.amount => l10n.factAmount,
  FactField.reference => l10n.fieldReference,
  FactField.network => l10n.fieldNetwork,
  FactField.password => l10n.fieldPassword,
  FactField.name => l10n.fieldName,
  FactField.organization => l10n.fieldOrganization,
  FactField.phone => l10n.factPhone,
  FactField.email => l10n.factEmail,
  FactField.address => l10n.factAddress,
  FactField.url => l10n.factUrl,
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

Future<void> _copy(BuildContext context, String value, {String? shown}) async {
  await Clipboard.setData(ClipboardData(text: value));
  if (context.mounted) showSnack(context, context.l10n.factCopied(shown ?? value));
}

Future<void> _showFact(BuildContext context, DocumentFact fact) async {
  final l10n = context.l10n;
  final uri = factUri(fact);
  final openLabel = _openLabel(l10n, fact.kind);
  // 'open', 'copy' or the index of a field to copy.
  final action = await showModalBottomSheet<Object>(
    context: context,
    showDragHandle: true,
    isScrollControlled: true,
    builder: (ctx) => SafeArea(
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            ListTile(
              leading: Icon(factIcon(fact.kind)),
              title: Text(
                fact.fromCode
                    ? '${factLabel(l10n, fact.kind)} · ${l10n.factFromCode}'
                    : factLabel(l10n, fact.kind),
              ),
              subtitle: SelectableText(fact.text, style: Theme.of(ctx).textTheme.titleMedium),
            ),
            const Divider(),
            for (final (i, (field, value)) in fact.fields.indexed)
              ListTile(
                title: Text(fieldLabel(l10n, field)),
                subtitle: Text(value),
                trailing: const Icon(Icons.copy, size: 20),
                onTap: () => Navigator.pop(ctx, i),
              ),
            if (uri != null && openLabel != null)
              ListTile(
                leading: const Icon(Icons.open_in_new),
                title: Text(openLabel),
                onTap: () => Navigator.pop(ctx, 'open'),
              ),
            if (fact.fields.isEmpty)
              ListTile(
                leading: const Icon(Icons.copy),
                title: Text(l10n.copy),
                onTap: () => Navigator.pop(ctx, 'copy'),
              ),
          ],
        ),
      ),
    ),
  );
  if (!context.mounted) return;
  if (action is int) {
    final (field, value) = fact.fields[action];
    // Banking apps want the IBAN without spaces and the amount without
    // currency sign.
    final copy = switch (field) {
      FactField.iban => value.replaceAll(' ', ''),
      FactField.amount => value.replaceAll(RegExp(r'[^\d,.]'), ''),
      _ => value,
    };
    await _copy(context, copy, shown: field == FactField.password ? fieldLabel(l10n, field) : value);
  } else if (action == 'copy') {
    await _copy(context, factCopyValue(fact), shown: fact.text);
  } else if (action == 'open' && uri != null) {
    var ok = false;
    try {
      ok = await launchUrl(uri, mode: LaunchMode.externalApplication);
    } catch (_) {}
    if (!ok && context.mounted) showSnack(context, l10n.factOpenFailed);
  }
}
