# 123AV 原生 iOS 客户端（IPA 工程）

通过 REA 抓取 `https://123av.com/cn` 首页与详情页，确认站点结构、接口与播放链路后，生成的原生 SwiftUI iPhone 应用工程。

## 已确认的数据链路

- 首页 HTML：`https://123av.com/cn`
  - 解析 `featured__img` / `featured__dur` / `featured__title` 轮播。
  - 解析 `card__cover` / `card__img` / `card__dur` / `card__title` 卡片。
- 列表页：`/cn/new`、`/cn/hot`、`/cn/recent`，分页 `?page=N`，下一页由 `rel="next"` 解析。
- 搜索：`/cn/search?keyword=...`
- 推荐接口：`https://rec2.123av.com`
  - `POST /users/{userId}/segments`
  - `POST /batch`
  - `POST /next/items/{recommId}`
  - `POST /items/{code}/items`
  - 签名：`simpleHash(key + timestamp + userAgent)`，`key` 从首页 `recSections` 配置中提取。
- 详情页：`/cn/v/{code}`
  - 解析标题、封面、简介、元信息、相关视频。
  - 从 `x-data="player(JSON.parse('...'))"` 中解析剧集 iframe 地址。
- 播放链路：
  - 剧集地址形如 `https://sadie-shop.site/e/{embedId}?poster=...`
  - `GET https://sadie-shop.site/stream?poster=...&id={embedId}` 返回 `media.stream`（HLS `.m3u8`）。
  - HLS 域名要求 `Referer: https://sadie-shop.site/`，否则返回 403；原生 `AVPlayer` 通过 `AVURLAssetHTTPHeaderFieldsKey` 附带 Referer/Origin/User-Agent。
  - 原生播放失败时自动回退 `WKWebView` 内嵌播放。

REA 证据与原始抓取结果保存在 `.rea/`：

- `123av-capture-bundle.json`：首页 REA 浏览器捕获（DOM、网络、截图）。
- `detail-bundle.json`：详情页 REA 捕获。
- `home-dom.txt`、`detail-dom.txt`、`home-screenshot.png`：从证据中导出的页面数据。

## 工程结构

```
123AV/
  App/                  SwiftUI 入口、主题
  Models/               数据模型
  Services/             HTML 解析、站点抓取、推荐接口、播放源解析、收藏、图片缓存
  Views/                首页、最新、热门、搜索、收藏、详情
  Views/Components/     轮播、卡片、AVPlayer、WKWebView 回退
  Resources/            AppIcon、AccentColor、LaunchBackground
123AV.xcodeproj/        Xcode 工程（已通过 pbxproj 解析校验）
project.yml             XcodeGen 可选配置
scripts/build_ipa.sh    构建未签名 / 已签名 IPA
.github/workflows/      GitHub Actions macOS 构建 IPA
```

## 构建 IPA

### 方式 A：GitHub Actions（无需本地 Mac）

把本目录推送到 GitHub 仓库，进入 Actions，运行 `Build unsigned IPA`。完成后下载 artifact `123AV-unsigned-ipa`。

未签名 IPA 需要自签工具（AltStore、Sideloadly、TrollStore 等）安装到设备。

### 方式 B：macOS + Xcode

```bash
chmod +x scripts/build_ipa.sh
./scripts/build_ipa.sh
# 输出：build/123AV-unsigned.ipa
```

已签名构建（需要 Apple Developer Team 与描述文件）：

```bash
TEAM_ID=YOUR_TEAM_ID EXPORT_METHOD=development ./scripts/build_ipa.sh
# 输出：build/signed/123AV.ipa
```

也可以直接用 Xcode 打开 `123AV.xcodeproj`，设置 Signing & Capabilities 后运行到真机或 Archive。

## 播放器能力

