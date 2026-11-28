# 私有语音陪伴 App（Flutter / iOS 优先）

只装在自己手机上的语音 AI 陪伴。性格可调、记忆可管、声音可换，后期可连实体 AI 机器人。

这套代码是**可运行的骨架**：核心链路（语音输入 → 大模型 → 语音播报 → 记忆更新 → 硬件指令）全部打通，
云端 TTS、真机 MQTT、语音唤醒留在明确标注的扩展点上。

## 本机验证结果（2026-11-28）

```
flutter 3.50.1 / dart 3.14.0 / git 2.56.1   ✅ 已安装
flutter pub get                             ✅ 98 个依赖
flutter analyze                             ✅ No issues found!
flutter test                                ✅ 4/4 通过
ios/ 工程                                   ✅ 已生成（bundle id com.private.companion，iOS 15+）
```

只剩「编译成 ipa」这一步必须在 macOS 上做，流程见
[docs/02-build-windows-to-iphone.md](docs/02-build-windows-to-iphone.md)。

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
│  ├─ install-toolchain.ps1      装 Git + Flutter SDK（国内镜像）
│  ├─ bootstrap.ps1              生成 ios/ android/ 平台目录并补权限
│  ├─ verify.ps1                 pub get + analyze + test 一把跑
│  └─ push-to-github.ps1         推到 GitHub 触发 macOS 构建
├─ .github/workflows/ios-build.yml  Windows 上出 iOS 包用
└─ docs/
   ├─ 01-overview.md             缺漏检查、架构、数据流、里程碑
   ├─ 02-build-windows-to-iphone.md  Windows 出包并装到 iPhone
   ├─ 03-roadmap.md              豆包音色、唤醒词、机器人接入
   └─ 04-final-prompt.md         提示词终版（可直接复制）
```

## 快速开始（Windows）

工具链已经装好了（Flutter 在 `C:\flutter`，Git 在 `C:\Program Files\Git`）。
这台机器只有 Windows PowerShell 5.1，**没有 pwsh**，脚本一律这样跑：

```powershell
cd E:\app

# 重新验证一遍（analyze + test）
powershell -ExecutionPolicy Bypass -File scripts\verify.ps1

# 推到 GitHub，让 macOS 机器编译出 ipa
powershell -ExecutionPolicy Bypass -File scripts\push-to-github.ps1 -RepoUrl https://github.com/你的用户名/companion.git
```

装到 iPhone 的完整流程见 [docs/02-build-windows-to-iphone.md](docs/02-build-windows-to-iphone.md)。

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
