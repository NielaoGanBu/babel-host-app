# Babel Host 客户端

Babel Host 网站的配套客户端（Android / Windows / macOS）。打开后登录 Babel Host 账号，客户端会自动拿到你的订阅并保持同步，之后只需要点「连接」。

基于 [FlClash](https://github.com/chen08209/FlClash) v0.9.3（GPL-3.0）修改，核心是 [Clash.Meta / mihomo](https://github.com/chen08209/Clash.Meta)。FlClash 的代理组、测速、连接、日志、规则资源、TUN / 系统代理等功能全部保留。

## 和 FlClash 的区别

- 启动先显示登录页；登录后由 `lib/providers/actions/babel.dart` 向网站要订阅地址，创建并选中一个受管的「Babel Host」配置，每次启动和每 20 分钟同步一次。
- 底部的「配置」页换成「账号」页（`lib/babel/account_view.dart`）：立即同步、检查更新、退出登录。退出会断开代理、删掉受管配置并在服务器上吊销这台设备。
- 检查更新改为请求网站的 `/api/client/version`，有新版时打开网站下载页。
- 不再处理 `clash://install-config` 之类的导入链接。
- 名称、图标、主色（`#2F6FED`）换成 Babel Host；Android 包名 `com.babelhost.client`，macOS bundle id `com.babelhost.client`，Windows 数据目录 `com.babelhost\client`。
- 内部进程名（`FlClashCore`、`FlClashHelperService`）保持不变，便于合并上游。已知限制：同一台 Windows 上同时装了 FlClash 时两者会共用 helper 服务。

## 服务器接口

客户端只依赖网站的这几个接口（实现在 proxy-holder 仓库）：

| 接口 | 用途 |
|---|---|
| `POST /api/client/login` | `{username, password, device, platform}` → `{token, username}` |
| `GET /api/client/profile` | Bearer token → `{username, sub_url, update_interval_hours, node_count, notice}` |
| `POST /api/client/logout` | 吊销当前设备 |
| `GET /api/client/version` | 下载目录里的 `manifest.json` |

服务器地址在构建时通过 `--dart-define=BABEL_SERVER=https://…` 注入（`setup.dart` 会从同名环境变量写进 `env.json`），仓库里不写真实域名。

## 开发

工具链：Flutter 3.47.6、Go 1.27、Rust stable；macOS 版需要完整 Xcode。仓库路径不要含中文或空格（Dart 分析器和原生构建工具会出错）。

```bash
flutter pub get
dart run build_runner build --delete-conflicting-outputs   # 改了 provider / model 后
flutter analyze --no-fatal-infos
dart run tool/test.dart
```

本地调试连演示实例：

```bash
flutter run -d macos --dart-define=BABEL_SERVER=http://127.0.0.1:8101 --dart-define=SAFE_MODE=true
```

图标由网站的巴别塔 SVG 生成：`python3 tool/babel_icons.py .`（需要 rsvg-convert、cwebp、magick）写出 Android / macOS / 托盘源文件，再跑 `dart run tool/generate_status_icons.dart` 生成托盘 PNG 和 Windows ico。

## 发布

打 `v*` tag（版本号取 `pubspec.yaml` 的 `version`），`.github/workflows/release.yaml` 会：

1. 扫描仓库里的私有字符串（`SENSITIVE_STRINGS`）。
2. 构建 Android APK（按 ABI 拆分）、Windows 安装包和 zip、macOS dmg（arm64 + Intel）。
3. 用 `tool/babel_manifest.py` 生成 `manifest.json`、`SHA256SUMS`，上传到网站服务器的 `/opt/subhub/downloads/`（先传安装包，最后替换 manifest），并在本仓库留一个 GitHub Release。

在 Actions 页手动运行 `release` 可以只构建不发布（`publish` 不勾选）。私有仓库的 macOS 构建按 10 倍计费，注意 Actions 分钟数。

发布说明写在仓库根目录的 `release-notes.md`。

需要的 Secrets：`BABEL_SERVER`、`KEYSTORE` / `KEY_ALIAS` / `STORE_PASSWORD` / `KEY_PASSWORD`（Android 签名，丢失后无法发布可覆盖安装的更新，务必另外备份）、`DEPLOY_HOST` / `DEPLOY_SSH_KEY` / `DEPLOY_KNOWN_HOSTS`（上传用；这把钥匙在服务器上被 `rrsync -wo /opt/subhub/downloads` 限制为只能写下载目录）、`SENSITIVE_STRINGS`。

macOS 和 Windows 版目前没有签名：macOS 第一次打开要右键「打开」，或执行 `xattr -dr com.apple.quarantine /Applications/BabelHost.app`；Windows SmartScreen 提示时点「更多信息 → 仍要运行」。

## 许可证

GPL-3.0，见 [LICENSE](LICENSE)。分发安装包时须向用户提供对应源码。
