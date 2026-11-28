# 从 Windows 到 iPhone：已完成状态与最后一步

> 本文档描述的是**已经实际跑通**的流程，不是设想。
> 最后一次验证：2026-11-29 02:39（GitHub Actions run #6 成功，ipa 已下载到本地）。

---

## 一、当前状态

| 环节 | 状态 |
|---|---|
| Flutter SDK | ✅ 3.50.1 stable，`C:\flutter`，已加入用户 PATH |
| Dart | ✅ 3.14.0 |
| Git | ✅ 2.56.1，`C:\Program Files\Git` |
| 国内镜像 | ✅ `FLUTTER_STORAGE_BASE_URL` / `PUB_HOSTED_URL` 已写入用户环境变量 |
| iOS 工程 | ✅ `ios/`，bundle id `com.private.companion`，最低 iOS 15 |
| 权限声明 | ✅ 麦克风 / 语音识别 / 局域网已写入 `Info.plist` |
| `flutter analyze` | ✅ No issues found |
| `flutter test` | ✅ 4/4 |
| 云端构建 | ✅ GitHub Actions run #6 成功（macos-15 + Xcode 26.3） |
| **ipa 产物** | ✅ `dist/companion-unsigned-ipa/companion-unsigned.ipa`（7.64 MB，arm64，iOS SDK 26.2） |
| Apple 驱动 | ✅ Apple Mobile Device Support + Apple Application Support 已安装，服务运行中 |
| 签名安装 | ⬜ **需要你输入 Apple ID**（我无法代填密码和双重验证） |

### 镜像环境变量（已持久化）

```
FLUTTER_STORAGE_BASE_URL = https://mirrors.cloud.tencent.com/flutter
PUB_HOSTED_URL           = https://mirrors.cloud.tencent.com/dart-pub
```

`storage.googleapis.com` 在这条线路上只有约 20KB/s（1.74GB 要下 26 小时），
腾讯镜像实测 10MB/s，3 分钟下完。**不要删这两个变量。**

### 这台机器只有 Windows PowerShell 5.1

没有 `pwsh`，所有脚本这样跑：

```powershell
powershell -ExecutionPolicy Bypass -File scripts\verify.ps1
```

另外 PowerShell 5.1 会把**不带 BOM 的 UTF-8 `.ps1` 按 GBK 解析**，导致中文注释把脚本搞崩。
所以 `scripts\*.ps1` 一律只写 ASCII，注释用英文。改脚本时请保持。

---

## 二、补上 ipa 的最后一步：签名并安装

桌面上已经放好了两个文件：

```
C:\Users\HP\Desktop\companion-unsigned.ipa     ← 编译好的 App
C:\Users\HP\Desktop\SideloadlySetup64.exe      ← 签名工具安装包
```

### 步骤

1. **双击 `SideloadlySetup64.exe`**，一路下一步装好，然后从开始菜单打开 Sideloadly
   （我以静默方式装过两次，安装器在这台机器上会静默退出、不落地文件；
   你手动双击安装是正常的，会弹 UAC，点「是」）
2. **手机连数据线**，解锁屏幕，弹出「要信任此电脑吗」点**信任**并输入锁屏密码
3. Sideloadly 界面里：
   - 顶部 `Apple ID` 填你的 Apple ID（建议用小号/备用 Apple ID）
   - 中间 `IPA` 位置把桌面上的 `companion-unsigned.ipa` 拖进去
   - 点 **Start**
   - 会要求输入**App 专用密码**或 Apple ID 密码 + 双重验证码
4. iPhone 上：**设置 → 通用 → VPN与设备管理 → 开发者应用 → 你的 Apple ID → 信任**
5. 回到桌面，图标叫「陪伴」，点开

### 免费 Apple ID 的限制（重要）

- 签名 **7 天过期**，过期后 App 打不开，要重新用 Sideloadly 装一次
- 同时最多 3 个自签 App
- 每年 10 次设备注册上限
- **没有推送权限** → 后台主动问候用不了

