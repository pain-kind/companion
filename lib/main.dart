import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/date_symbol_data_local.dart';

import 'services/storage_service.dart';
import 'ui/root_gate.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  // 提示词里要用中文日期格式（星期几），必须先加载本地化数据
  await initializeDateFormatting('zh_CN');
  await StorageService.instance.init();
  runApp(const ProviderScope(child: CompanionApp()));
}

class CompanionApp extends StatelessWidget {
  const CompanionApp({super.key});

  @override
  Widget build(BuildContext context) {
    final ColorScheme scheme = ColorScheme.fromSeed(
      seedColor: const Color(0xFFE4728C),
      brightness: Brightness.light,
    );

    return MaterialApp(
      title: '私人陪伴',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        colorScheme: scheme,
        useMaterial3: true,
        scaffoldBackgroundColor: const Color(0xFFFFF8F6),
        appBarTheme: const AppBarTheme(
          backgroundColor: Color(0xFFFFF8F6),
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
      ),
      home: const RootGate(),
    );
  }
}
