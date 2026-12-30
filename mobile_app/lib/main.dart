import 'package:flutter_riverpod/flutter_riverpod.dart';
// Note: On Flutter <3.47, replace package:material_ui/material_ui.dart with package:flutter/material.dart.
import 'package:material_ui/material_ui.dart';

import 'core/router/app_router.dart';
import 'core/theme/manim_theme.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(
    const ProviderScope(
      child: ManimPocketApp(),
    ),
  );
}

class ManimPocketApp extends StatelessWidget {
  const ManimPocketApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp.router(
      title: 'ManimPocket',
      debugShowCheckedModeBanner: false,
      theme: ManimTheme.dark(),
      darkTheme: ManimTheme.dark(),
      themeMode: ThemeMode.dark,
      routerConfig: appRouter,
    );
  }
}
