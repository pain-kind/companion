# 从 Windows 到 iPhone：完整可执行路径

## 先说最硬的一条限制

**iOS App 必须在 macOS + Xcode 上编译。** Windows 上没有 Xcode，也没有任何替代品，
所以 `flutter build ios` 在这台电脑上跑不了。

能走的路只有三条：

| 路线 | 成本 | 适合谁 |
|---|---|---|
| A. GitHub Actions 的 macOS 机器编译（推荐） | 免费（公开仓库） | 你现在的情况 |
| B. Codemagic 云构建 | 免费 500 分钟/月 | 不想开源仓库 |
| C. 租云 Mac / 借 Mac | 约 ¥10-30/小时 | 想连真机调试 |

下面按 A 走完整流程。

---

## 第 0 步：装 Flutter（Windows）

```powershell
# 方式一：winget
winget install Git.Git
# Flutter SDK 从官网下 zip：https://docs.flutter.dev/get-started/install/windows
# 解压到 C:\flutter，然后把 C:\flutter\bin 加进 PATH

# 验证
flutter --version
flutter doctor
```

`flutter doctor` 会报「Android toolchain 未安装」「Visual Studio 未安装」，**这些都可以忽略**——
你只做 iOS，Windows 上只需要 Dart 工具链跑 `analyze` 和 `test`。

---

## 第 1 步：生成 iOS 工程并检查代码

```powershell
cd E:\app
pwsh -File scripts\bootstrap.ps1
```

这一步会：
- 用 `flutter create` 生成标准 `ios/` 和 `android/` 目录
- 自动往 `Info.plist` 写入麦克风、语音识别、局域网权限说明
- 把 Podfile 的 iOS 最低版本设成 15.0
- 跑 `flutter pub get`

然后：

```powershell
flutter analyze
flutter test
```

`test/response_parser_test.dart` 通过了，说明标签解析逻辑没问题，可以继续。

---

## 第 2 步：推到 GitHub

```powershell
cd E:\app
git init
git add .
git commit -m "init companion app"
# 在 GitHub 上建一个空仓库，然后：
git remote add origin https://github.com/你的用户名/companion.git
git branch -M main
git push -u origin main
```

**仓库建议设为 Public。** 原因：GitHub 对私有仓库的 macOS runner 按 **10 倍** 扣分钟
（每月免费的 2000 分钟 → 实际只有约 200 分钟 macOS，大概只能跑十几次构建）。
公开仓库的 macOS runner 不扣分钟。

代码里没有任何密钥（Key 存在用户手机的钥匙串、输入在 App 内），公开仓库没有泄露风险。

---

## 第 3 步：等 CI 出包

推上去后，`.github/workflows/ios-build.yml` 会自动跑：

```
checkout → flutter pub get → analyze → test
        → flutter build ios --release --no-codesign
        → 打成 companion-unsigned.ipa → 上传 artifact
```

一次大约 8-15 分钟。到仓库的 **Actions → 最新一次运行 → Artifacts** 下载 `companion-unsigned-ipa.zip`，
解压得到 `companion-unsigned.ipa`。

### 两个容易踩的坑

1. **runner 镜像**：你的手机是 iOS 26.3.1，需要用 **Xcode 26 / iOS 26 SDK** 编译。
   workflow 里写的是 `runs-on: macos-26`。如果 GitHub 还没有这个标签，改成 `macos-15`，
   并在「选择 Xcode」那一步指定镜像里自带的 Xcode 26：
   ```yaml
   sudo xcode-select -s /Applications/Xcode_26.app
   ```
   可用镜像和 Xcode 版本查这里：https://github.com/actions/runner-images

2. **`flutter analyze` 报 error 会让流水线中断**。
   workflow 里用的是 `--no-fatal-infos`，info 和 warning 不会挡路，error 会。
   本地先跑一遍 `flutter analyze` 更省时间。

---

## 第 4 步：把 ipa 装到 iPhone

未签名的 ipa 不能直接装，需要用自己的 Apple ID 签一次名。

### 免费 Apple ID（先试试）

1. Windows 上装 **Sideloadly**（或 iPhone 上装 AltStore / SideStore）
2. 数据线连 iPhone，Sideloadly 里选 `companion-unsigned.ipa`
3. Apple ID 填自己的，点 Start，输入密码完成签名并安装
4. iPhone 上：**设置 → 通用 → VPN与设备管理 → 开发者应用 → 信任**
5. 首次启动会要麦克风权限，允许

**限制**：免费签名 7 天过期，过期后 App 打不开，要重新签一次；
同时最多 3 个自签 App；每 7 天最多注册 10 个 App ID。

陪伴类 App 每天都要用，7 天一签很烦。

### Apple 开发者账号（建议，$99/年）

- 签名有效期 1 年，不用每周重签
- 可以走 **TestFlight**：把包上传到 App Store Connect，手机上装 TestFlight 安装，
  每次构建 90 天有效，升级也方便
- 可以推送通知（后台主动问候必须要这个）

**注意**：即使有付费账号，也**不需要上架 App Store**。个人自用、TestFlight 内部测试都可以，
不违反任何规则。

### TestFlight 路线（有付费账号后）

在 CI 里加签名，需要准备：
- App Store Connect API Key（Issuer ID / Key ID / .p8 文件）
- 在 workflow 里用 `apple-actions/import-codesign-certs` + `upload-testflight-build` 这类 action
- 或者干脆用 **Codemagic**，它对 Flutter 的签名/上传有现成向导，免费额度 500 分钟/月

---

## 第 5 步：真机上必做的设置

装好后第一次打开：

1. **麦克风**：允许
2. **局域网**：允许（后面连机器人要用）
3. 填 API Key：
   - 只用文字聊天 → DeepSeek 或 Claude 的 Key 就够
   - 想语音说话 → 必须填 **OpenAI Key**（语音识别走 Whisper）

试一下：设置页点「试听」，能听到中文语音就说明 TTS 正常。

---

## 常见报错

| 现象 | 原因 | 处理 |
|---|---|---|
| 装完闪退 | 签名过期 | 重新用 Sideloadly 签一次 |
| 提示"无法验证 App" | 没信任证书 | 设置 → 通用 → VPN与设备管理 → 信任 |
| 语音没反应 | 没给麦克风权限 / 没填 OpenAI Key | 检查权限和设置页 |
| 说话后报 401 | Key 填错或额度用完 | 去服务商后台确认 |
| CI 编译失败 `Pod install` | Podfile 平台版本太低 | 确认 bootstrap 脚本改成了 iOS 15 |
| CI 报 Xcode 版本不支持 | runner 镜像的 Xcode 太旧 | 换 `macos-26` 或指定 Xcode 26 |

---

## 如果以后想连真机调试

需要一台 Mac（借的、云的都行）：

```bash
flutter devices          # 看到 iPhone 后
flutter run --release
```

云 Mac（MacinCloud 之类）通过屏幕共享操作，插线直连不了，但可以用
`flutter run` + 无线调试（iOS 17 以上支持无线配对）。

---

## 一句话总结

**代码在 Windows 上写，包在 GitHub 的 macOS 机器上出，装到 iPhone 用 Sideloadly 签一次。**
前期免费能跑通，长期每天用就买个 $99 开发者账号，省掉每周重签和后台通知的限制。
