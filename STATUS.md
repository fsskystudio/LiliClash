# 狸哩clash 开发状态
- 2026-12-18 开工。基于 concord-net/FlClash (GPL-3.0)，本地定制，不推 GitHub。
- 克隆完成：src/，上游 commit 75e06da，子模块 concord 08d5aa5、prism_ui 56c7cde（.gitmodules 本地改 HTTPS 以便克隆）。
- 本机：JDK17 (~/jdk)，Android SDK (~/android-sdk)，无 Flutter/Go/Rust，待装到 ~/workspace/tools/。
- 摸清代码：分应用(AccessView+ChinaPackageMatcher智能选)、Tile(TileService)、切网(NetworkObserver 200ms防抖→Core network.update interfaceChanged→内核close_all+清DNS缓存+reset sessions)、后台暂停(core_manager/app_manager)、出口卡(current_outbound+ip_quality)、测速仅手动，上游均已有。
- 改动：改名狸哩clash(strings+displayAppName，内部appName保留)、applicationId=com.fsskystudio.liliclash、release去.dev后缀；新增 lib/common/lili_preset.dart（预置国内黑名单40包+覆写模板：DNS固定fake-ip/DoH、健康检查>=600s+lazy、自定义规则前置、rule-provider间隔>=1天不改format）；默认开启黑名单模式+预置清单；分应用页加一键预置；模板在setup_profile订阅生成时最后合并；安卓首页默认去掉网速卡；新增模板单元测试。
- 工具链后台安装中：Flutter 3.50.3 / Rust 1.100 / SDK37 / NDK28.2。
- 图标：用户指定图方形裁切 box=(0,80,860,940) 脸+鱼鳍耳居中避开前景手，成品 ~/workspace/flclash-custom/icon-1024.png；已生成 adaptive foreground(720, inset 0, 去monochrome旧logo)、各密度 mipmap+round、TV 图标/banner、assets/images/icon.png(关于页)。未改形象。
- 首页顶部动态头像：圆形视频(本地mp4 normal/eating/drinking/sleepy+webp海报)，状态接口 lili-status 映射同官网，5分钟刷新，后台暂停，双缓冲交叉淡化换源，状态文案「现在：label」；video_player ^2.14.1。
- 开始构建 arm64 release APK（CARGO_BUILD_JOBS=2）。SDK37/NDK28.2 直链下载手动安装（sdkmanager 代理认证 bug）。analyze 无问题；flutter test 因宿主机 rust_api native assets 构建失败未跑通（非本次代码）。
- 构建卡点已解：Gradle daemon 监听 IPv6-mapped、client 写不进去，GRADLE_OPTS=-Djava.net.preferIPv4Stack=true 后 dispatch 正常。gradle.properties 本地调低内存（-Xmx1G/workers=1/daemon=false），wrapper distributionUrl 指向本地 gradle zip（本机代理认证 bug，勿提交此改动语义）。
- Gradle 依赖下载卡点：出口代理 MITM CA 不在 JDK truststore，dl.google.com 握手被掐、AGP 解析不到。已把系统 Hatch CA 导入 ~/workspace/tools/cacerts 并经 JAVA_TOOL_OPTIONS 指定。
- :core:cargoCore 需要 Go（Tailscale 库），已装 Go 1.27.0 到 tools/go 并入 PATH；lint 依赖下载超时为瞬时，重跑增量构建。
- 速度辅助层：tcp-concurrent/unified-delay=true、url-test/smart tolerance 缺省补 50（不覆盖订阅值）、健康检查下限 600→300s 保持 lazy、DNS cache-algorithm=arc（内核 config/src/dns.rs 核实支持 lru/arc）。analyze 无问题，独立 dart 断言脚本跑通；flutter test 仍受宿主机 native assets 限制。构建进行中（cargoCore 编译内核），Dart 改动增量重打不推倒内核缓存。
- 构建被 runtime 重启中断（cargoCore 编译 concord-proxy 处），缓存保留，增量重跑 build.sh。
- tsnet 要求 go1.27.3 精确版，已替换（原 1.27.0 被拒）。
- PKIX signature check failed：重启后出口 CA 轮换，重新导入当前 CA 到 tools/cacerts 后增量重跑。
- 构建成功 BUILD_EXIT=0。APK: ~/workspace/your_files/lili-clash.apk，51M，sha256 c1b8eb49972e848125779a8d82eb1a6635f968687a44c33bf86a11ea8e940860。
- aapt: package com.fsskystudio.liliclash, label 狸哩clash, versionName 0.9.6 versionCode 2026112401, minSdk 24 target/compile 37, native-code arm64-v8a。
- apksigner verify 通过（v2，debug 签名）；zipalign -c 通过。APK 内含 libconcord.so/libconcord_tsnet.so 及四段头像 mp4/webp。
- 未真机验证：分应用排除、Tile、切网自愈、订阅导入、头像播放/状态切换、出口 IP。

