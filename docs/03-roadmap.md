# 后续扩展路线

按「先能聊 → 再像人 → 再接设备」的顺序排，每一步都能单独验收。

---

## 1. 换成豆包那种声音（优先级最高）

**为什么现在不是**：云端 TTS 要单独开通服务、拿 appid/token，还要处理音频流播放。
先用系统音色把链路跑通，换声音只是替换一个类。

**怎么接**：

1. 开通火山引擎「语音合成」服务，拿到 `appid` / `access token` / `cluster`
2. 新建 `lib/services/cloud_tts_service.dart`，实现和 `TtsService` 同样的两个方法：
   ```dart
   Future<void> speak(String text, {String emotion, double rate, double pitch});
   Future<void> stop();
   ```
3. 请求返回的是 mp3 音频，用 `just_audio` 播放：
   ```dart
   final player = AudioPlayer();
   await player.setUrl(returnedAudioUrl);  // 或 setFilePath(本地缓存)
   await player.play();
   ```
4. 把 `ChatController._tts` 的类型换成抽象接口，按设置页里的开关切换实现

**音色映射**：火山引擎的音色 id 通常分「通用女声/温柔女声/可爱童声」等，
可以在设置页加一个音色选择列表，把 `emotion` 标签映射到不同 `voice_type`。

**成本参考**：按字符计费，日常陪伴一天几千字，个人用一个月大概几块到十几块。

---

## 2. 后台主动问候

现在 `_maybeGreet()` 只在 App 前台运行，锁屏就停了。

**要做**：

1. 加依赖 `flutter_local_notifications` + `timezone`
2. 在 `main()` 里初始化，申请通知权限
3. 用 `zonedSchedule` 在每天的 7:30 / 22:30 定两个通知
4. 通知内容不能是固定的——Android/iOS 都不允许在后台无网络请求地生成内容，
   所以实际做法是：
   - **方案 A（简单）**：从预生成的问候语池里随机取（用今天的记忆做一次预生成）
   - **方案 B（真·智能）**：服务端的推送服务定时触发 + 生成内容后推送
5. 免费 Apple ID 签名**没有推送权限**，这一条需要 $99 开发者账号

---

## 3. 语音唤醒词

「小智」那种喊一声就醒。

**本地离线方案**：`picovoice_flutter`（Porcupine）
- 自定义唤醒词需要到 Picovoice 控制台生成 `.ppn` 文件
- 免费额度够个人用

**替代方案**：`sherpa_onnx` 跑中文唤醒词模型，完全离线免费，但集成稍麻烦。

集成位置：`AsrService` 旁边加一个常驻监听，检测到唤醒词 → 触发 `startRecording()`。

**耗电提醒**：常驻唤醒会让后台功耗明显上升，建议做成「只在插电时/只在特定 App 状态开启」。

---

## 4. 接实体机器人

现在的 `device_service.dart` 是模拟通道，指令格式已经和提示词对齐。

**协议设计（建议）**：

```
连接：MQTT over WebSocket（手机和机器人在同一 WiFi 下）
话题：
  companion/{deviceId}/command   手机 → 设备
  companion/{deviceId}/state     设备 → 手机
  companion/{deviceId}/sensor    设备 → 手机（触摸、按键）

命令体：
{
  "id": "uuid",
  "type": "action|light|play|move|display|status",
  "value": "点头",
  "ttl": 5000
}
```

**实现步骤**：

1. `pubspec.yaml` 加 `mqtt_client`
2. 新建 `MqttHardwareLink implements HardwareLink`，填 `connect()` / `send()`
3. 设备端（ESP32）用 Arduino 的 PubSubClient 或 ESP-MQTT 订阅 command 话题
4. 配对流程：App 扫描局域网（mDNS/BLE）→ 拿到 deviceId → 存进设置 → 显示"已连接"
5. 断线重连：`connectionStream` 已经在接口里了，UI 会自动跟着变

**小智机器人的特殊情况**：小智（xiaozhi-esp32）用的是自己的 WebSocket 协议，
想完全复用要照着它的协议格式实现，或者把它刷成你自己的固件。
前期建议先用模拟通道把 App 侧的体验调好，硬件慢慢来。

---

## 5. 更聪明的记忆

现在是「模型主动输出 memory_update + 关键词分类 + 每日摘要」，够用但不够细。

升级方向：

1. **向量检索**：记忆条目变成 embedding，按当前话题检索最相关的 5 条注入，
   而不是全量塞进提示词（记忆多了 token 会爆）
   - 本地方案：`sqlite_vss` 或 `objectbox` 的向量索引
   - embedding 可以用 OpenAI 的 text-embedding-3-small，成本极低
2. **记忆衰减**：超过 3 个月没被提及的记忆降权，避免 AI 老翻旧账
3. **情绪轨迹**：记录每次对话的情绪标签，生成「这周你心情曲线」，
   这种回顾很能强化陪伴感
4. **年度报告**：陪伴天数、聊过最多的话题、最晚的一次聊天——年底给用户看

---

## 6. 其他值得做的

| 功能 | 说明 | 难度 |
|---|---|---|
| 说话时实时打断 | VAD 检测用户开口就停播报，现在只能按按钮 | 中 |
| 流式输出 | 现在等完整回复，改成流式能明显减少等待感 | 中 |
| 语气词 | 让模型输出"嗯…""诶？"这些填充词，更真人 | 低 |
| 语音克隆 | 录 30 秒样本克隆声音，需要服务商支持（如火山/ MiniMax） | 高 + 隐私风险要告知 |
| iCloud 备份 | 记忆导出成文件，换手机能带走 | 低 |
| 锁屏小组件 | 显示陪伴天数 / 今天聊了几句 | 低 |
| 方言 | 提示词里加方言规则 + TTS 选方言音色 | 低 |

---

## 7. 不建议现在做的

- **多用户/账号体系**：你是唯一用户，加了只是负担
- **自建服务器**：除非要做推送或语音克隆，否则纯客户端最省事也最安全
- **上架 App Store**：聊天类 AI 应用审核很严，个人自用没必要
- **接入太多模型**：现在三个够用了，配置越少越不容易出错

---

## 优先级建议

```
M2 语音播报 + 记忆（已完成骨架）
 ↓
M3 豆包音色 ← 感知提升最明显，先做这个
 ↓
M4 后台问候 ← 需要付费开发者账号
 ↓
M5 实体机器人 ← 硬件到位再说
 ↓
M6 向量记忆 / 年度报告 ← 锦上添花
```
