import 'package:flutter/material.dart';
import 'package:media_kit/media_kit.dart';

import 'screens/home_shell.dart';
import 'services/app_controller.dart';
import 'theme/app_theme.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  MediaKit.ensureInitialized();

  final controller = AppController();
  await controller.init();

  runApp(BiliPureApp(controller: controller));
}

/// Root widget for BiliPure · 轻享B站.
class BiliPureApp extends StatelessWidget {
  const BiliPureApp({super.key, required this.controller});

  final AppController controller;

  @override
  Widget build(BuildContext context) {
    return AppScope(
      controller: controller,
      child: AnimatedBuilder(
        animation: controller,
        builder: (context, _) {
          return MaterialApp(
            title: 'BiliPure · 轻享B站',
            debugShowCheckedModeBanner: false,
            theme: AppTheme.light,
            darkTheme: AppTheme.dark,
            themeMode: controller.themeMode,
            home: const HomeShell(),
          );
        },
      ),
    );
  }
}
