# 狸哩clash（LiliClash）

给狸哩做的安卓代理客户端，装上就能用，国内 App 不走代理。

## ⬇️ 下载

### **[点这里下载最新版 APK](https://github.com/fsskystudio/LiliClash/releases/latest)**

| 项目 | 信息 |
| --- | --- |
| 当前版本 | v0.9.8 |
| 更新日期 | 2026-12-19 |
| 安装包大小 | 约 51 MB（50.3 MiB） |
| 系统要求 | Android 7.0 及以上，arm64（arm64-v8a） |
| 价格 | 免费 |
| 官方下载页 | <https://lili.fsskystudio.com/clash.html> |

> 所有版本及安装包都在 [Releases](https://github.com/fsskystudio/LiliClash/releases) 页面，每次发布都会附上该版本的 SHA-256 校验值。

### 当前版本 v0.9.8 校验

安装包文件名：`lili-clash.apk`

```
SHA-256  d61641fa96dcdc0512759e20fc5c2f5c877467fd2b870cb0a40f8de727fcbefa
```

## 功能亮点

- **分应用黑名单**：预置 40 个国内 App，微信、支付宝、美团、网银、国服游戏默认不走代理，省电不卡
- **订阅覆写**：自己的规则和 DNS 设置合并进订阅，更新订阅不会冲掉
- **速度辅助**：并发拨号、自动选低延迟节点、fake-ip 解析，少等一会儿是一会儿
- **测速选优**：一键测全部节点，自动切最快的那个
- **桌面小组件**：桌面上看状态、点一下开关，不用进 App；通知栏也有快捷开关
- **扫码导入**：扫二维码加订阅，不用复制链接
- **节点收藏**：常用节点星标置顶，订阅更新不丢
- **局域网共享**：手机开代理，平板电脑填手机 IP 和端口跟着走
- **断网急救**：假死没网点一下——断旧连接、清 DNS、重启内核
- **纯白 / 纯黑双主题**：两个纯色主题，主题切换有动画，深色模式护眼
- **动态头像**：首页狸哩按作息动，吃早饭、喝可乐、睡觉都看得见

## 安装说明

1. 点上面的下载按钮，下载安装包（`lili-clash.apk`）
2. 打开下载好的文件，系统提示时允许「未知来源」安装
3. 装好后添加你的订阅链接，点首页大按钮连接
4. 第一次连接时系统会问 VPN 权限，点允许

### ⚠️ 旧版用户注意

**2026-12-19 之前的旧版签名不同，不能直接覆盖安装。**

请先在旧版里打开「我的 → 配置包导出」备份订阅，再卸载旧版，装好新版后导入备份，订阅和设置都在。**从这一版起签名固定，以后更新可以直接覆盖安装。**

## 关于狸哩clash

狸哩clash（LiliClash，也有人搜 lili clash、狸哩 clash）是 FS sky 给狸哩（Feiyu）做的免费安卓 Clash 客户端。它基于 [FlClash](https://github.com/chen08209/FlClash) 的底子，内核是 Concord，配置格式和 Clash Meta、Mihomo 一脉相承，机场的节点订阅拿来就能用。

它是安卓上的代理客户端，可以作为 Clash for Android、ClashMetaForAndroid（CMFA）的替代选择，也适合在找 flclash 替代、clash meta 替代的人。

界面是纯白主题和纯黑主题两个纯色主题，主题切换带动画。

## 相关链接

- 官方下载页：<https://lili.fsskystudio.com/clash.html>
- 作者 X：[@Love_Tifa_01](https://x.com/Love_Tifa_01)
- 问题反馈：<https://github.com/fsskystudio/LiliClash/issues>

## 开源许可

本项目基于 FlClash 二次开发，遵循 GPL-3.0 开源许可。