想长期天天用，建议买 **$99/年 Apple Developer**：
签名 1 年有效、可以走 TestFlight（90 天一个构建，升级方便）、能推送。
**不需要上架 App Store**，自用/TestFlight 内部测试都不违规。

### 装好后第一次打开要做的两件事

1. **填 API Key**：设置 → 模型
   - 只文字聊天：DeepSeek 或 Claude 的 Key
   - 要语音说话：**必须填 OpenAI Key**（语音识别走 Whisper）
2. **试听**：设置 → 语音 → 试听，能听到中文就说明 TTS 正常

---

## 三、以后改了代码怎么重新出包

代码推上 GitHub 后自动构建，流程：

```
push → Actions 自动跑 → 8~15 分钟 → Artifacts 下载 ipa
```

推送命令：

```powershell
cd E:\app
git add -A
git commit -m "改了什么"
git push origin main
```

**注意本机到 github.com 的 git 通道经常被重置**（api.github.com 却稳定）。
如果 `git push` 连续失败，用 API 方式推送：

```powershell
powershell -ExecutionPolicy Bypass -File scripts\api-push.ps1 -BaseCommit <远端当前HEAD>
```

然后等构建、自动下载产物：

```powershell
powershell -ExecutionPolicy Bypass -File scripts\watch-build.ps1
```

`watch-build.ps1` 会在构建结束后把 ipa 下到 `dist\`；失败则自动把 `build.log` 里的真实报错打出来。

---

## 四、踩过的坑（都已修复，改代码时注意）

| 坑 | 现象 | 解决 |
|---|---|---|
| `record` 依赖冲突 | iOS 编译报 `RecordLinux.hasPermission has fewer named arguments`，但本地 analyze 全绿 | 升级到 `record: ^7.2.0`（record_linux 0.7.2 与 record_platform_interface 1.6 不兼容） |
| Flutter 的报错误导 | 真正的编译错误被掩盖成「需要 Development Team」 | workflow 里加 `set +e` + 打印 `grep error:` + 上传 build.log |
| `macos-26` runner 不存在 | run #1~#4 全失败 | 用 `macos-15`（镜像自带 Xcode 26.0~26.3），`xcode-select` 到 `Xcode_26.3.app` |
| Google 源龟速 | 1.74GB 要下 26 小时 | 腾讯镜像 + 环境变量 |
| 无签名构建 | `--no-codesign` 就够，Xcode 能出未签名 Runner.app | workflow 已用 |
| PowerShell 编码 | 中文注释的 .ps1 直接语法错误 | 脚本只写 ASCII |
| 移动 Sideloadly 目录 | 主窗口不再出现，只剩启动画面 | 不要挪动安装目录；用桌面安装包正常安装 |

---

## 五、如果 Sideloadly 一直装不上或连不上设备

按顺序试：

1. **重启电脑**（Apple 驱动刚装完，重启后 usbmuxd 服务完全生效）
2. 换一根**原装/带数据传输**的线（很多线和只有充电功能）
3. 手机上：设置 → 隐私与安全 → 开发者模式 → 打开（iOS 16+ 需要）
4. 装 **Bonjour**（Wi-Fi 侧载需要）：我在 winget 里看到 `Apple.Bonjour`，没装
5. 换 **AltStore**（altstore.io）——同样能用免费 Apple ID，但需要装 AltServer
6. 借一台 Mac 直接用 Xcode 装：`flutter run --release`（最简单，10 分钟搞定）

---

## 六、关于「为什么不能插线直接装」

iOS 应用必须由 macOS + Xcode 编译并签名，Windows 上没有 Xcode，也没有替代品。
数据线只是最后一公里的安装通道，不是编译工具。

所以链路是：

```
Windows 写代码 → GitHub 的 macOS 机器编译出 ipa → Windows 用数据线签名安装
   ✅ 已完成            ✅ 已完成（run #6）              ⬜ 只差你填 Apple ID
```
