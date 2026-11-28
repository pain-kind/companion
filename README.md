# 私有语音陪伴 App（Flutter / iOS 优先）

只装在自己手机上的语音 AI 陪伴。性格可调、记忆可管、声音可换，后期可连实体 AI 机器人。

这套代码是**可运行的骨架**：核心链路（语音输入 → 大模型 → 语音播报 → 记忆更新 → 硬件指令）全部打通，
云端 TTS、真机 MQTT、语音唤醒留在明确标注的扩展点上。

---

## 现在能做到什么

| 能力 | 状态 | 说明 |
|---|---|---|
| 语音对话 | ✅ 可用 | 按麦克风说话 → OpenAI Whisper 转文字 → 回复并播报 |
| 文字对话 | ✅ 可用 | 输入框直接聊 |
| 性格五维调节 | ✅ 可用 | 5 条滑条 + 4 套预设模板，实时改写提示词 |
| 三级记忆 | ✅ 可用 | 短期上下文 / 近 7 天摘要 / 长期画像，自动写入 |
| 记忆管理界面 | ✅ 可用 | 查看、新增、编辑、删除、按分类筛选 |
| 场景模式 | ✅ 可用 | 闲聊 / 树洞 / 睡前 / 陪读，支持口令切换 |
| 主动问候 | ⚠️ 前台可用 | App 在前台时按时间窗触发；后台推送待接 |
| 情感语音 | ✅ 基础版 | 按 `<emotion:xxx>` 调整语速音调（系统音色） |
| 豆包/火山音色 | ⬜ 待接 | 扩展点已留：`TtsService` |
| 实体机器人 | ⚠️ 模拟通道 | 指令格式、下发链路、日志已通，传输层待接 MQTT/BLE |
| 语音唤醒词 | ⬜ 待接 | 扩展点已留 |

## 目录结构

```
E:\app
├─ lib
│  ├─ main.dart                 入口
│  ├─ core/base_prompt.dart     内置提示词（含占位符）
│  ├─ models/                   数据模型（人设、记忆、消息、设置、指令）
│  ├─ services/
│  │  ├─ prompt_builder.dart    提示词组装（记忆+人设+场景注入）
│  │  ├─ response_parser.dart   解析 emotion / memory_update / hardware_cmd
│  │  ├─ llm_service.dart       DeepSeek / OpenAI / Claude 三种适配
│  │  ├─ asr_service.dart       录音 + Whisper 转写
│  │  ├─ tts_service.dart       系统音色播报（可替换成云端音色）
│  │  ├─ memory_service.dart    三级记忆读写 + 每日摘要
│  │  ├─ database_service.dart  SQLite 建表
│  │  ├─ storage_service.dart   SharedPreferences + Keychain
│  │  └─ device_service.dart    硬件通道抽象（模拟 / MQTT 骨架）
│  ├─ state/                    Riverpod 状态（聊天、设置、记忆、设备）
│  └─ ui/                       4 个 Tab + 引导页
├─ test/response_parser_test.dart
├─ scripts/
│  ├─ install-toolchain.ps1      装 Git + Flutter SDK（Windows）
│  └─ bootstrap.ps1              生成 ios/ android/ 平台目录并补权限
├─ .github/workflows/ios-build.yml  Windows 上出 iOS 包用
└─ docs/
   ├─ 01-overview.md             缺漏检查、架构、数据流、里程碑
   ├─ 02-build-windows-to-iphone.md  Windows 出包并装到 iPhone
   ├─ 03-roadmap.md              豆包音色、唤醒词、机器人接入
   └─ 04-final-prompt.md         提示词终版（可直接复制）
```

## 快速开始（Windows）

```powershell
# 1. 装 Flutter SDK，把 flutter\bin 加进 PATH，然后：
cd E:\app
pwsh -File scripts\bootstrap.ps1

# 2. 检查 + 跑测试
flutter analyze
flutter test

# 3. 想装到 iPhone：见 docs\02-build-windows-to-iphone.md
```

## 配置

首次打开是引导页，需要填：

1. TA 的名字、TA 对你的称呼
2. 性格模板
3. API Key（DeepSeek / OpenAI / Claude 任选其一）

Key 存在 iOS 钥匙串，代码里没有任何硬编码密钥，可以放心传仓库。

**语音识别**用的是 OpenAI Whisper，所以想用语音对话必须有 OpenAI Key；
只用文字聊天的话，DeepSeek 或 Claude 的 Key 就够了。

## 隐私

- 对话、记忆、摘要全部存在手机本地 SQLite
- 只有「当前这一轮要发的上下文 + 记忆条目」会发给模型服务商
- 不做账号体系、不做云同步、不上传语音原文件（录音只用于本地转写请求）

## 已知限制

- **iOS 包必须在 macOS 上编译**，Windows 只能写代码。方案见 `docs\02`。
- 后台主动问候还没做（需要 `flutter_local_notifications` + 后台任务权限）。
- 硬件通道目前是模拟实现，实体设备要补 MQTT 客户端和配对流程。
- 系统中文音色和豆包音色差距明显，想要那个味道必须接云端 TTS。
