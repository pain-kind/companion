# 从 Windows 到 iPhone：已经做完的和还没做的

## 本机当前状态（2026-11-28 已实际验证）

| 项目 | 状态 |
|---|---|
| Flutter SDK | ✅ 3.50.1 stable，装在 `C:\flutter`，已加入用户 PATH |
| Dart | ✅ 3.14.0 |
| Git | ✅ 2.56.1，装在 `C:\Program Files\Git` |
| 国内镜像 | ✅ 已写入用户环境变量（见下） |
| iOS 工程 `ios/` | ✅ 已生成，bundle id `com.private.companion`，最低 iOS 15 |
| 权限声明 | ✅ 麦克风 / 语音识别 / 局域网 已写入 `Info.plist` |
| `flutter pub get` | ✅ 通过（98 个依赖） |
| `flutter analyze` | ✅ **No issues found!** |
| `flutter test` | ✅ 4/4 通过 |
| 装到 iPhone 上 | ❌ **本机做不到**，见下面第 0 节 |

### 镜像环境变量（已持久化到你的用户环境）

```
FLUTTER_STORAGE_BASE_URL = https://mirrors.cloud.tencent.com/flutter
PUB_HOSTED_URL           = https://mirrors.cloud.tencent.com/dart-pub
```

为什么要设：`storage.googleapis.com` 在这条线路上只有 **20KB/s**，1.74GB 要下 26 小时；
腾讯镜像实测 **10MB/s**，3 分钟下完。

### 注意：这台机器只有 Windows PowerShell 5.1

没有 `pwsh`（PowerShell 7）。所有脚本都要用：

```powershell
powershell -ExecutionPolicy Bypass -File scripts\xxx.ps1
```

另外 PowerShell 5.1 会把**不带 BOM 的 UTF-8 脚本按 GBK 解析**，
所以 `scripts\*.ps1` 里一律只写 ASCII 字符，注释也用英文。改脚本时请保持这个约定。

---

## 第 0 节：为什么数据线不能直接装

你说手机已经用数据线连上了 —— 这一点是对的，我也确认了：

```
Apple Mobile Device USB Composite Device   OK
Apple iPhone (WPD)                         OK
```

**但 USB 只是最后一公里的通道，不是生产工具。** iOS 应用必须由 macOS + Xcode 编译，
Windows 上没有 Xcode，也没有任何替代品。Flutter 在 Windows 主机上根本不把 iOS 设备
当作可运行目标，所以「插上线 → flutter run」这条路不存在。

所以真实链路是三段：

```
[Windows] 写代码、跑 analyze/test        ← 已完成
     ↓
[macOS]  编译出 .ipa                     ← 用 GitHub 免费 macOS 机器
     ↓
[Windows + 数据线] Sideloadly 用 Apple ID 签名并安装   ← 你的数据线在这里起作用
```

下面第 1-4 步，做完就装上了。

---

## 第 1 步：推到 GitHub（需要你的账号，5 分钟）

因为打包要在 macOS 机器上跑，代码必须放到 GitHub 让它拉。

1. 打开 https://github.com/new
2. 仓库名填 `companion`，**选 Public**，不要勾 README / .gitignore / license
3. 建好后复制仓库地址，然后在 Windows 上执行：

```powershell
cd E:\app
powershell -ExecutionPolicy Bypass -File scripts\push-to-github.ps1 -RepoUrl https://github.com/你的用户名/companion.git
```

会让你输入用户名和密码 —— 密码那栏要填 **Personal Access Token**
（GitHub 早就不支持账号密码了）：
头像 → Settings → Developer settings → Personal access tokens → Tokens (classic)
→ Generate new token → 勾 `repo` → 复制生成的字符串当密码用。

> **为什么建议 Public**：GitHub 私有仓库的 macOS 机器按 **10 倍**扣分钟，
> 免费 2000 分钟实际只剩 200 分钟 macOS（十几次构建）。
> 公开仓库的 macOS 机器不扣分钟。代码里没有任何密钥，公开没有泄露风险。

> **推送很慢怎么办**：github.com 在国内时快时慢。如果 `git push` 卡住，
> 可以换 CODING 持续集成或 Codemagic（都提供 macOS 构建机），我也可以帮你改配置。