## 2026-12-19 修复轮（免责声明/关于页/UA/UI黑白重做/网站下载）
- 全语言 arb 用户可见 FlClash→狸哩clash，免责声明全文改名，简介重写去 Concord，许可证末尾保留「基于 FlClash 开源项目二次开发 · GPL-3.0」署名行；gen-l10n 重新生成。
- 关于页重写：狸哩 logo+标题+版本/GPL pill+简介；删贡献者段（June2/Arue 头像素材已删）、删项目/内核/UI/Telegram 链接段、删更新段与检查更新按钮。
- 自动更新禁用：autoCheckUpdate 默认 false，update.dart checkUpdate/testDownload 源头返回，迁移10 强制关。
- PRE 角标根因 APP_ENV 默认 pre，build.sh 加 --dart-define=APP_ENV=stable。
- UA 修复：package.dart 改 LiliClash/v$version clash-verge Platform/... 纯 ASCII（本地 HttpHeaders 验证通过）；备份/日志文件名 lili-clash 前缀，MITM 证书 LiliClash-CA.crt，HAR 文件名 lili-clash。
- 通知标题、launch displayName、托盘/窗口/错误页标题、MITM module.prop 显示名改狸哩clash。
- UI 重做（黑/白纯色主题，用户纠正不要紫、不要灰阶混搭）：genColorScheme 覆盖为纯白主题（白底黑字黑按钮）/纯黑主题（黑底白字白按钮），设置-主题可切换 跟随系统/白/黑；删主题色选择与纯黑开关（恒纯黑）。首页 hero 反色卡（黑卡白字/白卡黑字）+108px 圆角动态头像+状态胶囊；连接大圆按钮 118px；底部导航悬浮胶囊，页签改名 首页/节点/配置/我的；全局圆角加大（md20/lg24/xl28/xxl32/listGroup30）；首页卡片顺序 出口→策略组→模式→配置。迁移10：旧红默认→黑、悬浮导航开、自动更新关、旧默认卡片顺序换新序。升级覆盖安装后自动生效。
- 新包：versionName 0.9.6 / versionCode 2026112402（+1），52,980,028 字节，sha256 6eb3cb762a520c595e6c7782e91940ebb38a079e191498cb24e2d8646b28b2ac，包名 com.fsskystudio.liliclash，标签狸哩clash，arm64，同 debug 签名（证书 SHA-256 63ede274... 与首版一致），zipalign ok，内核库在包内。
- 网站部署：https://lili.fsskystudio.com/download/lili-clash.apk（644，curl 200，下载回 sha256 与本地一致，Content-Type application/octet-stream）；主页学英文卡下、动态区前加「下载狸哩clash」入口（id=clash-entry，不在 XMAS 块内），主页备份 index.html.bak-20261219-clash。
- 残留内部标识：appName='FlClash' 常量、FlClashCore/FlClashHelperService、pipe/socket 名、repository 常量（更新已禁用不请求）、FlClash.lock、通知渠道 ID、FlClashApplication 类名、MITM 内核 product_name=FlClash（证书 subject 含 FlClash CA，改需内核重编，保留）、桌面平台 runner 未改（不在 APK 内）、arb 中 Windows 提示的 FlClashCore.exe/FlClashHelperService 实际文件名。
- 未真机验证：订阅添加、VPN 启停/权限、节点切换测速、分应用排除、Tile、切网自愈、黑白主题实际观感、头像播放/状态切换、出口 IP/延迟。

