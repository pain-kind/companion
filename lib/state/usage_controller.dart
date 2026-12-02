import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../services/storage_service.dart';
import '../services/usage_service.dart';
import 'providers.dart';

final Provider<UsageService> usageServiceProvider = Provider<UsageService>(
  (Ref ref) => UsageService(ref.watch(storageServiceProvider)),
);

/// 用量统计，页面里 ref.invalidate(usageProvider) 即可刷新
final FutureProvider<UsageStats> usageProvider =
    FutureProvider<UsageStats>((Ref ref) async {
  return ref.watch(usageServiceProvider).load();
});

/// 语音识别 Key 是否存在
final FutureProvider<String> asrKeyProvider =
    FutureProvider<String>((Ref ref) => StorageService.instance.readAsrKey());

/// 语音合成 Key 是否已配置（识别和播报共用一个 Key 也算已配置）
final FutureProvider<String> ttsKeyProvider =
    FutureProvider<String>((Ref ref) => StorageService.instance.readVoiceKey());
