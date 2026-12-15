# 交接：岁岁长安 · iOS 原生版（2026-12-11）

> 新会话先读这篇，再读同目录 `AGENTS.md`。读完就能干活，不用问上下文。

---

## 1. 一句话

iOS 客户端是个**原生壳**：界面直接用安卓那套网页（`iCar/WebUI`，WKWebView 加载本机 HTTP 服务，
端口 17822），Swift 只负责数据与系统能力（`NativeBridge` 实现安卓 `Native.*` 的桥方法）。
两端 UI 天然一致，但 **iOS 的网页是独立分支**，安卓改动靠手动挑过来。

## 2. 当前状态

| 项 | 值 |
|---|---|
| 版本 | **1.14 (37)**（`project.yml` 四个字段一起改，脚本会自动改） |
| 最低系统 | **iOS 16.0**（`project.yml` 的 `deploymentTarget.iOS`；改成 17 会让 iOS 16 装不上，见 §7） |
| 仓库 | `https://github.com/mu12138/icar-ios`（main，**必须公开**，见 §7） |
| 出包落点 | `/1000/AI/icar-mod/分享/`、夸克「iOS 测试版」（ipa）、「我的分享/iOS控车（先下载后解压）」（zip） |
| 更新/公告源 | 仓库 `update/version.json`（iOS 专用，与安卓 `icar-update` 隔离） |
| 线上推送 | `code=28 / version=1.5`，note=「增加了新拟态主题和空调调温」；notice=防倒卖公告（跳作者抖音） |
| 安装方式 | Sideloadly + 免费 Apple ID（7 天重签）；企业签不稳，别用 |

v1.14 的改动（相对 1.13）：修 360 照片大图打不开（只有问号）：absUrl 处理协议相对 //host、反斜杠、无协议主机；
点开大图先直连原图再回退本机代理；空地址提示；代理超时 60 秒。

v1.13 的改动（相对 1.12）：小组件 TimelineProvider 自己拉车况（超 2 分钟用 App Group 登录态调 /app2/api/car/data，
同官方 CarService.refresh）；操作反馈条（组件内 45 秒，不发通知）；背景改液态玻璃（四色光晕 + 玻璃反光 + 亮边）。

v1.12 的改动（相对 1.11）：小组件按钮 iOS 17+ 一律 AppIntent 直接执行（不跳 App，对照官方 CarWidget）；
iOS 16 静态图标；没快照也按安卓布局显示默认车模 + `--`；CI ad-hoc codesign 带 entitlements；App 回前台自动写快照。

v1.11 的改动（相对 1.10）：恢复「快捷控车」小组件；免费签名（无 App Group）时小组件按钮走
`carremote://` 深链打开 App 执行（App 进程有 Keychain），并在 App 里 toast 结果；有 App Group + iOS 17
仍直接 AppIntent；占位文案说明免费签名限制。

v1.10 的改动（相对 1.9）：小组件外观照安卓 7.9.39 的 `widget_car.xml` 重做（左车况+进度条+锁/时间，
右车模按车型车漆取预渲染图，底部 4 图标按钮 解锁/锁车/空调/启动，深色毛玻璃圆角 22，只留中号 4×2）。

v1.9 的改动（相对 1.8）：**桌面小组件 CarWidget**（车况 + 快捷控车两个 widget，App Group 快照 +
App Intents 按钮）+ **快捷指令**（ControlCarIntent 等 10 个 intent + Siri 短语）。参考官方
`长安控车_1.11.8` 的 CarWidget/CarCore 做法；iOS 17+ 才能点小组件按钮，iOS 16 只显示车况；
小组件需付费账号的 App Group，免费签名下 App / 快捷指令照常可用。

v1.8 的改动（相对 1.7）：**柔和主题**（9 套莫兰迪配色，移植自安卓 7.9.39）+ **多车切换**
（点车名弹列表，carId/车型/vin 一起换、控车码按车存）+ **车辆名称自定义**（本机名，不改服务器）。

v1.6 的改动（相对 1.5）：**最低系统 17.0 → 16.0**，功能不变（原生无 iOS 17 专属 API、`WebUI`
无 iOS 16 不支持的 CSS/JS，已核对）。iOS 17/18 机器装同一个包。

v1.5 的改动（相对 1.2）：
- **设置页四分类**（外观与首页 / 车辆设置 / 操作与反馈 / 关于与支持）+ 二级页「‹ 返回」
- **空调**：设定温度 18–32℃ 步进、开启时带 `temperature` 下发；修「已关闭时点关闭被拦」
- **新拟态主题**：外观面板切「自定义 / 新拟态」，三档强度，整套浅色皮肤（卡片浮起、控件凹陷）
- **360 照片**：`__img?u=` 本机代理 + ATS `NSAllowsArbitraryLoadsInWebContent`，失败自动直连、再失败显示「加载失败·域名」