## 2026-12-19 v3 UI 真重做 + 动画 + 十三项功能
- 设计稿 v3（用户确认）：纯白整页全白/纯黑整页全黑，只有黑白，无反色块无紫色；刻度环/仪表盘/细线图质感。
- 四页重写：首页（LILI CLASH 页眉、双层刻度环动态头像+状态胶囊、仪表盘连接开关刻度环/虚线同心圆/进度弧、出口/延迟/速度三栏+速度细线图、当前节点地区圆标、模式滑动分段、断网急救入口）；节点（PROXIES 标签+大号细体总数、策略组下划线页签、地区圆标/协议标签/大号细体延迟+五格刻度、选中描边动画）；配置（PROFILES 标签、流量环+斜纹流量条+到期/剩余、备用卡、添加订阅）；我的（刻度环头像+状态、双线分隔、细线菜单带说明状态值、主题滑动分段、页脚）。关于页描边药丸+刻度环 logo+「作者 X：@Love_Tifa_01」外链。
- 动画：主页面切换淡入+方向性轻移/缩放 220ms（_FadeTabPage）、底部导航 lens 滑动（prism_ui）、连接按钮连接中弧转动/已连接呼吸/未连接静止（后台停）、主题 ThemeCrossFade、次级页 CardPageRoute 200ms 滑入淡出、模式/主题分段滑动指示、节点选中描边过渡。
- 功能 1-8：测速并选最优（进度文案+切后核对提示）、订阅流量/到期提醒（App 内横幅+配置页提醒条+系统通知原生通道 notifySubscription，每日去重，可关）、可信 Wi-Fi（默认关，定位权限说明，自动关/恢复不抢手动）、桌面小组件（黑白两套，状态/节点/延迟，点击开关，状态变化刷新）、扫码导入（原有流程核对+重复订阅拦截）、节点收藏（星标置顶，按名持久化）、分流人话版（走代理/直连/拦截徽标+规则+链路）、延迟历史曲线（24h 本地记录，详情 sheet，30 分钟采样默认关）。
- 功能五项：局域网共享（allowLan 开关+IP:端口+复制+二维码，默认关）、断网急救（断连接→清 DNS→重启内核→核对节点，进度面板）、狸哩配置包导出/导入 JSON（含订阅链接提醒，排除 token 类键）、链式代理前置中转（dialer-proxy 写覆写模板持久化，即时 apply）、报错抽屉（分类过滤 50 条，可清空复制）。
- 构建：dart analyze lib 全干净；arm64 release BUILD_EXIT=0（中途 Kotlin distinctUntilChanged 弃用错误已修）；versionName 0.9.6 / versionCode 2026112403，52,736,544 字节，sha256 866b45e995e3ce1579da8e8cc3daa1b8fa84908c5607ac5e980c153858404932，同 debug 签名（63ede274…），zipalign ok，内核库+头像视频在包内。
- 网站：https://lili.fsskystudio.com/download/lili-clash.apk 已更新（服务器 sha 一致；Cloudflare 缓存旧包，主页入口链接加 ?v=2026112403 绕过，带参下载 sha 一致；主页备份 index.html.bak-20261219-clash-v3）。
- 未真机验证：全部新 UI 观感与动画手感、订阅添加、VPN 启停、选优切换、收藏置顶、曲线、小组件添加/点击、可信 Wi-Fi 自动关恢复、扫码、提醒通知、局域网共享连通、急救、配置包导入导出、链式拨号、报错分类命中率。