---

## 第 2 步：等自动构建出包

推上去后 `.github/workflows/ios-build.yml` 会自动跑：

```
checkout → flutter pub get → flutter analyze → flutter test
        → flutter build ios --release --no-codesign
        → 打成 companion-unsigned.ipa → 上传 artifact
```

8-15 分钟。到 **仓库 → Actions → 最新一次运行 → 页面底部 Artifacts**
下载 `companion-unsigned-ipa.zip`，解压得到 `companion-unsigned.ipa`。

### 这里有一个必须注意的变量

你的手机是 **iOS 26.3.1**，需要 **Xcode 26 / iOS 26 SDK** 才能编译并安装。
workflow 里写的是 `runs-on: macos-26`。

如果这次运行报「无法解析的 runner 标签」或 Xcode 版本不对：

1. 查当前可用的镜像和它自带的 Xcode：https://github.com/actions/runner-images
2. 若没有 `macos-26`，改成 `macos-15`，并把「选择 Xcode」那步改成镜像里实际存在的版本：
   ```yaml
   sudo xcode-select -s /Applications/Xcode_26.app
   ```
   （先用 `ls /Applications | grep -i xcode` 看有哪些）

---

## 第 3 步：签名并装进手机（数据线在这一步起作用）

**免费 Apple ID 版本**（先跑通体验）：

1. Windows 上装 [Sideloadly](https://sideloadly.io/)（需要 iTunes 或 Apple 设备驱动，你已经有了）
2. 手机连电脑，解锁，弹出「信任此电脑」点信任
3. Sideloadly 里选中 `companion-unsigned.ipa`，Apple ID 填自己的，Start
4. iPhone 上：**设置 → 通用 → VPN与设备管理 → 开发者应用 → 信任**
5. 首次打开会要麦克风权限，允许

**限制**：7 天后过期要重签，同时最多 3 个自签 App。

**付费开发者账号（$99/年）**：签名 1 年有效，可走 TestFlight，且解锁推送通知
（后台主动问候需要它）。日常天天用的话这个钱值得花，不需要上架 App Store。

---

## 第 4 步：手机上要先设置两件事

1. **填 API Key**：设置 → 模型
   - 只用文字聊天：DeepSeek 或 Claude 的 Key
   - 想语音说话：**必须填 OpenAI Key**（语音识别走 Whisper）
2. **试听**：设置 → 语音 → 试听，能听到中文语音说明 TTS 正常

然后进入聊天页，按住麦克风说话试试。

---

## 常见问题

| 现象 | 原因 | 处理 |
|---|---|---|
| Actions 报 Xcode 版本不支持 | runner 的 Xcode 比 iOS 26 旧 | 换 `macos-26` 或指定 Xcode 26 |
| `pod install` 报部署目标太低 | iOS/Podfile 里的 platform 低于 15.0 | 在 `ios/Podfile` 第一行加 `platform :ios, '15.0'` |
| 装完闪退 | 签名过期（免费账号 7 天） | 用 Sideloadly 重签一次 |
| 提示"无法验证 App" | 证书没信任 | 设置 → 通用 → VPN与设备管理 → 信任 |
| 说话没反应 | 没给麦克风权限 / 没填 OpenAI Key | 检查设置页和系统权限 |
| 说话后 401 | Key 错或额度用完 | 去服务商后台确认 |
| `flutter` 命令找不到 | 当前终端是安装前打开的 | 重开终端，或用 `C:\flutter\bin\flutter` |

---

## 第 5 步（可选）：以后要真机调试

需要一台 Mac（借的或云 Mac 都行）：

```bash
flutter devices
flutter run --release
```

云 Mac（MacinCloud 等）通过屏幕共享操作，不能插线，但可以用 iOS 17+ 的无线调试配对。

---

## 如果不想用 GitHub

告诉我，我可以把 App 改成**通过浏览器加到主屏幕的 PWA**，
那样现在这台 Windows 就能构建、局域网起个服务、手机 Safari 打开就能用。
代价是要改存储层（sqflite 不支持 web）和录音格式，功能会比原生版少一点。