## 3. 目录

```
/1000/AI/icar-mod/ios-native          ← fnOS：我的文件/AI/icar-mod/ios-native
├─ iCar/
│  ├─ WebUI/            网页界面（index.html / css / js / bg / img / xm / textures / 3D 缩略图）
│  ├─ CarWeb/3D/        3D 车模 glb（25M，网页经本机服务按 /3D/xxx.glb 取）
│  ├─ NativeBridge.swift JS 桥（38+ 方法：车况 JSON、空调温度、照片、轨迹、地图、更新检查）
│  ├─ WebUIView.swift    WKWebView 容器：加载/重试/崩溃恢复/安全区/键盘
│  ├─ CarWebServer.swift 本机 HTTP 服务：端口 17822 优先；含 `__bg.jpg`、`__img?u=` 图片代理（URLSession+NSCache）
│  ├─ ChangAnAPI.swift   登录/车况/下发指令/轮询（RSA-OAEP）
│  ├─ API+Features.swift 轨迹/记录/定位/360 照片/开放平台空调（openExec 带温度）
│  ├─ Hardening.swift    调试器·越狱探测 + 网页资源 SHA-256 自检
│  ├─ WebHashes.swift    构建时生成，别手改
│  ├─ DebugLog.swift     日志落 Documents/bridge.log（调用方式 `DebugLog.shared.add(...)`）
│  └─ Assets.xcassets
├─ update/version.json  iOS 更新/公告源
├─ scripts/gen-web-hashes.py
├─ release-ios.sh   publish-ios.sh   push-update.sh   push-notice.sh
├─ project.yml   AGENTS.md   HANDOFF.md（本文）   README.md（更新记录）
```

## 4. 架构要点

- **桥两条通道**：同步（`state/kvGet/version/pinCode/accepted…`）走 `prompt("icar:{…}")` 当场返回；
  异步（`status/exec/trips/photos/air…`）走 `messageHandlers.icar` + `window.__cb(id, ok, msg)` 回调。
- **空调**只走开放平台：`Native.air(temp)` → `openExec("openAir", temperature:)`，
  `mapArgsJson` 为 `{"temperature":"24"}`；关闭传 `{}`。温度存在网页 `icar.acTemp`（18–32）。
- **照片**：列表走 `/appserver/api/file/getMediaFilesByUserIdAndCarId`；图片统一走本机
  `__img?u=<百分号编码原地址>` 代理（WKWebView 受 ATS 限制，直连 CDN 会空图）。
- **主题**：`applyTheme()` 读 `icar.themeMode`（custom / neu）；新拟态下 `body.neu` + 固定浅色变量，
  自定义项由 CSS `body.neu #custom-group{display:none}` 收起，强调色仍可调。
- **安全区**：`didFinish` 把 `--sat/--sab` 写进页面。
- **加固**：网页 5 个关键文件哈希对不上 → 界面照常、控车指令返回「执行失败，请稍后重试」。

## 5. 发布（顺序别换）

```bash
cd /1000/AI/icar-mod/ios-native
./release-ios.sh 2.5           # 1) 出包：升版本四字段 → commit&push → 等 Actions → 下载 ipa 到 分享/ 与夸克「iOS 测试版」
# 2) 压 zip 并传到夸克「我的分享/iOS控车（先下载后解压）」
./push-update.sh 2.5 38 https://pan.quark.cn/s/99af162ad542 "更新说明一句话"
# 3) 校验 raw + jsDelivr
```

- `publish-ios.sh <版本>` 是「出包+压缩+上传+推送+校验」一条龙，但它会**重新出包并把 build +1**；
  已经出好包时别用它，照上面手动走。
- 只发公告：`./push-notice.sh "文字" [链接] [按钮文字]`（与更新条独立，可同时存在）。
  公告按**文字内容**去重（`icar.noticeSeen`），改字才会再弹。
- 夸克上传只在用户明确说「传夸克/上传」时做。

## 6. 已知限制 / 待办

1. **桌面小组件**：要 App Group（付费账号）。官方「长安控车」的做法已分析在
   `docs/长安控车-小组件实现分析.md`（WidgetKit + 共享 UserDefaults 快照 + AppIntent，30+ 按钮）。
2. **近场取车机行车记录仪**：官方 App 的包不在手上，协议未知。需要官方 ipa 或车上抓一次包
   （连车机热点 → 局域网 HTTP 或云端媒体服务）。iOS 侧本地网络权限免费可用；自动连热点要付费能力。
3. **与安卓的差距**（安卓已到 7.9/8.0 线；**天气主题、快捷指令不做**，用户 2026-12-11 明确）：柔和/霓虹主题、天气主题（`skybg.js`）、行车记录仪、
   车模透明、桌面小组件、卡片点按切换等，按用户点名「挑功能」搬。