## 2026-12-19 顶部空白修复（真机截图反馈）
- 根因：首页 DashboardView 用了无标题 Scaffold，生成空的浮动应用栏（72dp+渐变罩，罩叠出灰块），body 的 MediaQuery 顶部又被改成状态栏+72，首页再加 contentTopPadding（状态栏+72+12）双重预留，页眉被顶到状态栏下约 92dp 处。修：首页去掉 Scaffold 改 ColoredBox 纯白/纯黑铺满，顶部只留状态栏高度+8，页眉贴状态栏下方；状态栏透明+图标明暗随主题（ThemeManager 已有），底色铺满后状态栏即纯白/纯黑。
- 四主页面核对：节点页 AppBarClearance+12 正确；我的页 sectionsTopPadding 正确；配置页页眉原只加 12 会压在浮动标题栏下，改 contentTopPadding；次级页面沿用上游 Scaffold+contentTopPadding 模式未动。
- 底部遮挡：首页 sheet 底部内边距 24→40（另加 bottomInset），出口 IP 行滚动到底不被悬浮导航盖。
- ⚠️ 签名变更：旧包证书 63ede274… 的 debug keystore 找不到了（之前构建 HOME 飘移、钥匙在已清理的临时 home；全盘只剩 /home/hatch/.android 的 f3e6dbc9… 和本次误生成的 /root 的 f19a7e46…）。新包证书 f3e6dbc9…，与旧包不同，**不能覆盖安装，须先卸载旧版**（建议先用旧版「配置包导出」备份订阅再导入）。已把 f3e6 钥匙钉到 ~/workspace/flclash-custom/lili-debug.keystore（600）并在 android/app/build.gradle.kts 写死 debug signingConfig，build.sh 钉 -Duser.home=$HOME，以后签名不再变。
- 新包：versionCode 2026112404，52,736,260 字节，sha256 67a5549f11bb3797c266bc84b0a2892d340a0eb186359f7d6970f7da4647b313，zipalign ok，analyze 改动文件干净。网站已更新，下载链接 ?v=2026112404，下载回 sha 一致，主页入口版本号已同步（备份 index.html.bak-20261219-clash-v4）。
- 未真机验证：顶部空白/灰块是否消失、配置页页眉位置、底部 IP 行遮挡。

## 2026-12-19 v0.9.7 自有远程更新检查
- 版本规则（用户定）：只要打包出新版就 +0.0.1，不管改动大小，versionCode 同步递增。
- 新增 lib/common/lili_update.dart：启动静默查 https://lili.fsskystudio.com/clash-version.json（带时间戳绕缓存，12 小时节流），versionCode 大于当前才弹「发现新版本+说明+去下载/稍后」，稍后同版本隔天再弹；关于页加「检查更新」手动入口，无新版提示已是最新。UpdateAction.checkUpdate 改走自有检查，上游 FlClash 更新保持关死。
- 新包：versionName 0.9.7 / versionCode 2026112405，52,740,404 字节，sha256 9bbff59f4efd6881023366c15ecbf38d0cfe98c04371de4cd8d1f268c427f033，签名与 0.9.6 线上版一致（f3e6dbc9…），zipalign ok，analyze 改动文件干净。
- 部署：服务器 APK 已更新，clash.html 版本号/下载链接 ?v=2026112405 已同步（备份 clash.html.bak-20261219-v097），clash-version.json 上线。curl 验证版本文件/下载页/APK 直链 200。
- 未真机验证：覆盖安装、启动弹窗（需等下个版本发布后旧版才会弹）、手动检查反馈。

## 2026-12-20 v0.9.8「我的」页分组 + 请求/日志收口
- 我的页首屏只留常用项：分应用、主题白/黑切换、Tile、订阅覆写、可信 Wi-Fi、订阅到期提醒、局域网共享、断网急救、请求/日志（单入口）、备份与恢复、检查更新、「系统与内核」入口。
- 新增「系统与内核」二级页：常规、进阶配置、主题设置、资源/用量等 more 项、语言、快捷键（桌面）、开发者模式、免责声明、关于，功能不丢。
- 新增 lib/views/lili_requests_logs.dart：请求/日志三 Tab（报错抽屉默认/完整日志/连接），滑动指示+淡入，Tab 懒构建且保留状态；LogsView/RequestsView/LiliErrorDrawerView 加 embedded 参数，嵌入时不带自身 Scaffold（搜索/溢出菜单留在独立页，桌面导航入口不变）。
- 全量回归（静态）：dart analyze lib 全干净；四主页面/顶部空白修复/底部遮挡/UA 纯 ASCII/测速选优/收藏/曲线/分应用 addDisallowedApplication/Tile/可信 Wi-Fi/局域网/急救/备份/链式 dialer-proxy/扫码/提醒/小组件/主题/头像状态接口（实查 sleep）逐项 grep 核对在位；flutter test 因宿主机 rust_api native assets 构建失败未跑（老问题，非本次代码）。
- 新包：versionName 0.9.8 / versionCode 2026112406，52,745,340 字节，sha256 d61641fa96dcdc0512759e20fc5c2f5c877467fd2b870cb0a40f8de727fcbefa，签名 f3e6dbc9… 同线上版可覆盖，zipalign ok，内核库+头像视频在包内。
- 部署：服务器 APK 已更新，clash.html 显示 0.9.8、下载链接 ?v=2026112406，clash-version.json 0.9.8/2026112406 带分组更新说明（备份 clash.html.bak-20261220-v098 等）；公网 curl 验证版本文件/下载页/APK 下载 sha 与本地一致。下载计数实查 14 次 12 人。
- 未真机验证：分组首屏观感、系统与内核各入口、请求/日志三 Tab 切换与日志/连接列表、其余功能真机效果、0.9.7 覆盖升级与更新弹窗。

