import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../services/asr_service.dart';
import '../services/database_service.dart';
import '../services/memory_service.dart';
import '../services/storage_service.dart';
import '../services/tts_service.dart';

final Provider<DatabaseService> databaseServiceProvider =
    Provider<DatabaseService>((Ref ref) => DatabaseService.instance);

final Provider<StorageService> storageServiceProvider =
    Provider<StorageService>((Ref ref) => StorageService.instance);

final Provider<MemoryService> memoryServiceProvider =
    Provider<MemoryService>(
  (Ref ref) => MemoryService(ref.watch(databaseServiceProvider)),
);

final Provider<TtsService> ttsProvider = Provider<TtsService>((Ref ref) {
  final TtsService service = TtsService();
  ref.onDispose(service.dispose);
  return service;
});

final Provider<AsrService> asrProvider = Provider<AsrService>((Ref ref) {
  final AsrService service = AsrService();
  ref.onDispose(service.dispose);
  return service;
});