4. **状态栏颜色**：新拟态是浅底，iOS 状态栏文字色暂未跟随（桥里没有对应方法，需要时再加）。
5. 分享版保留捐赠二维码与作者抖音入口（用户明确要求，不做去物料处理）。

## 7. 踩过的坑（别再踩）

- **`icar-ios` 必须公开**：App 匿名拉 `raw.githubusercontent.com/.../update/version.json`，
  仓库私有 → 404 → 更新条和公告静默失效（12-02~12-04 就丢过两天）。仓库里没有密钥/证书。
- **`note` 与 `notice` 别写同一句**：会同时弹两条一样的（更新条 + 公告条）。
- **每次出包都必须是 iOS 16.0 起**（2026-12-11 用户定规，所有后续版本适用）：
  `deploymentTarget.iOS` 不许上调；出包后核对 `Payload/iCar.app/Info.plist` 的 `MinimumOSVersion`。
- **`deploymentTarget.iOS` 就是安装门槛**：iOS 16 设备在 Sideloadly 阶段按 Info.plist 的
  `MinimumOSVersion` 拒装（报 `The app requires iOS 17.0 or later`）。现在定 16.0；
  要引用 iOS 17+ API（`viewIsAppearing`、`registerForTraitChanges`、`isInspectable`、
  SwiftUI 的 `onChange(of:_:)` 双参数版、`@Observable`、`ContentUnavailableView` 等）
  必须包 `if #available(iOS 17, *)`，否则 iOS 16 编译报错或运行崩。
- 改完 `iCar/WebUI` 里任何文件，**必须** `python3 scripts/gen-web-hashes.py`，否则 App 判定资源被改 → 控车失败。
  只改 `bg/` 图片不影响（不在哈希表里）。
- **WKWebView 里网页内容不受 `NSAllowsArbitraryLoads` 约束**，要单独开 `NSAllowsArbitraryLoadsInWebContent`；
  远程图片一律走本机代理更稳。
- `DebugLog` 是单例，写日志用 `DebugLog.shared.add(...)`（不是 `DebugLog.log`）。
- POST 不要自动带 `token=…` 表单：安卓这些接口是空 body，多余 body 会让服务端 500。
- 地图 URL 里的中文必须百分号转义，否则 `URL(string:)` 返回 nil（点了没反应）。
- `LSApplicationQueriesSchemes` 不加（iosamap/baidumap/maps），`canOpenURL` 永远 false。
- 端口随机会导致页面 localStorage 失效 → 固定 17822，占用才回退。
- **git push 走 HTTPS 常 GnuTLS/连不上**：用 `git -c http.version=HTTP/1.1 push`，一次就过；SSH 没配公钥。
- 版本号四个字段必须一起改（`MARKETING_VERSION` / `CURRENT_PROJECT_VERSION` / `CFBundleShortVersionString` / `CFBundleVersion`）。
- `update/**`、`*.md`、`*.sh` 的提交不触发重新编译（workflow `paths-ignore`）。
- 二级弹层滚不动：`.sheet-bd` 必须 `min-height:0`，否则 flex 子项按内容撑高、手势穿到主页。

## 8. 常用命令

```bash
cd /1000/AI/icar-mod/ios-native
./release-ios.sh 1.6            # 出包
./push-update.sh 1.6 29 <url>   # 只推更新提示
./push-notice.sh "公告" [url]    # 只发公告
python3 scripts/gen-web-hashes.py
gh run list --limit 3           # 看 CI
gh api -X PATCH repos/mu12138/icar-ios -f visibility=public   # 万一又变私有
```

日志：手机 文件 App → 岁岁长安 → `bridge.log`（每次网络请求 + 桥调用 + 照片列表/代理失败原因）。

## 9. Scriptable 版（`/1000/AI/icar-mod/ios/`，另一条腿）

- 现状 **v1.8**：登录输入改原生弹窗，读值三重兜底（`TextField.text` → `textFieldValue` → `textFields[0].text`），
  读不到退剪贴板；菜单里带「输入框自检」；16 份脚本副本内容一致，靠文件名映射指令。
- 新增 Scriptable 后**不要用 Alert 文本框收输入**（新版读不回值）；WebView 也不行
  （`present()` 不带值、`completion` 只对 `evaluateJavaScript` 生效）。
- 包：`ios/iCar-脚本包-v1.8.zip`（只含 `scripts/`，不再带单文件）；说明 `ios/使用说明-Scriptable版.md`。

## 10. 跟用户沟通的约定

- 回答短，先结论再证据；步骤一条一条列。
- 交付物给完整路径 + fnOS 位置；改完必须升版本号并写更新记录（`README.md` 的「更新记录」）。
- 真机/车辆验证由用户做；不要替他点手机上的确认，不要自动删除手机上的东西。
- 只有用户明确说「推送/发公告」才推，默认静默。
