import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:provider/provider.dart';

import 'dart:async';

import 'core/theme.dart';
import 'data/app_store.dart';
import 'data/cloud_sync.dart';
import 'pages/login_page.dart';
import 'widgets/app_shell.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await initializeDateFormatting('fr_FR');
  try {
    await CloudSync.instance.init().timeout(const Duration(seconds: 15));
  } catch (_) {
    // Le cloud est optionnel : l'application continue en mode local.
  }
  final store = await AppStore.load();
  runApp(
    MultiProvider(
      providers: [
        ChangeNotifierProvider<AppStore>.value(value: store),
        ChangeNotifierProvider<CloudSync>.value(value: CloudSync.instance),
      ],
      child: const VisionXApp(),
    ),
  );
}

class VisionXApp extends StatelessWidget {
  const VisionXApp({super.key});

  ThemeMode _themeMode(String mode) => switch (mode) {
        'light' => ThemeMode.light,
        'dark' => ThemeMode.dark,
        _ => ThemeMode.system,
      };

  @override
  Widget build(BuildContext context) {
    final store = context.watch<AppStore>();
    return MaterialApp(
      title: 'VisionX',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light(),
      darkTheme: AppTheme.dark(),
      themeMode: _themeMode(store.settings.themeMode),
      locale: const Locale('fr', 'FR'),
      supportedLocales: const [
        Locale('fr', 'FR'),
        Locale('en', 'US'),
      ],
      localizationsDelegates: const [
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      home: store.currentUser == null ? const LoginPage() : const AppShell(),
    );
  }
}