- 深色简洁控制层，播放时 3.5 秒自动隐藏，点击画面切换控件
- 进度条拖拽：自定义轨道、缓冲进度、拖动时间 HUD、松手跳转
- 倍速：0.5x / 0.75x / 1.0x / 1.25x / 1.5x / 2.0x，可记忆
- 音量：音量面板、静音切换、右侧上下滑动调节，可记忆
- 全屏：`fullScreenCover` + 横屏请求，支持退出全屏与状态栏隐藏
- 播放记忆：按 `视频代码|集数` 保存进度，重新进入自动续播
- 截图：`AVAssetImageGenerator` + `AVPlayerItemVideoOutput` 抓帧，保存到相册
- 自动字幕：按番号从 SubtitleCat 搜索并下载 `.srt`，优先简体中文 → 繁体中文 → 中文 → 英文；支持 `FC2-PPV-xxxx` 用数字后缀回查；解析时间轴后叠加显示
- 字幕控制：控件栏字幕按钮、键盘 `C` 开关字幕；未匹配时提示“未找到匹配字幕”
- 音频会话：`.playback` + `.moviePlayback`，启动和播放前都会激活，静音键不影响播放声音；音量不跨启动持久化，新视频默认 100%
- 稳定性：相关视频在当前详情页内切换，避免多个 AVPlayer 叠栈；8 秒卡顿看门狗自动重试，再次卡顿提供重试/内嵌播放；截图输出仅在截图时临时挂载
- 可拖动进度：拖动前记录播放状态，松手 seek 后自动恢复播放和原倍速
- 播放列表：剧集列表 + 相关视频列表，可直接切换
- 手势：单击显隐控件、双击左右快退/快进 10 秒、双击中间播放/暂停、横向拖动进度、左侧上下亮度、右侧上下音量
- 键盘快捷键：空格播放/暂停、方向键快退/快进/音量、`M` 静音、`F` 全屏、`S` 截图、`P` 播放列表、`[`/`]` 调速、`Esc` 退出/隐藏
- 异常提示：网络失败、403/源失效、编码不支持、超时、缓冲中、截图失败等均有中文提示和重试/内嵌播放按钮

## 分类导航

首页顶部分类条已补齐站点主导航：

- 新：`/cn/new`
- 热门：`/cn/hot`
- 最近：`/cn/recent`
- 趋势：今天 / 本周 / 本月（`/cn/all?sort=today|week|month`）
- 类型：有码 / 无码 / 无码泄露
- 集合：类别 / 女演员 / 制作商 / 系列（实时抓取分类列表）
- 业余：SIRO / LUXU / 200GANA / PRESTIGE / ORECO / S-CUTE / ARA / 390JAC
- 无码：FC2 / HEYZO / 1pondo / Caribbeancom / 10musume / Pacopacomama / Tokyo Hot / XXX-AV

## GitHub 构建结果

- 仓库：`https://github.com/junhuanshang-ux/123av-ios`
- 工作流：`Build unsigned IPA`（`macos-latest`）
- 成功运行：`50610384980`
- 产物：`build/123AV-unsigned.ipa`（820,353 bytes）
- Bundle ID：`com.skyfilm.av123`
- 架构：`arm64`，Mach-O 64-bit，最低 iOS 16.0
- SHA-256：`9d221807db27236f8dd340309791f0a2f538a2a3b59f095f5f7b344eb24d592d`

未签名 IPA 需要自签工具（AltStore、Sideloadly、TrollStore 等）安装到设备。

## 校验状态

- `123AV.xcodeproj/project.pbxproj` 已通过 `pbxproj` 解析：165 个对象，target `123AV`。
- 所有 32 个 Swift 源文件均已加入 Sources Build Phase。
- 抓取到的 HTML 已用与 Swift 相同的正则验证：首页 6 个分区、列表页 12 张卡片、详情页元信息 9 行、相关视频 11 条。
- 推荐接口、相似推荐接口、`/stream` 播放源接口均已实际请求验证返回 200。
- GitHub Actions 已实际完成 `xcodebuild` 编译并生成 `123AV-unsigned.ipa`；IPA 内 `Payload/123AV.app/123AV` 为 arm64 Mach-O，`Info.plist` 字段校验通过。
- 未执行：真机安装与运行验证（需要 iPhone 自签安装）。
