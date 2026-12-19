# 岁岁长安 · iOS 版（新会话从这里接手）

> **先读 `HANDOFF.md`（2026-12-19，当前 1.32 / 55）**，再读本文件。
> 更新历史在 `README.md`「更新记录」。本文件只留长期规则与文件地图。

## 一句话

iOS 原生 Swift 外壳（WKWebView + 本机 HTTP 服务）套安卓同款网页界面；原生能力做小组件、App Intents、3D 车模、网络/Keychain。

## 位置

- 项目：`/1000/AI/icar-mod/ios-native`（fnOS「我的文件/AI/icar-mod/ios-native」）
- 仓库：`https://github.com/mu12138/icar-ios`（main，公开；更新提示靠它）
- 安卓参考：`/1000/AI/icar-mod/localapp`（只读参考，别把两边混着改）
- 出包落点：`/1000/AI/icar-mod/分享/` + GitHub Release 资产 `iCar-unsigned.ipa`
- 脚本项目（另一条腿）：`/1000/AI/icar-mod/ios`（Scriptable 版，当前 v1.9，见 HANDOFF §8）

## 当前版本

`1.32 (55)`。改动必须升版本号，`project.yml` 四个字段一起改（`release-ios.sh <版本>` 会改）：
`MARKETING_VERSION` / `CURRENT_PROJECT_VERSION` / `CFBundleShortVersionString` / `CFBundleVersion`（App 与 CarWidget 各一份）。
最低系统固定 **iOS 16.0**（别上调；iOS 17+ API 必须 `if #available(iOS 17.0, *)`）。

## 发布（2026-12 用户改规）

- 出包：`SKIP_QUARK=1 ./release-ios.sh 1.33`（升版本 → commit → push → Actions → 下载 ipa 到 `分享/` + GitHub Release）
  - **默认不传夸克**；只有用户明确说「传夸克」才手动 cp 过去。
  - push 偶发 GnuTLS 失败：`git -c http.version=HTTP/1.1 push origin main` 重试；脚本中途退出时手动 push + `gh run download` + `gh release create/upload`（资产名固定 `iCar-unsigned.ipa`）。
- 更新提示（用户说才推）：`./push-update.sh <版本> <build> "说明"`；**下载链接不传默认网盘 `https://pan.quark.cn/s/99af162ad542`**，用户明确说换链接才传 URL。
  推完验证 raw.githubusercontent 与 cdn.jsdelivr 两个源。
- `publish-ios.sh` 是旧一条龙（会压 zip + 传夸克），默认别用；除非用户说「老流程」。
- 动画/真机验证归用户；不要替他点手机。不要发 IM/站内通知（除非用户说「发通知」）。

## 关键事实/坑（别再踩）

- **App Group 在用户签名下扩展进程不可用**（真机验证 g0）：小组件跨进程数据走 **Keychain**（`Store`，service `cn.icar.native`，和 token 同路），App Group 的 UserDefaults/`.bin` 文件只作兜底。
  字段：`widgetCarModel`、`widgetCarPaint`、`widgetConfirm`、`widgetBackdrop`、`widgetPendingCmd/At`、`widgetLastAction*`。
- 小组件车图：`CarWidget/Assets.xcassets`（91 imageset：13×6 + 13 兜底；`scripts/gen-widget-cars.js` 重生成），
  `UIImage(named: "<model>_<paint>") ?? <model>`。别再引入 `AppIntentConfiguration`（真机灰占位）。
- 小组件没有「自选车模车漆」设置；自动跟 App（网页 `chooseModel/choosePaint` → `Native.widgetModel/widgetPaint`）。
- 背景三选一（灰/彩色/白）与「小组件按钮二次确认」开关见 HANDOFF §3.2；白色背景用深色文字调色板。
- 透明截图背景功能依赖 App Group，当前签名不可用，入口已删。
- 改 `iCar/WebUI` 任何文件后必须 `python3 scripts/gen-web-hashes.py`，否则 WebHashes 不一致会触发防篡改拦控车。
- 3D 车模必须走 `CarWebServer`（不能用 file://）；车型选择缩略图 base64 内嵌在 `app.js` 的 `MODEL_THUMBS`。
- 小组件布局/颜色改动后要检查 `CarStatusEntryView` 与 `CarQuickEntryView` 两处及白色调色板。
- 触感/提示音：设置 → 操作与反馈的「点击震动」「操作提示音」（默认开）存 `icar.haptic` / `icar.sound`（网页层判断开关）；
  原生 `iCar/Feedback.swift` 负责 `Native.haptic(kind)` / `Native.sound(kind)`：触感走 Taptic Engine 反馈生成器，
  提示音用 AVAudioPlayer 播运行时合成 WAV，`AVAudioSession .ambient`（跟随静音键、不打断音乐）。改 toast 成功/失败会联动双侧反馈。
- 不要改私有仓库 `icar-mod` 可见性；不要外泄 Android keystore；ios 仓库必须保持公开（更新提示用 raw/jsDelivr）。
- 新会话改完记得写 README 更新记录 + 升版本；不要把临时文件散在 /1000/AI 根目录（按主题子目录，统一 1001:1001）。

## 文件地图（精简）

- `CarWidget/CarWidget.swift`：2 个小组件、时间线条目、3 套背景、确认覆盖层
- `CarWidget/Assets.xcassets`：车图；`scripts/gen-widget-cars.js`
- `iCar/NativeBridge.swift`：JS 桥（status→syncWidget、widgetModel/widgetPaint/widgetBackdrop/widgetConfirm、haptic/sound、exec/air、kv、日志）
- `iCar/Feedback.swift`：触感 + 提示音（UINotification/ImpactFeedbackGenerator、AVAudioPlayer 合成 WAV）
- `iCar/Shared/CarGroup.swift`：共享数据（Keychain 优先 + App Group .bin 兜底）、设置、快照、待确认、反馈
- `iCar/Shared/CarIntents.swift`：小组件按钮 Intent + 快捷指令；`CarIntentEngine.swift`：请求/快速下发/快照刷新
- `iCar/WebUI/`：index.html / css/app.css / js/app.js / 3D 车模与缩略图；`scripts/check-web.js` 自检
- `iCar/CarWebServer.swift`：本机 HTTP（WebUI + 3D）；`WebUIView.swift`：WKWebView 包装
- `iCar/ChangAnAPI.swift`、`API+Features.swift`、`Keychain.swift`（`Store`）、`RSACrypto.swift`、`DebugLog.swift`、`Hardening.swift`
- `update/version.json`：iOS 更新/公告源；`release-ios.sh`、`push-update.sh`、`push-notice.sh`、`project.yml`、`README.md`

## 用户习惯

- 回答短：先结论后证据；不贴大段。
- 每次改动：版本号 +1（build +1）+ 更新记录；截图/视觉问题先给用户看再微调。
- 真机验证由用户做；不操作手机；不发主动通知。
- iOS 更新提示默认网盘链接 `https://pan.quark.cn/s/99af162ad542`，没说换就不换。