## 2026-12-20 主题系统：狸色 + 明暗 / 夜间底色 / 色彩风格 / 底栏
- 主题页重做（views/theme.dart + 新 views/theme_studio.dart + 重写 views/theme_color.dart），不照搬 FlClash 截图：顶部「试色卡」用当前配色画缩小的狸哩首页（刻度环里的头像、状态胶囊、三块卡面、速度细线）；明暗用滑动分段；夜间底色两张示例卡选「深空 / 纯黑」；「狸色」十颗命名预设（墨白 / 狸紫 / 瞳紫 / 鳍蓝 / 海青 / 藕粉 / 珊瑚 / 蜜黄 / 薄荷 / 星灰，取自头像）+ 系统取色 + 自定义取色（色盘 + 十六进制，可长按编辑删除）；色彩风格四宫格（鲜明 / 柔和 / 氛围 / 单色，带三色示例点）；底栏两张示意图选悬浮 / 固定；保留页签动画、液态玻璃、侧栏模糊、列表图标、字体、文字缩放。
- 主题引擎（providers/state/theme.dart）：genColorScheme 重新读取 primaryColor / colorStyle / pureBlack（不再是恒纯黑覆盖）；墨白（纯黑/纯白种子）仍走狸哩纯色主题，深色下 pureBlack=false 为「深空」分层表面、true 为纯黑 #000；其余颜色走 prism_ui seededColorScheme；修复 config.freezed/config.g.dart 里 pureBlack 默认值与源码不一致（改回 true）。
- 默认调色盘 defaultPrimaryColors 换成狸色十色（constant.dart）；新增 common/lili_theme.dart（LiliAccent + isLiliMonochromeColor）；迁移 11 _openLiliPalette：停在墨白两色点的老用户换成狸色并补 pureBlack=true。
- 首页 dashboard / lili_avatar / lili_tools_extra 的 _Ink 改为从 colorScheme 取（墨白时不变，选狸色后首页刻度环进度弧、头像外环短弧、按钮等带主题色）。
- l10n：arb 与 lib/l10n 七个语言各加 16 个键（明暗、夜间底色、深空、狸色、色彩风格、系统取色 + 十个狸色名）。
- 工具链：本环境无 flutter/dart，无法跑 analyze/test；已做括号配对检查与逐处 API 核对。test/views/theme_test.dart、migration_test 等仍按旧 FlClash 主题页/旧迁移写，未同步（原本已过期）。

## 2026-12-20 磨砂玻璃重做 + 顶部黑块/主题分段修复 + 我的页 Bento 布局
- 顶部黑块根因：`Scaffold(backgroundColor: Colors.transparent)` 传给 prism_ui `FloatingHeader`，`withValues(alpha: 0.9)` 把透明黑叠成 90% 不透明黑渐变。修：`sheet_header.dart` 里 `backgroundColor.a == 0` 时直接返回 child，不画渐变罩。我的页/系统与内核/可信 Wi-Fi/局域网共享/报错抽屉首项均为卡片，顶部内边距由 `sectionsTopPadding`（比标题栏少 35dp）改为 `contentTopPadding`，不再被「我的」标题压住。
- `_ThemeModeRow`：短标签「浅 / 深 / 自动」（非中文用 l.light/l.dark/l.auto），分段宽 42dp + FittedBox 缩放，不再出现「跟随…」省略号；同时清掉上一轮残留的 `tone.surfaceFill/isDark/hairlineBorder/isMonochrome` 旧 API 引用。
- 玻璃质感（`lib/common/lili_glass.dart`）：墨白亮色背景改为珠光冷雾 `#E5ECF6 → #F3F6FB → #E8EEF7` + 淡薰衣草/冰蓝径向光斑（纯黑仍为 `#000000` 无光斑）；狸色亮色为带主题色的珠光雾面；墨白深色为冷雾深空。卡片加 `Colors.black` 0.055/0.28、blur 22、offset(0,8) 环境阴影 + 1.2px 描边 + 左上高光；药丸/圆点/图标徽章/头像柔光在墨白下用低饱和冷雾代替黑色光晕。
- 我的页（`lib/views/tools.dart`）新布局：顶部磨砂 Hero 卡（复用 `LiliAvatarHeader(size: 96)` 动态头像+柔光环+刻度环+发光状态胶囊，右上 `v0.9.9` 玻璃胶囊）→ 2×2 Bento 快捷磁贴（分应用代理/订阅覆写/局域网共享/断网急救，图标徽章+状态胶囊）→ 分组「外观与守护」（主题/通知栏快捷开关/可信 Wi-Fi/订阅到期提醒）与「日志与系统」（请求/日志/备份与恢复/检查更新/系统与内核）。首页头像同步加 TickerMode 离屏暂停，避免我的页 KeepScope 下多路视频同时播放。
- 静态检查：修改的 5 个 dart 文件括号/引号/注释词法平衡通过；LiliGlassTone 成员引用核对无遗留旧 API；本环境无 flutter/dart，未跑 analyze/构建/真机验证。
- 交付：`downloads/lili-clash-project-fixed.zip` 已按完整项目（根目录 `lili-clash/`）重打，`src/concord/` 未改动。versionName 仍 0.9.9（未打包 APK）。

