import 'package:flutter/material.dart';

import 'screens/home_screen.dart';
import 'services/document_store.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await DocumentStore.instance.init();
  runApp(const OpenScannerApp());
}

class OpenScannerApp extends StatelessWidget {
  const OpenScannerApp({super.key});

  static const _seed = Color(0xFF1B8A5A);

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'OpenScanner',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(colorScheme: ColorScheme.fromSeed(seedColor: _seed)),
      darkTheme: ThemeData(
        colorScheme: ColorScheme.fromSeed(seedColor: _seed, brightness: Brightness.dark),
      ),
      home: const HomeScreen(),
    );
  }
}
