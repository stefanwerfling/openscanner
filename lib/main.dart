import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';

import 'l10n/l10n.dart';
import 'screens/home_screen.dart';
import 'services/document_store.dart';
import 'theme.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await DocumentStore.instance.init();
  runApp(const OpenScannerApp());
}

class OpenScannerApp extends StatelessWidget {
  const OpenScannerApp({super.key, this.themeMode = ThemeMode.system, this.locale});

  /// Light/dark mode; follows the system by default.
  final ThemeMode themeMode;

  /// Fixed UI language; `null` follows the system language.
  final Locale? locale;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'OpenScanner',
      debugShowCheckedModeBanner: false,
      themeMode: themeMode,
      locale: locale,
      // The UI follows the system language (English or German); any other
      // language falls back to English, the first supported locale.
      localizationsDelegates: const [
        AppLocalizations.delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      supportedLocales: const [Locale('en'), Locale('de')],
      theme: buildTheme(Brightness.light),
      darkTheme: buildTheme(Brightness.dark),
      home: const HomeScreen(),
    );
  }
}
