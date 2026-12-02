import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/date_symbol_data_local.dart';

import 'models/app_settings.dart';
import 'services/storage_service.dart';
import 'state/settings_controller.dart';
import 'ui/root_gate.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  // 提示词里要用中文日期格式（星期几），必须先加载本地化数据
  await initializeDateFormatting('zh_CN');
  await StorageService.instance.init();
  runApp(const ProviderScope(child: CompanionApp()));
}

class CompanionApp extends ConsumerWidget {
  const CompanionApp({super.key});

  ThemeMode _mode(AppSettings settings) {
    switch (settings.themeMode) {
      case 'light':
        return ThemeMode.light;
      case 'dark':
        return ThemeMode.dark;
      default:
        return ThemeMode.system;
    }
  }

  ThemeData _theme(Color seed, Brightness brightness) {
    final ColorScheme scheme = ColorScheme.fromSeed(
      seedColor: seed,
      brightness: brightness,
    );
    final bool dark = brightness == Brightness.dark;
    return ThemeData(
      colorScheme: scheme,
      useMaterial3: true,
      scaffoldBackgroundColor:
          dark ? const Color(0xFF151314) : const Color(0xFFFFF8F6),
      appBarTheme: AppBarTheme(
        backgroundColor:
            dark ? const Color(0xFF151314) : const Color(0xFFFFF8F6),
        elevation: 0,
        centerTitle: false,
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AppSettings settings = ref.watch(settingsProvider);
    final Color seed = Color(settings.accentColor);

    return MaterialApp(
      title: '私人陪伴',
      debugShowCheckedModeBanner: false,
      theme: _theme(seed, Brightness.light),
      darkTheme: _theme(seed, Brightness.dark),
      themeMode: _mode(settings),
      home: const RootGate(),
    );
  }
}
