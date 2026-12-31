# Babel Host 客户端

Babel Host 的官方客户端，支持 **Android、Windows、macOS**。

打开软件 → 用 Babel Host 账号登录 → 点「连接」。订阅地址、节点列表和分流规则都由服务器下发并自动更新，不需要复制订阅链接，也不需要手动导入配置。

客户端基于开源项目 [FlClash](https://github.com/chen08209/FlClash) v0.9.3（GPL-3.0）修改，代理内核是 [Concord](https://github.com/concord-net/concord/tree/fcd534e14290150415c52bff02509ad330499105)（v0.1.1+3）。FlClash 原有的功能（代理组切换与测速、连接与日志、规则与资源、TUN 模式、系统代理、主题设置等）全部保留。

---

## 目录

- [安装与使用](#安装与使用)
- [和 FlClash 的区别](#和-flclash-的区别)
- [防 WebRTC 泄露](#防-webrtc-泄露)
- [工作原理](#工作原理)
- [代码地图](#代码地图)
- [服务器接口](#服务器接口)
- [本地开发](#本地开发)
- [构建与发布](#构建与发布)
- [合并上游 FlClash](#合并上游-flclash)
- [常见问题](#常见问题)
- [许可证](#许可证)

---

## 安装与使用

### 下载

到 Babel Host 网站首页的「下载客户端」区域下载对应平台的安装包。

| 平台 | 选哪个文件 |
|---|---|
| Android | `android-arm64-v8a.apk`（只提供这一个，2017 年以后的手机都是 64 位） |
| Windows | `windows-amd64-setup.exe`（安装版，推荐）或 `windows-amd64.zip`（免安装） |
| macOS | Apple 芯片（M 系列）选 `macos-arm64.dmg`；Intel 芯片选 `macos-amd64.dmg` |

### 第一次打开

安装包目前没有做 Windows / macOS 代码签名，系统会拦一下，按下面操作一次即可：

- **macOS**：把 BabelHost 拖进「应用程序」后，右键点它 →「打开」→ 再点「打开」。如果仍提示「已损坏」，在终端执行：

  ```bash
  xattr -dr com.apple.quarantine /Applications/BabelHost.app
  ```

- **Windows**：SmartScreen 提示时，点「更多信息」→「仍要运行」。
- **Android**：允许浏览器「安装未知应用」；首次连接时同意建立 VPN。

### 使用

1. 第一次打开会弹出免责声明，点「同意」后按提示输入一句承诺。
2. 输入 Babel Host 的用户名和密码登录。账号由管理员开通，没有注册入口。
3. 登录后客户端会自动下载你的订阅，几秒后回到首页。
4. 点首页状态卡上的按钮连接。电脑端第一次连接要授权：macOS 输入开机密码，Windows 安装辅助服务。
5. 底部四个标签：
   - **首页**：连接开关、当前出口 IP 和质量评分、实时上传下载速度、模式（规则 / 全局 / 直连）
   - **代理**：选节点、测延迟
   - **请求**：每个请求走了哪条规则、哪个节点，可以搜索
   - **账号**：同步订阅、WebRTC 泄露检测、断线保护（Android）、检查更新、免责声明、关于、退出登录

在网站上修改了规则，客户端会在下次同步时自动生效：每次启动同步一次，运行中每 20 分钟同步一次，也可以在「账号」页手动同步。

---

## 和 FlClash 的区别

| 方面 | FlClash | Babel Host 客户端 |
|---|---|---|
| 启动 | 直接进首页 | 未登录时先显示登录页 |
| 订阅 | 手动添加链接、文件或二维码 | 登录后自动创建一个受管的「Babel Host」配置并保持同步 |
| 页面 | 仪表盘、代理、配置、请求、日志、DNS、资源、工具和全部设置 | 首页、代理、请求、账号四个标签 |
| 首页 | 可编辑的卡片墙 | 固定三张：状态卡（连接、出口 IP、质量评分）、网速、模式 |
| 设置 | 全部可调 | 全部移除；防泄露相关的设置在启动时强制锁定（见下一节） |
| 托盘菜单 | 模式、节点、TUN、系统代理等 | 只有显示窗口、连接、开机自启、退出 |
| 检查更新 | GitHub Releases | Babel Host 网站的 `/api/client/version` |
| 导入链接 | 处理 `clash://install-config` 等 | 不处理 |
| 退出登录 | — | 断开代理，删除受管配置，并在服务器上吊销这台设备 |
| 名称 / 图标 | FlClash | Babel Host，巴别塔图标（来自网站） |
| Android 包名 | `com.follow.clash` | `com.babelhost.client` |
| macOS | `FlClash.app` / `com.follow.clash` | `BabelHost.app` / `com.babelhost.client` |
| Windows | `FlClash.exe`，数据目录 `com.follow\clash` | `BabelHost.exe`，独立安装 ID，数据目录 `com.babelhost\client` |

主题主色保留了 FlClash 默认的系统蓝（`#007AFF`），和网站的 `#2F6FED` 很接近，配色选择器也依赖它在系统色列表里。

为了方便合并上游，内部名称没有改：Dart 包名 `fl_clash`、Kotlin 命名空间 `com.follow.clash`、内核进程 `FlClashCore`、Windows 服务 `FlClashHelperService`。

---

## 防 WebRTC 泄露

浏览器的 WebRTC 用 UDP 直接向 STUN 服务器询问本机公网 IP。系统代理只接管 HTTP，管不到这部分流量；规则把 STUN 判成直连、或者 IPv6 没进隧道，也都会把真实 IP 暴露出去。客户端在启动时由 `BabelGuard`（`lib/providers/actions/babel.dart`）强制下面这些设置，用户界面里没有入口能改回去：

| 层面 | 做法 |
|---|---|
| 电脑端 | 连接即 TUN 模式，开启 auto-route 和 strict-route，关闭系统代理。TUN 授权被拒时直接断开，不会退回成只有系统代理的状态 |
| Android | 强制走 VPN，禁止应用绕过 VPN（`allowBypass` 关）。分应用代理的设置入口已移除，只固定排除 B 站（`tv.danmaku.bili`、概念版、HD 版，见 `babelVpnBypassPackages`）：它在 VPN 里会用公共 DNS 拿到不在运营商免流名单里的节点，IPv6 也被丢弃，看视频卡顿且不免流 |
| 查找进程 | 强制打开，订阅里按程序名分流的规则（AI App 走 AI 出口等）才会生效 |
| IPv6 | 内核不处理 IPv6；Android 的 VPN 照样接管 `::/0`，IPv6 流量进隧道后被丢弃，而不是从运营商网络直连出去 |
| DNS | fake-ip，劫持所有 53 端口查询 |
| VPN 网卡地址 | Android 用私有段 `172.19.0.1/30`（上游 FlClash 用的 `198.18.0.1` 不是私有地址，浏览器会把它原样列进 WebRTC 候选，检测站报成泄露；私有地址会被换成 `xxx.local`） |
| 其他 | 不允许局域网连接；TUN 网卡名 `BabelHost` |

服务器端（proxy-holder）的默认规则把泄露检测站点、STUN/TURN 域名和 UDP 3478 / 5349 / 19302 排在国内规则之前走代理，订阅里支持 UDP 的节点默认 `udp: true`。

做不到的部分：

- 客户端没在运行时流量本来就不走代理。Android 可以在「账号 → 断线保护」里打开系统的「始终开启的 VPN」和「屏蔽未使用 VPN 的连接」兜底；电脑端没有同等机制。
- 浏览器在 WebRTC 里暴露的局域网地址（mDNS 形式）不是公网 IP，不算泄露。

自检：连接后在「账号 → 检测 WebRTC 泄露」打开检测页，显示的 IP 应该和首页的出口 IP 一致。

---

## 工作原理

```
启动
 └─ BabelGate 读取本地保存的 token
     ├─ 没有 token → 登录页
     │    └─ POST /api/client/login → 保存 token 和用户名 → 进入首页 → 同步
     └─ 有 token → 首页 → 同步

同步（启动时、每 20 分钟、手动触发；同一时间只会跑一次）
 └─ GET /api/client/profile（Bearer token）
     ├─ 200 → 确保存在受管配置：
     │         没有就下载 sub_url 新建；sub_url 或更新间隔变了就更新；
     │         手动同步时重新下载；最后把它设为当前配置
     ├─ 401 → 断开代理、删除受管配置、清空 token → 回到登录页并提示原因
     └─ 网络错误 → 在「账号」页显示错误，下次再试
```

服务器返回 401 的情况：在网站上改了密码（所有设备都会下线）、在「我的设备」里下线了这台设备、账号被禁用。

本地只保存三项：token、用户名、受管配置的 id。用户在客户端里另外添加的配置不受影响。

---

## 代码地图

本项目新增和改动的主要文件：

| 文件 | 作用 |
|---|---|
| `lib/babel/config.dart` | 构建时注入的服务器地址 `BABEL_SERVER`；只接受 https（debug 构建允许 `http://127.0.0.1`） |
| `lib/babel/api.dart` | 调用服务器接口，把错误转换成中文提示 |
| `lib/babel/models.dart` | 账号状态、订阅信息、版本信息 |
| `lib/providers/actions/babel.dart` | `BabelAccount`：登录、同步、退出，以及受管配置的创建和更新 |
| `lib/babel/gate.dart` | 根据登录状态在登录页和首页之间切换 |
| `lib/babel/login_page.dart` | 登录页 |
| `lib/babel/account_view.dart` | 「账号」页 |
| `lib/babel/brand.dart` | 巴别塔 Logo（内嵌 SVG） |
| `lib/providers/actions/babel.dart` 里的 `BabelGuard` | 启动时锁定防泄露设置，TUN 授权失败时断开 |
| `lib/providers/state/navigation.dart` | 首页固定的三张卡片 |
| `lib/views/dashboard/dashboard.dart` | 电脑端首页布局，去掉编辑模式 |
| `lib/common/tray.dart` | 精简后的托盘菜单 |
| `android/service/.../VpnService.kt` | IPv6 关闭时仍把 `::/0` 接进 VPN |
| `android/app/.../AppPlugin.kt`、`lib/plugins/app.dart` | `openVpnSettings`：打开系统 VPN 设置页 |
| `lib/application.dart` | 挂载 `BabelGate`，在启动和 20 分钟定时任务里触发同步 |
| `lib/views/navigation.dart` | 只保留首页、代理、请求、账号四个标签 |
| `lib/common/request.dart`、`lib/providers/actions/common.dart` | 检查更新改成访问网站 |
| `setup.dart` | 把环境变量 `BABEL_SERVER` 写进 `env.json` |
| `tool/babel_icons.py` | 用网站的巴别塔 SVG 生成所有图标 |
| `tool/babel_manifest.py` | 发布时生成 `manifest.json` 和 `SHA256SUMS` |
| `.github/workflows/release.yaml` | 构建与发布 |

FlClash 本身的架构说明在 `AGENTS.md` 和 `.agents/` 目录（英文），改核心、Android 服务、桌面生命周期之前先读一下。

---

## 服务器接口

客户端只依赖 Babel Host 网站的以下接口，实现在 proxy-holder 仓库：

| 接口 | 鉴权 | 说明 |
|---|---|---|
| `POST /api/client/login` | 无 | 请求 `{username, password, device, platform}`，返回 `{token, username, is_admin}`；和网页登录共用失败限速 |
| `GET /api/client/profile` | Bearer | 返回 `{username, sub_url, update_interval_hours, node_count, notice}` |
| `POST /api/client/logout` | Bearer | 吊销当前设备 |
| `GET /api/client/version` | 无 | 读取服务器下载目录里的 `manifest.json`；还没发布过版本时 `version` 为 `null` |

改动这些接口的字段时，两个仓库要一起改。

服务器地址不写在仓库里，而是在构建时注入：`setup.dart` 读取环境变量 `BABEL_SERVER` 写进 `env.json`，再通过 `--dart-define-from-file` 传给 Flutter。直接用 `flutter run` 时用 `--dart-define=BABEL_SERVER=…` 传入。

---

## 本地开发

### 工具链

Concord 默认读取系统根证书。官方子模块的 `concord/assets/ca-certificates.crt` 是空占位文件。正式构建会在编译前下载与校验固定版本的补充根证书包，将同一份证书嵌入内核和 Flutter 资源。需要复现正式包时请使用 `.github/workflows/release.yaml` 的 `Fetch CA certificates` 步骤，勿提交本地填充的子模块文件。

- Flutter 3.47.6（和 CI 一致）
- Go 1.27.3（用于 Concord 的 tsnet 动态库）
- Rust 1.100.0、CMake、Ninja、libclang。Windows 桌面另需 MSVC、MinGW 和 NASM。Windows 编译 Android 时可用 `LIBCLANG_PATH` 指向含 `libclang.dll` 的目录，Gradle 自动为 NDK 的 clang 生成目标包装器，也可通过 `CC_aarch64_linux_android` 指定带目标参数的包装器 exe。
- Android 安装 JDK 17、NDK r28c 和对应的 Rust 编译目标，例如 `rustup target add --toolchain 1.100.0 aarch64-linux-android`
- macOS 版需要完整的 Xcode；只装 Command Line Tools 可以分析和跑测试，但不能构建 macOS 应用
- 重新生成图标需要 `rsvg-convert`、`cwebp`、`magick`（`brew install librsvg webp imagemagick`）

> **仓库路径里不要有中文或空格。** Dart 的分析服务器遇到 `文档` 这类路径会直接崩溃，原生构建工具也容易出错。本机的工作副本在 `~/dev/babel-host-app`。

### 常用命令

```bash
git submodule update --init --recursive
flutter pub get
```

```bash
dart run build_runner build --delete-conflicting-outputs
```

```bash
flutter analyze --no-fatal-infos
```

```bash
dart run tool/test.dart
```

`build_runner` 在改了 provider、model 或数据库表之后运行。`flutter test` 和 `dart run` 会触发构建钩子编译 Concord 内核，第一次比较慢。

### 在电脑上预览安卓界面（模拟器 + 热重载）

在 Mac 上开一个安卓模拟器窗口，用鼠标操作 App；改了 Dart 代码按一下 `r` 就能看到效果，不用重新安装。

一次性准备（本机已经做好）：

- `brew install openjdk@17` 和 `brew install --cask android-commandlinetools`
- 用 `sdkmanager` 接受许可并安装 `platform-tools`、`emulator`、`platforms;android-37.0`、`build-tools;37.0.0`、`ndk;28.2.13676358`、`system-images;android-36;google_apis;arm64-v8a`，SDK 放在 `~/Library/Android/sdk`
- 用 `avdmanager` 建一个名为 `babel_phone` 的模拟器（Pixel 7，2 GB 内存）
- 在仓库根目录建 `env.dev.json`（已被 git 忽略），写上要连的服务器：

  ```json
  {"APP_ENV": "dev", "BABEL_SERVER": "https://你的网站域名"}
  ```

之后每次开发只要：

```bash
tool/dev_android.sh
```

脚本会在模拟器没开时先启动它，然后用 debug 模式把 App 装进去并运行。终端里：

| 按键 | 作用 |
|---|---|
| `r` | 热重载：保留当前页面和登录状态，改动约 1 秒生效 |
| `R` | 热重启：重新运行 App，适合改了启动流程或状态初始化 |
| `q` | 退出 |

说明：

- debug 版的包名是 `com.babelhost.client.dev`，和正式版并存，互不影响。
- 改 Dart 代码（界面、文案、逻辑）都能热重载；改了 Concord 内核、Kotlin 或 Gradle 配置需要 `q` 退出后重新跑脚本。
- 第一次构建要下载 Gradle 并编译 Concord 内核，十几分钟；之后启动一般一两分钟。
- 模拟器里也能点「连接」，会弹出 VPN 授权，和真机一样。
- 想用真机：手机开「开发者选项 → 无线调试」，`adb pair` 配对后，`flutter run -d <设备>` 同样支持热重载。

### 连演示实例调试

先按 proxy-holder 的 `CLAUDE.md` 起一个演示实例（127.0.0.1:8101），然后：

```bash
flutter run -d macos --dart-define=BABEL_SERVER=http://127.0.0.1:8101 --dart-define=SAFE_MODE=true
```

`SAFE_MODE=true` 不会接管系统代理、TUN 和 DNS，也不会和已经装好的客户端抢端口。

### 改图标

```bash
python3 tool/babel_icons.py .
```

```bash
dart run tool/generate_status_icons.dart
```

前一条从网站的巴别塔图形生成 Android 启动图标、通知图标、macOS 图标、托盘源文件和 TV 横幅；后一条生成托盘 PNG 和 Windows `.ico`。

---

## 构建与发布

全部构建在 GitHub Actions 里完成（`.github/workflows/release.yaml`）。

### 试构建（不发布）

推送到 `build/` 开头的分支即可：

| 分支 | 构建内容 |
|---|---|
| `build/android` | 只构建 Android |
| `build/windows` | 只构建 Windows |
| `build/macos` | 只构建 macOS（arm64 + Intel） |
| 其他 `build/*` | 全部平台 |

```bash
git push -f origin HEAD:refs/heads/build/android
```

安装包在 Actions 运行页面底部的 Artifacts 里，保留 14 天。

> 私有仓库的 Actions 分钟数有限：macOS 按 10 倍、Windows 按 2 倍计算。只需要验证一个平台时，用对应的 `build/<平台>` 分支。

### 正式发布

1. 修改 `pubspec.yaml` 的 `version`（例如 `1.0.1+2`，`+` 后面的构建号每次加一，Android 靠它判断能否覆盖安装）。
2. 在 `release-notes.md` 写更新说明，会显示在客户端的更新提示和 GitHub Release 里。
3. 走 PR 合并到 `main`，然后打 tag：

   ```bash
   git tag v1.0.1
   ```

   ```bash
   git push origin v1.0.1
   ```

工作流会依次完成：

1. 用 `SENSITIVE_STRINGS` 扫描仓库，发现私有域名或 IP 就停止。
2. 构建 Android APK（只构建 arm64-v8a）、Windows 安装包和 zip、macOS dmg（arm64 + Intel）。
3. 生成 `manifest.json` 和 `SHA256SUMS`，先上传安装包、最后上传 `manifest.json` 到服务器的 `/opt/subhub/downloads/`。网站下载区和客户端的「检查更新」都读这个文件。
4. 在本仓库创建同名 GitHub Release 存档。

合并到 `main` 之后，也可以在 Actions 页手动运行 `release`，勾选 `publish` 才会上传到网站。

### Secrets

| Secret | 用途 |
|---|---|
| `BABEL_SERVER` | 网站地址（https），编译进客户端 |
| `KEYSTORE` | Android 签名证书（base64） |
| `KEY_ALIAS` / `STORE_PASSWORD` / `KEY_PASSWORD` | Android 签名证书的别名和密码 |
| `DEPLOY_HOST` | 服务器地址 |
| `DEPLOY_SSH_KEY` | 上传专用 SSH 私钥 |
| `DEPLOY_KNOWN_HOSTS` | 服务器 SSH 指纹 |
| `SENSITIVE_STRINGS` | 不允许出现在仓库里的字符串，每行一个 |

上传用的钥匙在服务器的 `deploy` 用户下被限制为 `command="rrsync -wo /opt/subhub/downloads",restrict`：只能往下载目录写文件，不能执行命令，也不能读取文件。

### 签名证书

Android 签名证书只有一份。副本在 proxy-holder 仓库的 `local/babel-android-release.p12` 和 `.properties`（不进 git）。**请另外备份到安全的地方**。证书丢了，新版本就无法覆盖安装旧版本，所有用户都得卸载重装。

Windows 和 macOS 目前没有签名。以后有 Apple 开发者账号，可以在工作流里加签名和公证，用户就不用手动放行了。

---

## 合并上游 FlClash

Concord 适配来自 [chen08209/FlClash 的迁移提交](https://github.com/chen08209/FlClash/commit/5e1d1d5c2adb93c347182c3304ba8db4fdd4ac4f) 及后续修正（截至 [16ffb0a3](https://github.com/chen08209/FlClash/commit/16ffb0a3)），包括 Android JNI、桌面 IPC、构建钩子及协议测试。官方内核按 [Concord 的许可证](concord/LICENSE) 分发。更新内核时请使用固定的子模块提交，同时复查协议、JNI 和配置测试。

升级后的首次连接请打开客户端，让应用按原订阅重新生成配置。Android 快捷开关只重放 Concord 已接受的配置。这个版本不支持代理提供者的 `override.override-expr`，会将它的节点清空。客户端会在应用前报告冲突，避免空组变成直连。普通 `override` 仍可用。

仓库保留了 `upstream` 远程。FlClash 发了新版本时：

```bash
git fetch upstream --tags
```

```bash
git switch -c chore/upstream-v0.9.4 main
```

```bash
git merge v0.9.4
```

最容易冲突的地方：

- `lib/application.dart`、`lib/views/navigation.dart`：登录入口和「账号」标签
- `lib/common/request.dart`、`lib/providers/actions/common.dart`、`lib/common/app_update.dart`：检查更新
- `lib/common/constant.dart`：`appName`、`appSlug`
- 平台配置：`android/app/build.gradle.kts`、`macos/Runner/Configs/AppInfo.xcconfig`、`windows/` 下的打包文件
- 图标和 `assets/images/tray/`：冲突时保留我们的版本，或者合并后重新跑一遍图标脚本
- `.gitmodules`：保持 https 地址

合并后跑一遍 `build_runner`、`flutter analyze`、`dart run tool/test.dart`，再推一个 `build/trial` 试构建三个平台。

---

## 常见问题

**登录时提示「无法连接服务器」**
检查网络。客户端只通过 https 访问网站；如果当前网络访问不了网站，先断开其他代理工具再试。

**提示「登录已失效，请重新登录」**
在网站上改过密码、在「我的设备」里下线了这台设备，或者账号被禁用了。重新登录即可；账号被禁用请联系管理员。

**「此版本没有配置服务器地址」**
构建时没有注入 `BABEL_SERVER`。请从网站重新下载正式版本。

**Windows 上同时装了 FlClash**
两者共用名为 `FlClashHelperService` 的辅助服务，同时开 TUN 会互相影响。建议只保留一个。

**换手机或重装后要重新登录吗？**
要。token 只保存在本机，每台设备单独登录，在网站的「我的设备」里能看到并管理。

---

## 许可证

本项目以 GPL-3.0 发布，见 [LICENSE](LICENSE)，原作者为 FlClash 项目的贡献者。分发安装包时，须让拿到安装包的人能获取对应版本的源代码。