## 2026-12-20 v0.9.9 加速与分流四项（订阅覆写可开关 + 真实 IP / 防 QUIC / CDN 直连 / 自动选优）
- Concord 语法核实（只读 `src/concord/crates/config/`）：`rule.rs` 支持 `AND` 逻辑组合、`NETWORK,UDP`、`DST-PORT,443`，内置出站含 `REJECT` / `REJECT-DROP`；`dns.rs` 的 `EnhancedMode` 支持 `fake-ip` / `redir-host` / `normal`；`DOMAIN-SUFFIX` 规则与 `DIRECT` 正常解析。内置规则预设 `RulePreset.blockQuic` 同形（用 REJECT-DROP）。
- `lib/common/lili_preset.dart`：LiliPresetStore 新增 5 个持久化开关（键 `lili_block_quic`、`lili_auto_best_node`、`lili_cdn_direct`、`lili_override_enabled` 默认 true、`lili_real_ip_mode`），带 getter/setter 与 prefs 同步。`applyLiliTemplate`：覆写总开关关闭时跳过 DNS/规则/健康检查/并发拨号/自定义规则（仍应用逐节点链式代理 dialer-proxy）；开启时 `lili_real_ip_mode` 把 `enhanced-mode` 从 `fake-ip` 改为 `redir-host`；规则前置顺序：`AND,((NETWORK,UDP),(DST-PORT,443)),REJECT`（防 QUIC）→ 10 条 CDN `DOMAIN-SUFFIX,…,DIRECT`（Steam：steamcontent.com / dl.steam.clngaa.com；Apple：swcdn.apple.com / updates.cdn-apple.com / iosapps.itunes.apple.com / osxapps.itunes.apple.com；国内镜像：tuna.tsinghua.edu.cn / mirrors.ustc.edu.cn / mirrors.aliyun.com / mirrors.cloud.tencent.com）→ 自定义规则 → 订阅规则。
- `lib/manager/connectivity_manager.dart`：自动测速选最优挂到连接启动（isStartProvider false→true）与 Wi-Fi/移动网络互切（NetworkState.wifi 变化）；15 秒防抖 Timer + 15 秒冷却 + 运行中守卫防循环；选当前生效的 Selector 组（全局 GLOBAL / 规则模式 currentGroupName，非 Selector 时退回第一个可见 Selector 组），复用 `proxiesActionProvider.delayTestAndSelectBest`。
- `lib/views/lili_boost.dart`（新）：磨砂玻璃「加速与分流」二级页，顶卡实时状态胶囊（已启用 / 真实 IP / 已关闭）+ 三个分组 5 个开关，一行说明；切换后立刻 `applyProfileDebounce(force: true, silence: true)`；覆写关闭时给出提示条（规则暂不写入，链式代理不受影响）。
- `lib/views/tools.dart`：我的页 Bento「订阅覆写」磁贴改为监听 store 的实时状态（已启用 / 真实 IP / 已关闭），点按打开 LiliBoostView（替换原静态说明弹窗）。
- `lib/common/lili_backup.dart`：5 个新键均为 `lili_` 前缀且不在排除项，自动随「本地设置」导出/恢复（已加注释说明，导入后 reload 同步内存缓存）。
- 测试：`test/common/lili_preset_test.dart` 加 setUp 重置 prefs+缓存；新增 3 个用例（QUIC/CDN/真实 IP 规则顺序与内容、覆写关闭保留订阅原样但写链式代理、5 开关默认值与 prefs 往返）。
- 静态检查：修改/新增的 6 个 dart 文件词法括号配对通过；无 flutter/dart 工具链，未跑 analyze/flutter test/真机。`downloads/lili-clash-project-fixed.zip` 已按完整项目重打（根目录 `lili-clash/`），`testzip()==None`，`src/concord/` 零改动。

