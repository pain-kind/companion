import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../models/app_settings.dart';
import '../state/settings_controller.dart';
import 'home_shell.dart';
import 'pages/onboarding_page.dart';

/// 根据是否完成过引导决定首屏
class RootGate extends ConsumerWidget {
  const RootGate({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final bool done = ref.watch(
      settingsProvider.select((AppSettings s) => s.onboardingDone),
    );
    return done ? const HomeShell() : const OnboardingPage();
  }
}