## 2026-12-20 Windows 桌面版适配（未改 src/concord，未跑构建）
- 摸清 Windows 构建链路：`flutter build windows --release` 先跑 Flutter native assets 构建钩子 —— `plugins/setup/hook/build.dart`（CoreBuilder）在 `src/concord` 执行 `cargo run --locked --target host-tuple -p xtask -- dist --target x86_64-pc-windows-msvc`（Rust 1.100.0 / Go 1.27.3 精确版 / NASM+LLVM / cgo 需 MinGW gcc），产出 `concord.exe`（发布为 `FlClashCore.exe`）与 `concord_tsnet.dll`，再在 `services/helper` 执行 `cargo build --locked --release --features windows-service`（CORE_SHA256/CORE_NAME/CORE_LIBRARY）产出 `FlClashHelperService.exe`；`plugins/rust_api/hook/build.dart` 用 Flutter Rust Bridge Native Assets 构建 `rust_api.dll`。钩子把这组产物发布到 `src/libclash/windows-x64/<id>/` 并更新 `current`，`src/windows/CMakeLists.txt` 的 install(CODE) 再按 manifest 连同 `EnableLoopback.exe`、native assets、`flutter_windows.dll`、`data/` 复制到 `src/build/windows/x64/runner/Release/`。`coreLib` 仅 Android 用，桌面走 Core 进程 RPC（`core/desktop/`）；自启注册表值名是 `appName`（仍是 FlClash）。
- 运行期适配 `lili_avatar.dart`：video_player 在 pubspec.lock 里只有 Android / iOS·macOS(avfoundation) / Web 实现，新增 `_videoSupported = system.isAndroid || system.isMacOS`；Windows/Linux 不创建 `VideoPlayerController`，状态刷新只切本地静态海报（`_setAction` / `_applyAction`），不再有 MissingPluginException / UnimplementedError。
- `tools.dart`：`_BentoGrid` 桌面端改为 系统代理（`_SystemProxyTile` → `networkSettingProvider.systemProxy`）、Windows 的 UWP 回环豁免（`_LoopbackTile` → `windows.runas` 安装目录 `EnableLoopback.exe`）、TUN 网卡（`_TunTile` → `effectiveTunProvider` + `setupActionProvider.setTun`）、开机自启（`_AutoLaunchTile` → `appSettingProvider.autoLaunch`），再接 订阅覆写 / 局域网共享 / 断网急救；Android 保留原 分应用代理 / 订阅覆写 / 局域网共享 / 断网急救。分组「外观与守护」在非 Android 隐藏 通知栏快捷开关（`_TileItem`）与 可信 Wi-Fi（`_TrustedWifiItem`）。
- 审计与守卫：`lili_tools_extra.dart` 的 `_setAllowLan` 本地网络权限申请只在 `system.isAndroid` 触发，局域网共享页按 `system.isDesktop` 用「电脑/手机」文案；`connectivity_manager.dart` 的可信 Wi-Fi 状态机（监听、onRunningChanged、onSsidChanged、`_updateSsid` 门槛）只在 Android 启用（excludeSSIDs 的 SSID 读取保持原样，rust_api 的 wifi 模块支持 Windows/macOS/Linux，桌面小组件快照原本就只 Android）；`lili_subscription_watch.dart` 的 `notifySubscription` MethodChannel 仅在 Android 调用（桌面只弹 App 内横幅）。`lili_boost.dart`、`lili_update.dart` 审计无 Android-only 调用，未改。
- Windows 品牌：`windows/CMakeLists.txt` 的 project / BINARY_NAME → `LiliClash`；`runner/CMakeLists.txt` 加 `/utf-8`；`runner/main.cpp` 窗口标题 `L"狸哩clash"`；`Runner.rc` CompanyName `com.fsskystudio`、FileDescription/ProductName/InternalName `LiliClash`、OriginalFilename `LiliClash.exe`、版权保留 com.follow 并注明 LiliClash (FS sky) GPL-3.0（path_provider 数据目录随之变为 `%APPDATA%\com.fsskystudio\LiliClash`）；`packaging/exe/make_config.yaml` app_name `LiliClash`、publisher `FS sky`、publisher_url LiliClash 仓库、display_name `狸哩clash`、executable_name `LiliClash.exe`；`inno_setup.iss` KillProcesses 改 `LiliClash,FlClashCore,FlClashHelperService`，Run 注册表值名从 `{{DISPLAY_NAME}}` 改为 `{{AUTOSTART_ID}}`（=`FlClash`，因 Dart 自启 id 仍为 appName；`tool/src/package/windows.dart` 的 innoVariables 补 `AUTOSTART_ID`），RemoveUserData 路径改 `com.fsskystudio\LiliClash`。内核/Helper 内部名 FlClashCore / FlClashHelperService / 管道保持不变。`test/tool/app_identity_test.dart`（Windows 段 + Android 段）与 `test/core/desktop/helper_service_key_test.dart` 的 iss 片段已同步。
- 构建脚本：项目根新增 `build-windows.ps1`（PS 5.1+/7，UTF-8 BOM）—— 自动找 `TOOLS_HOME / FLUTTER_HOME / CARGO_HOME / RUSTUP_HOME / GO_HOME` 并前置 PATH，检查 flutter/cargo/go（gcc 缺失只警告），CA 证书包为空时自动下载并校验 SHA-256（cacert-2026-09-25.pem，同上游 CI），`flutter pub get` + `flutter build windows --release --dart-define=APP_ENV=stable`，校验 Release 内 11 项（LiliClash.exe、flutter_windows.dll、FlClashCore.exe、FlClashHelperService.exe、concord_tsnet.dll、rust_api*.dll、EnableLoopback.exe、manifest.json、data/app.so、icudtl.dat、flutter_assets），复制到 `src/dist/lili-clash-windows-<arch>/` 并打 `lili-clash-windows-<arch>.zip`（打印 SHA-256）；`-Installer` 读 make_config.yaml、替换 inno_setup.iss 全部 `{{PLACEHOLDER}}`（含 AUTOSTART_ID）写 UTF-8 BOM 脚本调 ISCC，输出 `lili-clash-windows-<arch>-setup.exe`。
- GitHub Actions：项目根新增 `.github/workflows/build-windows.yml`（windows-latest，pwsh）：Flutter 3.50.3（master 通道，同上游 Windows job）、Go 1.27.3（缓存 tsnet go.sum）、NASM + `LIBCLANG_PATH=C:\Program Files\LLVM\bin`、缺 gcc 时 `choco install mingw`、Inno Setup 6，执行 `build-windows.ps1 -Installer`，上传 artifact `lili-clash-windows-amd64`（zip + setup.exe），push `v*` tag 时用 softprops/action-gh-release 挂到 GitHub Release。注意：把项目根当单个仓库推送前要删掉/忽略 `src/concord/.git`、`src/plugins/prism_ui/.git`（是 gitdir 指针文件，git 会当成坏的 submodule）。
- 静态检查：修改/新增的 8 个 Dart 文件词法括号/引号配对通过；inno_setup.iss 的 13 个占位符与 innoVariables 全对齐；build-windows.yml 与 make_config.yaml 通过 YAML 解析；build-windows.ps1 括号/引号词法平衡通过。本环境无 Flutter/Dart/Rust/Go，未跑 flutter analyze / flutter test / Windows 实机构建；上游 README 里的 macOS/Linux 名称断言保持原样未改。
- 交付：`downloads/lili-clash-project-fixed.zip` 已按完整项目（根 `lili-clash/`）重打，新增 build-windows.ps1 与 .github/workflows/build-windows.yml，`testzip()==None`，逐文件校验 `src/concord/`、`src/plugins/prism_ui/` 零改动。
